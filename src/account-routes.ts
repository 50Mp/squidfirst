import type { FastifyInstance } from 'fastify';
import type { Accounts,BuyerProfile } from './accounts.js';
import type { CustomerChat } from './customer-chat.js';
import { sessionToken } from './session.js';
import { OrderError } from './orders.js';
import {sendChatAttachment} from './chat-attachment.js';

export function accountRoutes(app:FastifyInstance,accounts:Accounts,chat:CustomerChat){
 const customer={customerRoute:true};
 const credentials={body:{type:'object',additionalProperties:false,required:['username','password'],properties:{username:{type:'string',minLength:3,maxLength:30},password:{type:'string',minLength:12,maxLength:128}}}};
 const profileFields={
  display_name:{type:'string',minLength:1,maxLength:40},handle:{type:'string',minLength:3,maxLength:31},
  bio:{type:'string',maxLength:160},game_tags:{type:'array',maxItems:5,items:{type:'string',minLength:1,maxLength:24}},
 };
 const origin=process.env.PUBLIC_ORIGIN||`http://127.0.0.1:${process.env.PORT||3000}`;
 app.addHook('onRequest',async(req)=>{
  if(['POST','PUT','PATCH','DELETE'].includes(req.method)&&req.routeOptions.config.customerRoute){
   if(req.headers.origin&&req.headers.origin!==origin)throw new OrderError(403,'Invalid request origin');
   if(req.headers.cookie?.includes('squid_session=')&&!req.headers.authorization&&req.headers.origin!==origin)throw new OrderError(403,'Authenticated browser writes require the configured origin');
  }
 });
 const cookie=(value:string,maxAge=2592000)=>`squid_session=${value}; HttpOnly; SameSite=Lax; Path=/; Max-Age=${maxAge}${process.env.NODE_ENV==='production'?'; Secure':''}`;
 for(const action of ['register','login'] as const){
  app.post<{Body:{username:string;password:string}}>(`/auth/${action}`,{config:{...customer,rateLimit:{max:5,timeWindow:'1 minute'}},schema:credentials},async(req,reply)=>{
   const result=await accounts[action](req.body.username,req.body.password);
   return reply.header('Cache-Control','no-store').header('Set-Cookie',cookie(result.token)).send({user:result.user});
  });
 }
 app.get('/auth/me',{config:customer},async(req,reply)=>reply.header('Cache-Control','no-store').send({user:await accounts.authenticate(sessionToken(req))}));
 app.post('/auth/logout',{config:customer},async(req,reply)=>{await accounts.logout(sessionToken(req));return reply.header('Set-Cookie',cookie('',0)).send({ok:true});});
 app.get('/account/notification-preferences',{config:customer},async(req,reply)=>{
  const result=await accounts.notificationPreferences(sessionToken(req));
  return reply.header('Cache-Control','private, no-store').send(result);
 });
 app.put('/account/notification-preferences',{config:{...customer,rateLimit:{max:10,timeWindow:'1 minute'}},bodyLimit:4096},async(req,reply)=>{
  const result=await accounts.saveNotificationPreferences(sessionToken(req),req.body);
  return reply.header('Cache-Control','private, no-store').send(result);
 });
 app.get('/account/privacy-preferences',{config:customer},async(req,reply)=>{
  const result=await accounts.privacyPreferences(sessionToken(req));
  return reply.header('Cache-Control','private, no-store').send(result);
 });
 app.put('/account/privacy-preferences',{config:{...customer,rateLimit:{max:10,timeWindow:'1 minute'}},bodyLimit:4096},async(req,reply)=>{
  const result=await accounts.savePrivacyPreferences(sessionToken(req),req.body);
  return reply.header('Cache-Control','private, no-store').send(result);
 });
 app.get('/account/display-preferences',{config:customer},async(req,reply)=>{
  const result=await accounts.displayPreferences(sessionToken(req));
  return reply.header('Cache-Control','private, no-store').send(result);
 });
 app.put('/account/display-preferences',{config:{...customer,rateLimit:{max:10,timeWindow:'1 minute'}},bodyLimit:4096},async(req,reply)=>{
  const result=await accounts.saveDisplayPreferences(sessionToken(req),req.body);
  return reply.header('Cache-Control','private, no-store').send(result);
 });
 app.get('/account/profile',{config:customer},async(req,reply)=>{
  const profile=await accounts.profile(sessionToken(req));
  return reply.header('Cache-Control','private, no-store').send({profile});
 });
 app.put<{Body:BuyerProfile}>('/account/profile',{
  config:{...customer,rateLimit:{max:10,timeWindow:'1 minute'}},
  schema:{body:{type:'object',additionalProperties:false,required:Object.keys(profileFields),properties:profileFields}},
  preValidation:async req=>{
   if(req.body&&typeof req.body==='object'&&Object.keys(req.body).some(key=>!Object.hasOwn(profileFields,key))){
    throw new OrderError(400,'Unexpected profile field');
   }
  },
 },async(req,reply)=>{
  const profile=await accounts.saveProfile(sessionToken(req),req.body);
  return reply.header('Cache-Control','private, no-store').send({profile});
 });
 app.get<{Querystring:{after?:string}}>('/chat',{config:customer,schema:{querystring:{type:'object',properties:{after:{type:'string',pattern:'^[0-9]{1,15}$'}}}}},async(req,reply)=>reply.header('Cache-Control','no-store').send(await chat.read(sessionToken(req),Number(req.query.after??0))));
 app.get<{Params:{messageId:string}}>('/chat/messages/:messageId/attachment',{config:customer},async(req,reply)=>
  sendChatAttachment(reply,await chat.customerAttachment(sessionToken(req),req.params.messageId)));
 app.post<{Body:{text:string;client_message_id:string}}>('/chat/messages',{config:{...customer,rateLimit:{max:10,timeWindow:'1 minute'}},schema:{body:{type:'object',required:['text','client_message_id'],additionalProperties:false,properties:{text:{type:'string',minLength:1,maxLength:2000},client_message_id:{type:'string',minLength:8,maxLength:100}}}}},req=>chat.customerMessage(sessionToken(req),req.body.text,req.body.client_message_id));
 app.get('/admin/chat-rooms',()=>chat.adminRooms());
}
