---
name: buyer-ux-flow-audit
description: Review SQUID FIRST Buyer flows against their approved Stitch screens, product goals, and implemented routes. Use for a second UX/UI coverage review before Buyer coding, handoff, or release, especially when screen IDs, states, button destinations, or API support may be missing.
---

# Buyer UX flow audit

Review the requested Buyer flows. Default to read-only evidence gathering and a findings report. Use the [Buyer screen register](../../../docs/design/buyer-screen-flow-register.md) and [roadmap](../../../docs/superpowers/plans/2026-12-04-buyer-roadmap-and-flows.md) from the project. The approved Buyer MASTER belongs to Stitch project `9653504884438224273`. Check project instructions if the approved reference changes. Use the corresponding Buyer frame and its approved styles.

## Pass 1: Walk forward from the design

1. From an entry point, record flow ID, screen ID, frame ID, trigger, destination and what must carry over. Trace the primary action, back, cancel, repeat and alternate entries to the same action. Inspect HTML/CSS and approved screenshots or exports for the affected states. A canvas title or preview URL alone cannot prove a button works.
2. Verify visible components and behavior against the approved frame at the same viewport and data state. Use Playwright for visual and functional evidence when available. Record whether each transition was clicked, inspected in source, or only planned.
3. Check loading, empty, validation, failure, retry, successful completion and intentional unavailability where relevant. Confirm who can see each state and how the user can continue. Keep separate IDs for distinct frames. Record states within one frame without creating duplicates.

## Pass 2: Work backward from the result

1. Start at the outcome and check each prerequisite and exit against the roadmap goal. Every action should have a screen or state, behavior, and required data. Cross-check actual Buyer routes and current APIs for each step. Label design gaps and service gaps separately.
2. For purchase, trace a single order from the cart or chat recommendation through the three steps to Admin and back to the buyer’s history. Check UID/Zone by game, stale prices, refresh, duplicate submission, ownership, slip rejected and resubmitted, and separate payment and fulfillment statuses. Verify fixtures only in an isolated environment. For social and account flows, trace visibility rules and private data boundaries with two accounts or report the test pending.
3. Check duplicate frames such as R02 by ID, especially when the name matches and the canvas visibility differs. Keep the canonical reference tied to the verified MASTER destination. Label prototype payment options and OCR as simulations unless the current service supports them.

## Report

For each finding, record `Flow | screen / state | trigger | expected → observed | evidence | missing design/API/wiring/verification | severity` and name the smallest next check or fix. A release blocker affects purchase accuracy or completion, privacy, recovery, or a required path that cannot finish.

Use separate statuses for design, implementation, and live verification. Reserve “passed” for observed evidence. When a required state has no approved design, flag the exact gap for the owner. Preserve the approved layout, icons, typography and existing product behavior within any authorized fixes.

Use the evidence form in the Buyer screen register to record the branch, commit, local changes, commands, and fixtures. For changes to shared Buyer–Admin data, record what both surfaces show for the same record ID after the change.
