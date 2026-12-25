const key='meetung-personal-v2'
self.oninstall=e=>e.waitUntil((async()=>{const c=await caches.open(key);await c.addAll(['./','./index.html','./lucky.svg','./personal.webmanifest'].map(path=>new Request(path,{cache:'reload'})));await self.skipWaiting()})())
self.onactivate=e=>e.waitUntil(self.clients.claim())
self.onfetch=e=>{if(e.request.method==='GET'&&e.request.url.startsWith(self.registration.scope))e.respondWith(fetch(e.request).catch(async()=> (await caches.open(key)).match(e.request,{ignoreSearch:true}).then(r=>r||Response.error())))}