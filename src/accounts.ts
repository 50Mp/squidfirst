import { randomBytes,randomUUID,createHash,scrypt,timingSafeEqual } from 'node:crypto';
import type { Database,SQL } from './database.js';
import { OrderError } from './orders.js';
import { notificationDefaults,parseNotificationPreferences } from './buyer-notification-preferences.js';

const digest=(token:string)=>createHash('sha256').update(token).digest('hex');
const derive=(password:string,salt:string)=>new Promise<Buffer>((resolve,reject)=>scrypt(password,salt,64,{N:32768,r:8,p:3,maxmem:64*1024*1024},(error,key)=>error?reject(error):resolve(key)));
export type Customer={id:string;username:string;room_id:string};
export type BuyerProfile={display_name:string;handle:string;bio:string;game_tags:string[]};
const privacyDefaults={feed_sharing:false,marketing_allowed:false};
const displayDefaults={text_scale:100,reduce_motion:false};
export class Accounts{
 constructor(private db:Database){}
 async init(){for(const sql of [
  `CREATE TABLE IF NOT EXISTS customer_accounts(id TEXT PRIMARY KEY,username TEXT UNIQUE NOT NULL,password_salt TEXT NOT NULL,password_hash TEXT NOT NULL,disabled BOOLEAN NOT NULL DEFAULT FALSE,created_at TIMESTAMPTZ NOT NULL DEFAULT NOW())`,
  `ALTER TABLE customer_accounts
    ADD COLUMN IF NOT EXISTS display_name TEXT,
    ADD COLUMN IF NOT EXISTS avatar_data_url TEXT,
    ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ`,
  `CREATE TABLE IF NOT EXISTS customer_sessions(token_hash TEXT PRIMARY KEY,customer_id TEXT REFERENCES customer_accounts(id),expires_at TIMESTAMPTZ NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS customer_public_profiles(
    customer_id TEXT PRIMARY KEY REFERENCES customer_accounts(id) ON DELETE CASCADE,
    display_name TEXT NOT NULL,
    handle TEXT NOT NULL UNIQUE,
    bio TEXT NOT NULL,
    game_tags JSONB NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS customer_notification_preferences(
    customer_id TEXT PRIMARY KEY REFERENCES customer_accounts(id) ON DELETE CASCADE,
    preferences JSONB NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS customer_privacy_preferences(
    customer_id TEXT PRIMARY KEY REFERENCES customer_accounts(id) ON DELETE CASCADE,
    feed_sharing BOOLEAN NOT NULL,
    marketing_allowed BOOLEAN NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS customer_display_preferences(
    customer_id TEXT PRIMARY KEY REFERENCES customer_accounts(id) ON DELETE CASCADE,
    text_scale INTEGER NOT NULL CHECK(text_scale IN (85,100,115,130,150)),
    reduce_motion BOOLEAN NOT NULL
  )`,
  `UPDATE customer_notification_preferences n SET preferences=jsonb_set(n.preferences,'{marketing,enabled}','false'::jsonb)
   WHERE n.preferences #> '{marketing,enabled}'='true'::jsonb AND NOT EXISTS (
    SELECT 1 FROM customer_privacy_preferences p WHERE p.customer_id=n.customer_id AND p.marketing_allowed
   )`,
  `CREATE TABLE IF NOT EXISTS customer_chat_rooms(id TEXT PRIMARY KEY,customer_id TEXT UNIQUE NOT NULL REFERENCES customer_accounts(id),topic_id TEXT,topic_bot_key TEXT,topic_state TEXT NOT NULL DEFAULT 'new',created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),UNIQUE(topic_bot_key,topic_id))`,
 ])await this.db.query(sql);}
 private username(value:string){if(typeof value!=='string'||!/^[A-Za-z0-9_]{3,30}$/.test(value))throw new OrderError(400,'Username must be 3–30 letters, digits or underscores');return value.toLowerCase();}
 private password(value:string){if(typeof value!=='string'||value.length<12||value.length>128)throw new OrderError(400,'Password must be 12–128 characters');}
 private async session(tx:SQL,user:Customer){const token=randomBytes(32).toString('base64url');await tx.query("INSERT INTO customer_sessions(token_hash,customer_id,expires_at) VALUES($1,$2,NOW()+INTERVAL '30 days')",[digest(token),user.id]);return{token,user};}
 async register(username:string,password:string){
  const name=this.username(username);this.password(password);const salt=randomBytes(16).toString('hex'),key=await derive(password,salt);
  try{return await this.db.transaction(async tx=>{
   const user={id:randomUUID(),username:name,room_id:randomUUID()};
   await tx.query('INSERT INTO customer_accounts(id,username,password_salt,password_hash) VALUES($1,$2,$3,$4)',[user.id,name,salt,key.toString('hex')]);
   await tx.query('INSERT INTO customer_chat_rooms(id,customer_id) VALUES($1,$2)',[user.room_id,user.id]);return this.session(tx,user);
  });}catch(error){if(error&&typeof error==='object'&&'code' in error&&error.code==='23505')throw new OrderError(409,'Username is unavailable');throw error;}
 }
 async login(username:string,password:string){
  const name=this.username(username);this.password(password);
  const row=(await this.db.query('SELECT a.*,r.id AS room_id FROM customer_accounts a JOIN customer_chat_rooms r ON r.customer_id=a.id WHERE a.username=$1',[name])).rows[0];
  const key=await derive(password,row?.password_salt??'0'.repeat(32));
  const expected=row?Buffer.from(row.password_hash,'hex'):Buffer.alloc(64);
  if(!row||row.disabled||!timingSafeEqual(key,expected))throw new OrderError(401,'Invalid username or password');
  return this.db.transaction(tx=>this.session(tx,{id:row.id,username:row.username,room_id:row.room_id}));
 }
 async authenticate(token:string,sql:SQL=this.db):Promise<Customer>{
  if(!/^[A-Za-z0-9_-]{43}$/.test(token))throw new OrderError(401,'Customer login required');
  const row=(await sql.query(`SELECT a.id,a.username,r.id AS room_id FROM customer_sessions s JOIN customer_accounts a ON a.id=s.customer_id JOIN customer_chat_rooms r ON r.customer_id=a.id WHERE s.token_hash=$1 AND s.expires_at>NOW() AND a.disabled=FALSE`,[digest(token)])).rows[0];
  if(!row)throw new OrderError(401,'Customer session expired; login required');return row;
 }
 async profile(token:string):Promise<BuyerProfile|null>{
  const {id}=await this.authenticate(token);
  const {rows}=await this.db.query(
   'SELECT display_name,handle,bio,game_tags FROM customer_public_profiles WHERE customer_id=$1',[id],
  );
  return rows[0]??null;
 }
 async notificationPreferences(token:string){
  const {id}=await this.authenticate(token);
  const {rows}=await this.db.query(`SELECT n.preferences,p.marketing_allowed
   FROM customer_accounts a LEFT JOIN customer_notification_preferences n ON n.customer_id=a.id
   LEFT JOIN customer_privacy_preferences p ON p.customer_id=a.id WHERE a.id=$1`,[id]);
  const defaults=notificationDefaults();
  const row=rows[0];
  return {preferences:row?.preferences?parseNotificationPreferences(row.preferences):defaults,defaults,marketing_allowed:row?.marketing_allowed===true};
 }
 async saveNotificationPreferences(token:string,input:unknown){
  return this.db.transaction(async tx=>{
   const id=await this.lockPreferencesOwner(token,tx);
   const preferences=parseNotificationPreferences(input);
   const {rows}=await tx.query('SELECT marketing_allowed FROM customer_privacy_preferences WHERE customer_id=$1',[id]);
   const marketing_allowed=rows[0]?.marketing_allowed===true;
   if(preferences.marketing.enabled&&!marketing_allowed)throw new OrderError(409,'Marketing permission is required');
   await tx.query(`INSERT INTO customer_notification_preferences(customer_id,preferences) VALUES($1,$2::jsonb)
    ON CONFLICT(customer_id) DO UPDATE SET preferences=EXCLUDED.preferences`,[id,JSON.stringify(preferences)]);
   return {preferences,defaults:notificationDefaults(),marketing_allowed};
  });
 }
 private async lockPreferencesOwner(token:string,tx:SQL){
  const {id}=await this.authenticate(token,tx);
  await tx.query('SELECT id FROM customer_accounts WHERE id=$1 FOR UPDATE',[id]);
  return id;
 }
 async privacyPreferences(token:string){
  const {id}=await this.authenticate(token);
  const {rows}=await this.db.query('SELECT feed_sharing,marketing_allowed FROM customer_privacy_preferences WHERE customer_id=$1',[id]);
  return {preferences:rows[0]??privacyDefaults,defaults:privacyDefaults};
 }
 async displayPreferences(token:string){
  const {id}=await this.authenticate(token);
  const {rows}=await this.db.query('SELECT text_scale,reduce_motion FROM customer_display_preferences WHERE customer_id=$1',[id]);
  return {preferences:rows[0]??displayDefaults,defaults:displayDefaults};
 }
 async saveDisplayPreferences(token:string,input:unknown){
  return this.db.transaction(async tx=>{
   const {id}=await this.authenticate(token,tx);
   if(!input||typeof input!=='object'||Array.isArray(input)||Object.keys(input).length!==2||
    !('text_scale' in input)||typeof input.text_scale!=='number'||![85,100,115,130,150].includes(input.text_scale)||
    !('reduce_motion' in input)||typeof input.reduce_motion!=='boolean')throw new OrderError(400,'Invalid display preferences');
   const {text_scale,reduce_motion}=input;
   await tx.query(`INSERT INTO customer_display_preferences(customer_id,text_scale,reduce_motion) VALUES($1,$2,$3)
    ON CONFLICT(customer_id) DO UPDATE SET text_scale=EXCLUDED.text_scale,reduce_motion=EXCLUDED.reduce_motion`,[id,text_scale,reduce_motion]);
   return {preferences:{text_scale,reduce_motion},defaults:displayDefaults};
  });
 }
 async savePrivacyPreferences(token:string,input:unknown){
  return this.db.transaction(async tx=>{
   const id=await this.lockPreferencesOwner(token,tx);
   if(!input||typeof input!=='object'||Array.isArray(input)||Object.keys(input).length!==2||
    !('feed_sharing' in input)||typeof input.feed_sharing!=='boolean'||
    !('marketing_allowed' in input)||typeof input.marketing_allowed!=='boolean')throw new OrderError(400,'Invalid privacy preferences');
   const {feed_sharing,marketing_allowed}=input;
   await tx.query(`INSERT INTO customer_privacy_preferences(customer_id,feed_sharing,marketing_allowed) VALUES($1,$2,$3)
    ON CONFLICT(customer_id) DO UPDATE SET feed_sharing=EXCLUDED.feed_sharing,marketing_allowed=EXCLUDED.marketing_allowed`,[id,feed_sharing,marketing_allowed]);
   if(!marketing_allowed)await tx.query(`UPDATE customer_notification_preferences
    SET preferences=jsonb_set(preferences,'{marketing,enabled}','false'::jsonb)
    WHERE customer_id=$1 AND preferences #> '{marketing,enabled}'='true'::jsonb`,[id]);
   return {preferences:{feed_sharing,marketing_allowed},defaults:privacyDefaults};
  });
 }
 async saveProfile(token:string,input:BuyerProfile):Promise<BuyerProfile>{
  const displayName=input.display_name.trim();
  const handle=input.handle.trim().replace(/^@/,'').toLowerCase();
  const bio=input.bio.trim();
  const tags=input.game_tags.map(tag=>tag.trim()).filter(Boolean);
  const seenTags=new Set<string>();
  const gameTags=tags.filter(tag=>{
   const key=tag.toLowerCase();
   if(seenTags.has(key))return false;
   seenTags.add(key);
   return true;
  });
  if(!displayName||!/^[a-z0-9_]{3,30}$/.test(handle))throw new OrderError(400,'Invalid profile name or handle');
  try{
   return await this.db.transaction(async tx=>{
    const {id}=await this.authenticate(token,tx);
    const {rows}=await tx.query(
     `INSERT INTO customer_public_profiles(customer_id,display_name,handle,bio,game_tags) VALUES($1,$2,$3,$4,$5::jsonb)
      ON CONFLICT(customer_id) DO UPDATE SET display_name=EXCLUDED.display_name,handle=EXCLUDED.handle,bio=EXCLUDED.bio,game_tags=EXCLUDED.game_tags
      RETURNING display_name,handle,bio,game_tags`,[id,displayName,handle,bio,JSON.stringify(gameTags)],
    );
    return rows[0];
   });
  }catch(error){
   if(error&&typeof error==='object'&&'code' in error&&error.code==='23505')throw new OrderError(409,'Profile handle is unavailable');
   throw error;
  }
 }
 async logout(token:string){await this.db.query('DELETE FROM customer_sessions WHERE token_hash=$1',[digest(token)]);}
}
