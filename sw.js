const key='meetung-emerald-v18'
self.oninstall=e=>e.waitUntil((async()=>{const c=await caches.open(key);await c.addAll(['./','./index.html','./lucky.svg','./personal.webmanifest'].map(path=>new Request(path,{cache:'reload'})));await self.skipWaiting()})())
self.onactivate=e=>e.waitUntil(self.clients.claim())
self.onfetch=e=>{if(e.request.method==='GET'&&e.request.url.startsWith(self.registration.scope))e.respondWith(fetch(e.request).catch(async()=> (await caches.open(key)).match(e.request,{ignoreSearch:true}).then(r=>r||Response.error())))}

self.addEventListener('push',e=>e.waitUntil((async()=>{
 let ticket
 try{ticket=e.data?.json()?.test}catch{}
 const windows=await clients.matchAll({type:'window',includeUncontrolled:true})
 await self.registration.showNotification('Meetung',{body:ticket?'ทดสอบสำเร็จ · ได้รับข้อความจากเซิร์ฟเวอร์':'มีรอบรับเงินที่ต้องตรวจสอบ เปิดดูในปฏิทิน',icon:'./lucky.svg',tag:ticket||'meetung-due',data:{test:!!ticket}})
 if(ticket){
 const endpoint='https://ozukgwpljepsnirppuma.supabase.co',apikey='sb_publishable_XEjgwx_x7MsTFjEwp0JPow_0qNf7IW8'
 await fetch(endpoint+'/rest/v1/rpc/mt_seen',{method:'POST',headers:{apikey,'Content-Type':'application/json'},body:JSON.stringify({ticket,closed:windows.length===0})})
 }
})()))
self.addEventListener('notificationclick',e=>{e.notification.close();e.waitUntil(clients.openWindow(self.registration.scope+(e.notification.data?.test?'#push':'#calendar')))})