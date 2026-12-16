import test from 'node:test'
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {mkdtemp, rm, rmdir} from 'node:fs/promises'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {createServer} from 'node:net'
import {request} from 'node:http'
import {DatabaseSync} from 'node:sqlite'
import {accounts} from './accounts.js'

const origin='https://mutualtown.cn'
const host=new URL(origin).host
const smtp={SMTP_HOST:'127.0.0.1',SMTP_PORT:'1',SMTP_USER:'unused',SMTP_PASS:'unused',SMTP_FROM:'test@example.test'}

async function freePort(){
 const server=createServer()
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
 const port=server.address().port
 await new Promise(resolve=>server.close(resolve))
 return port
}

test('public account server exposes only the account surface on the configured origin',async t=>{
 const dir=await mkdtemp(join(tmpdir(),'mutual-public-'))
 const port=await freePort()
 const child=spawn(process.execPath,['server.js','--accounts'],{
  cwd:import.meta.dirname,
  env:{PATH:process.env.PATH,SystemRoot:process.env.SystemRoot,MUTUAL_DB:join(dir,'mutual.sqlite'),MUTUAL_PORT:String(port),MUTUAL_ORIGIN:origin,...smtp},
  stdio:['ignore','pipe','pipe']
 })
 t.after(async()=>{
  if(child.exitCode===null&&child.signalCode===null){
   const stopped = new Promise(resolve=>child.once('exit',resolve))
   child.kill()
   await stopped
  }
  for(const suffix of ['','-shm','-wal','-journal'])await rm(join(dir,'mutual.sqlite'+suffix),{force:true})
  await rmdir(dir)
 })
 let timer
 try{await Promise.race([
  new Promise((resolve,reject)=>{child.stdout.on('data',chunk=>{if(chunk.toString().includes(origin))resolve()});child.once('exit',code=>reject(Error(`server exited ${code}`))) }),
  new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('server startup timeout')),5000)})
 ])}finally{clearTimeout(timer)}
 const call=(path,{method='GET',headers={},body}={})=>new Promise((resolve,reject)=>{
  const req=request({hostname:'127.0.0.1',port,path,method,headers:{Host:host,...headers}},res=>{
   let text='';res.setEncoding('utf8');res.on('data',chunk=>text+=chunk);res.on('end',()=>resolve({status:res.statusCode,headers:res.headers,body:text}))
  });req.on('error',reject);req.end(body)
 })
 assert.deepEqual(JSON.parse((await call('/health')).body),{ok:true})
 assert.deepEqual(JSON.parse((await call('/session')).body),{demo:false,localMail:false,email:null,managed:[]})
 assert.equal((await call('/session',{headers:{Origin:'https://elsewhere.example'}})).status,403)
 assert.equal((await call('/session',{headers:{Host:'elsewhere.example'}})).status,403)
 const frame={headers:{'Sec-Fetch-Dest':'iframe'}}
 for(const path of ['/?source=contest','/index.html','/preview']){
  const preview=await call(path,frame)
  assert.equal(preview.status,200)
  assert.equal(preview.headers['x-frame-options'],undefined)
  assert.equal(preview.headers['set-cookie'],undefined)
  assert.equal(preview.headers['cache-control'],'no-store')
  assert.equal(preview.headers['cloudflare-cdn-cache-control'],undefined)
  assert.match(preview.headers['content-security-policy'],/default-src 'none';.*frame-ancestors https:\/\/app\.merryshipmas\.com$/)
  assert.doesNotMatch(preview.body,/<script|<form|flutter_bootstrap|\/session/i)
  assert.match(preview.body,/href="\/\?try=chat"/)
 }
 const framed=await call('/?tester_tag=peer%2B4%22%26x&other=private',frame)
 assert.equal(framed.body.match(/tester_tag=peer%2B4%22%26x/g)?.length,2)
 assert.doesNotMatch(framed.body,/other=private|<script/)
 for(const path of ['/sign-in','/session','/avatars/guest/ai','/preview.html']){
  assert.equal((await call(path,frame)).headers['x-frame-options'],'DENY')
 }
 const normal=await call('/')
 assert.equal(normal.headers['x-frame-options'],'DENY')
 assert.equal(normal.headers.vary,'Sec-Fetch-Dest')
 const document={headers:{'Sec-Fetch-Dest':'document',Cookie:'__Host-mutual=unused'}}
 for(const path of ['/','/join','/index.html','/?try=chat&tester_tag=another']){
  const shell=await call(path,document)
  assert.equal(shell.status,200)
  assert.equal(shell.body,normal.body)
  assert.equal(shell.headers['cloudflare-cdn-cache-control'],'public, max-age=3600')
  assert.equal(shell.headers['cache-control'],'no-store')
  assert.equal(shell.headers['set-cookie'],undefined)
 }
 for(const path of ['/session','/sign-in','/welcome-avatars','/avatars/guest/ai','/preview','/chat-files/42','/assets/missing.ttf']){
  const privateResponse=await call(path,document)
  assert.equal(privateResponse.headers['cache-control'],'no-store')
  assert.equal(privateResponse.headers['cloudflare-cdn-cache-control'],undefined)
 }
 for(const path of ['/mailbox','/comparison.html','/test.html'])assert.equal((await call(path)).status,404)
 assert.equal((await call('/demo',{method:'POST',headers:{Origin:origin,'Content-Type':'application/json'},body:'{}'})).status,404)
})

test('public account cookies and MCP configuration use HTTPS',async()=>{
 const db=new DatabaseSync(':memory:')
 try{
  const account=accounts({db,managedBy:()=>[]},{origin,localMail:false,env:smtp})
  const headers=new Headers()
  const res={appendHeader:(key,value)=>headers.append(key,value)}
  await account.signIn('/auth/logout',{headers:{}},res,{})
  const cookie=headers.get('set-cookie')
  assert.match(cookie,/^__Host-mutual=;/)
  assert.match(cookie,/; HttpOnly; SameSite=Strict; Secure$/)
  assert.equal(account.config('sample','local-test-token').mcpServers['mutual-sample'].url,`${origin}/mcp`)
 }finally{db.close()}
})
