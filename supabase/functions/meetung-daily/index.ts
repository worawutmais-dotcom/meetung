import wp from "npm:web-push@3.6.7"
Deno.serve(async(req)=>{
 if(req.method!=='POST')return new Response('',{status:405})
 const token=req.headers.get('x-job')
 if(!token)return new Response('',{status:403})
 const key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!
 const test=(await req.json().catch(()=>({}))).test===true
 const rpc=async(expired:string|null=null,result=0)=>{
 const r=await fetch(Deno.env.get('SUPABASE_URL')+'/rest/v1/rpc/'+(test?'mt_run_tests':'mt_dispatch'),{method:'POST',headers:{apikey:key,Authorization:'Bearer '+key,'Content-Type':'application/json'},body:JSON.stringify(test?{token,ticket:expired,result}:{token,candidate:JSON.stringify(wp.generateVAPIDKeys()),expired})})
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
 const request=wp.generateRequestDetails(sub,JSON.stringify(test?{test:id}:{daily:true}),{TTL:21600,vapidDetails:{subject:'https://worawutmais-dotcom.github.io/meetung/',...data.keys}})
 const r=await fetch(request.endpoint,{method:'POST',headers:request.headers,body:request.body||undefined,redirect:'error',signal:AbortSignal.timeout(10000)})
 if(test)await rpc(id,r.status);if(r.ok)sent++;else{failed++;if(!test&&[404,410].includes(r.status))await rpc(id)}
 }catch{failed++;if(test)await rpc(id,-1)}
 }))
 return Response.json({publicKey:data.keys.publicKey,sent,failed})
})