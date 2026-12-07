import { randomUUID } from 'node:crypto';

import { appendAudit } from './admin/audit.js';
import type { AdminActor } from './admin/contracts.js';
import type { Accounts } from './accounts.js';
import type { Database } from './database.js';
import { validateChatAttachment, type ChatAttachment, type ChatAttachmentInput } from './chat-attachment.js';
import { OrderError } from './orders.js';

export const supportIssues = ['delay', 'duplicate', 'recipient', 'other'] as const;
export type SupportIssue = typeof supportIssues[number];
export const supportUpdates = ['reviewing', 'closed'] as const;
type SupportStatus = 'open' | typeof supportUpdates[number];

export interface SupportCaseInput {
  issue: SupportIssue;
  description: string;
  request_key: string;
  attachment?: ChatAttachmentInput;
}
export interface SupportCaseUpdate {
  status: typeof supportUpdates[number];
  expected_revision: number;
}

const fields = 'id, order_id, issue, description, status, revision, created_at, updated_at';
const attachmentMetadata = "(attachment - 'data') AS attachment";
interface SupportCase {
  id: string;
  order_id: string;
  issue: SupportIssue;
  description: string;
  status: SupportStatus;
  revision: number;
  created_at: string | Date;
  updated_at: string | Date;
  attachment?: Omit<ChatAttachment, 'data'> | null;
}
const countCharacters = new Intl.Segmenter('th', { granularity: 'grapheme' });

export class SupportCases {
  constructor(private db: Database, private accounts?: Accounts) {}

  async init() {
    await this.db.query(`CREATE TABLE IF NOT EXISTS order_support_cases (
      id TEXT PRIMARY KEY,
      order_id TEXT NOT NULL REFERENCES orders(id),
      issue TEXT NOT NULL CHECK(issue IN ('delay','duplicate','recipient','other')),
      description TEXT NOT NULL,
      request_key TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'open' CHECK(status IN ('open','reviewing','closed')),
      revision INTEGER NOT NULL DEFAULT 1,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      UNIQUE(order_id, request_key)
    )`);
    await this.db.query('ALTER TABLE order_support_cases ADD COLUMN IF NOT EXISTS attachment JSONB');
  }

  async create(token: string, orderId: string, input: SupportCaseInput): Promise<SupportCase> {
    if (!this.accounts) throw new OrderError(503, 'Support cases unavailable');
    const accounts = this.accounts;
    const description = input.description.trim();
    const length = [...countCharacters.segment(description)].length;
    if (length < 10 || length > 500) throw new OrderError(400, 'Invalid support description');
    const attachment = input.attachment ? validateChatAttachment(input.attachment) : null;
    if (attachment && !attachment.mime.startsWith('image/')) throw new OrderError(400, 'Support evidence must be an image');
    const encoded = attachment ? JSON.stringify(attachment) : null;

    return this.db.transaction(async tx => {
      const customer = await accounts.authenticate(token, tx);
      const { rows: orders } = await tx.query(
        'SELECT id FROM orders WHERE id=$1 AND customer_id=$2 FOR UPDATE',
        [orderId, customer.id],
      );
      if (!orders[0]) throw new OrderError(404, 'Order not found');

      const { rows: previous } = await tx.query(
        `SELECT ${fields}, ${attachmentMetadata}, (attachment IS NOT DISTINCT FROM $3::jsonb) AS same_attachment
         FROM order_support_cases WHERE order_id=$1 AND request_key=$2`,
        [orderId, input.request_key, encoded],
      );
      const existing = previous[0];
      if (existing) {
        const { same_attachment, ...supportCase } = existing;
        if (supportCase.issue !== input.issue || supportCase.description !== description || !same_attachment) {
          throw new OrderError(409, 'Support request key is already in use');
        }
        return supportCase;
      }
      const { rows } = await tx.query(
        `INSERT INTO order_support_cases(id,order_id,issue,description,request_key,attachment)
         VALUES($1,$2,$3,$4,$5,$6) RETURNING ${fields}, ${attachmentMetadata}`,
        ['CASE-' + randomUUID(), orderId, input.issue, description, input.request_key, encoded],
      );
      return rows[0];
    });
  }

  async mine(token: string, orderId?: string) {
    if (!this.accounts) throw new OrderError(503, 'Support cases unavailable');
    const customer = await this.accounts.authenticate(token);
    if (orderId) {
      const { rows } = await this.db.query('SELECT id FROM orders WHERE id=$1 AND customer_id=$2', [orderId, customer.id]);
      if (!rows[0]) throw new OrderError(404, 'Order not found');
    }
    return this.forCustomer(customer.id, orderId);
  }

  async forCustomer(customerId: string, orderId?: string): Promise<SupportCase[]> {
    const { rows } = await this.db.query(
      `SELECT ${fields.split(', ').map(field => 'c.' + field).join(', ')}, ${attachmentMetadata}
       FROM order_support_cases c JOIN orders o ON o.id=c.order_id
       WHERE o.customer_id=$1 AND ($2::text IS NULL OR c.order_id=$2)
       ORDER BY (c.status='closed'), c.updated_at DESC, c.id DESC LIMIT 50`,
      [customerId, orderId ?? null],
    );
    return rows;
  }

  async customerAttachment(token: string, caseId: string) {
    if (!this.accounts) throw new OrderError(503, 'Support cases unavailable');
    const customer = await this.accounts.authenticate(token);
    return this.attachment(customer.id, caseId);
  }

  async attachment(customerId: string, caseId: string): Promise<ChatAttachment> {
    const { rows } = await this.db.query(
      `SELECT c.attachment FROM order_support_cases c JOIN orders o ON o.id=c.order_id
       WHERE c.id=$1 AND o.customer_id=$2 AND c.attachment IS NOT NULL`,
      [caseId, customerId],
    );
    if (!rows[0]) throw new OrderError(404, 'Support evidence not found');
    return rows[0].attachment;
  }

  async update(actor: AdminActor, customerId: string, caseId: string, input: SupportCaseUpdate): Promise<SupportCase> {
    return this.db.transaction(async tx => {
      const { rows } = await tx.query(
        `SELECT ${fields.split(', ').map(field => 'c.' + field).join(', ')}, ${attachmentMetadata}
         FROM order_support_cases c JOIN orders o ON o.id=c.order_id
         WHERE c.id=$1 AND o.customer_id=$2 FOR UPDATE OF c`, [caseId, customerId],
      );
      const existing = rows[0];
      if (!existing) throw new OrderError(404, 'Support case not found');
      if (existing.status === input.status && existing.revision === input.expected_revision + 1) return existing;
      if (existing.revision !== input.expected_revision || existing.status === 'closed' || existing.status === input.status) {
        throw new OrderError(409, 'Support case changed');
      }
      const { rows: updated } = await tx.query(
        `UPDATE order_support_cases SET status=$2,revision=revision+1,updated_at=NOW()
         WHERE id=$1 RETURNING ${fields}, ${attachmentMetadata}`, [caseId, input.status],
      );
      await appendAudit(tx, actor, {
        action: 'support_case_status',
        entityType: 'order_support_case',
        entityId: caseId,
        before: { order_id: existing.order_id, status: existing.status, revision: existing.revision },
        after: { order_id: existing.order_id, status: updated[0].status, revision: updated[0].revision },
      });
      return updated[0];
    });
  }
}
