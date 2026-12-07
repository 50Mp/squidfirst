import fastifyStatic from '@fastify/static';import {resolve} from 'node:path';import type {FastifyInstance} from 'fastify';
const telegramWebFrame='https://web.telegram.org';

export function adminStatic(app:FastifyInstance,root=resolve('admin-ui/dist'),allowTelegramWebFrame=false){
 const frameAncestors=allowTelegramWebFrame?telegramWebFrame:"'none'";
 app.register(fastifyStatic,{root,prefix:'/admin-app/',wildcard:true,setHeaders(res,path){res.header('X-Content-Type-Options','nosniff');res.header('Referrer-Policy','no-referrer');res.header('Content-Security-Policy',"default-src 'self'; script-src 'self' https://telegram.org; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: https:; connect-src 'self' https://admin.cffirst.com; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors "+frameAncestors);res.header('Cache-Control',path.endsWith('.html')?'no-store':'public, max-age=3600');}});
}

export function serveAdminExpo(app:FastifyInstance,root:string,allowTelegramWebFrame=false){
 const frameAncestors=allowTelegramWebFrame?telegramWebFrame:"'none'";
 app.register(async preview=>{
  preview.addHook('onRoute',route=>{route.config={...route.config,adminRoute:true};});
  preview.register(fastifyStatic,{root,prefix:'/admin-app-expo/',decorateReply:false,setHeaders(res){
   res.header('Cache-Control','no-store');
   res.header('X-Content-Type-Options','nosniff');
   // React Native Web injects styles at runtime.
   res.header('Content-Security-Policy',"default-src 'self'; script-src 'self' https://telegram.org; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'self'; frame-ancestors "+frameAncestors);
  }});
 });
}
