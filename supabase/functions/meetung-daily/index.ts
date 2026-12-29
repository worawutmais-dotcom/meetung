import wp from "npm:web-push@3.6.7"
Deno.serve(async(req)=>{
 if(req.method!=='POST')return new Response('',{status:405})
 const token=req.headers.get('x-job')
 if(!token)return new Response('',{status:403})
 const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
 const rpc=async(expired:string|null=null)=>{
 const r=await fetch(Deno.env.get('SUPABASE_URL')+'/rest/v1/rpc/mt_dispatch',{method:'POST',headers:{apikey:key,Authorization:'Bearer '+key,'Content-Type':'application/json'},body:JSON.stringify({token,candidate:JSON.stringify(wp.generateVAPIDKeys()),expired})})
 if(!r.ok)throw Error('db')
 return r.json()
 }
 const data=await rpc()
 if(!data)return new Response('',{status:403})
 let sent=0,failed=0
 await Promise.all((data.devices||[]).map(async({id,sub}:any)=>{
 try{
 const u=new URL(sub.endpoint)
 if(u.protocol!=='https:'||!/(^fcm\.googleapis\.com$|(^|\.)push\.apple\.com$|^updates\.push\.services\.mozilla\.com$|(^|\.)notify\.windows\.com$)/.test(u.hostname))return
 const request=wp.generateRequestDetails(sub,null,{TTL:21600,vapidDetails:{subject:'https://worawutmais-dotcom.github.io/meetung/',...data.keys}})
 const r=await fetch(request.endpoint,{method:'POST',headers:request.headers,redirect:'error',signal:AbortSignal.timeout(10000)})
 if(r.ok)sent++;else{failed++;if([404,410].includes(r.status))await rpc(id)}
 }catch{failed++}
 }))
 return Response.json({publicKey:data.keys.publicKey,sent,failed})
})