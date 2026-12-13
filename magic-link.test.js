import test from 'node:test'
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {createServer} from 'node:net'

async function unusedPort(){
 const server=createServer()
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 const port=server.address().port
 await new Promise(resolve=>server.close(resolve))
 return port
}

function browser(origin){
 const cookies=new Map()
 return async(path,{method='GET',body,requestOrigin=origin}={})=>{
  const headers={Origin:requestOrigin,Cookie:[...cookies].map(([key,value])=>`${key}=${value}`).join('; ')}
  if(body!==undefined)headers['Content-Type']='application/json'
  const response=await fetch(origin+path,{method,headers,body:body===undefined?undefined:JSON.stringify(body)})
  for(const line of response.headers.getSetCookie()){
   const [key,value]=line.split(';',1)[0].split('=')
   if(value)cookies.set(key,value);else cookies.delete(key)
  }
  return {status:response.status,body:await response.text(),cookies:response.headers.getSetCookie()}
 }
}

test('magic link is browser bound, one use, and exclusive with the six digit code', {timeout:15000},async t=>{
 const port=await unusedPort()
 const origin=`http://127.0.0.1:${port}`
 const child=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
  cwd:import.meta.dirname,windowsHide:true,
  env:{PATH:process.env.PATH,SystemRoot:process.env.SystemRoot,MUTUAL_DB:':memory:',MUTUAL_PORT:String(port)},
  stdio:['ignore','pipe','pipe']
 })
 t.after(async()=>{if(child.exitCode===null){child.kill();await new Promise(resolve=>child.once('exit',resolve))}})
 let timer
 try{await Promise.race([
  new Promise((resolve,reject)=>{child.stdout.on('data',chunk=>{if(chunk.toString().includes(origin))resolve()});child.once('exit',code=>reject(Error(`server exited ${code}`))) }),
  new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('server startup timeout')),5000)})
 ])}finally{clearTimeout(timer)}

 const rain=browser(origin),other=browser(origin)
 const post=(request,path,body,options)=>request(path,{method:'POST',body,...options})
 const email='magic@example.test'
 assert.equal((await post(rain,'/auth/code',{email,language:'zh'})).status,200)
 const mailbox=(await rain('/mailbox')).body
 const link=mailbox.match(new RegExp(`${origin.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')}/sign-in#zh\\.([A-Za-z0-9_-]{43})`))
 const code=mailbox.match(/<strong>(\d{6})<\/strong>/)?.[1]
 assert.ok(link,'local inbox contains a Chinese magic link')
 assert.ok(code,'local inbox contains a six digit code')
 assert.equal((await rain('/sign-in')).status,200)
 assert.equal(JSON.parse((await rain('/session')).body).email,null,'opening link page does not consume the token')
 assert.equal((await post(other,'/auth/link',{token:link[1]})).status,400)
 assert.equal((await post(rain,'/auth/link',{token:link[1]},{requestOrigin:'https://elsewhere.example'})).status,403)
 assert.equal(JSON.parse((await rain('/session')).body).email,null)
 assert.equal((await post(rain,'/auth/link',{token:link[1]})).status,200)
 assert.equal(JSON.parse((await rain('/session')).body).email,email)
 assert.equal((await post(rain,'/auth/link',{token:link[1]})).status,400)
 assert.equal((await post(other,'/auth/verify',{email,code})).status,400)

 const codeEmail='code-first@example.test'
 assert.equal((await post(other,'/auth/code',{email:codeEmail,language:'zh'})).status,200)
 const second=(await other('/mailbox')).body
 const secondToken=second.match(/\/sign-in#zh\.([A-Za-z0-9_-]{43})/)?.[1]
 const secondCode=second.match(/<strong>(\d{6})<\/strong>/)?.[1]
 assert.ok(secondToken)
 assert.ok(secondCode)
 assert.equal((await post(other,'/auth/verify',{email:codeEmail,code:secondCode})).status,200)
 assert.equal((await post(other,'/auth/link',{token:secondToken})).status,400)
})
