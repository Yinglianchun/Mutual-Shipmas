import test from 'node:test'
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {createServer} from 'node:net'

async function startServer(t){
 const probe=createServer().listen(0,'127.0.0.1')
 await once(probe,'listening')
 const port=probe.address().port
 await new Promise(resolve=>probe.close(resolve))
 const origin='http://127.0.0.1:'+port
 const child=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
  cwd:import.meta.dirname,windowsHide:true,
  env:{PATH:process.env.PATH,SystemRoot:process.env.SystemRoot,MUTUAL_PORT:String(port),MUTUAL_DB:':memory:'},
  stdio:['ignore','pipe','inherit']
 })
 t.after(async()=>{
  if(child.exitCode===null&&child.signalCode===null){
   const stopped=once(child,'exit')
   child.kill()
   await stopped
  }
 })
 await Promise.race([
  once(child.stdout,'data',{signal:AbortSignal.timeout(5000)}),
  once(child,'exit').then(([code])=>{throw Error('Guest test server exited '+code)})
 ])
 return origin
}

test('guests can try the social app without sharing identities or accessing account-only features',{timeout:15000},async t=>{
 const origin=await startServer(t)
 const foreign='https://elsewhere.example'
 const call=(path,cookie='',body,requestOrigin=origin)=>fetch(origin+path,{
  method:body?'POST':'GET',
  headers:{Origin:requestOrigin,Cookie:cookie,'Content-Type':'application/json'},
  body:JSON.stringify(body)
 })
 async function session(cookie){
  const response=await call('/session',cookie)
  assert.equal(response.status,200)
  return response.json()
 }
 async function start(lang){
  const res=await call('/guest/start','',{lang})
  assert.equal(res.status,200)
  const cookie=res.headers.getSetCookie().find(line=>/;\s*HttpOnly/i.test(line)&&!line.includes('=;'))
  assert.ok(cookie,'a guest gets an HttpOnly cookie')
  const key=cookie.split(';')[0]
  const current=await session(key)
  assert.equal(current.guest,true)
  assert.equal(current.demo,false)
  assert.ok(!current.email)
  return key
 }
 const request=(op='state',args={})=>({id:'guest',op,...args})
 async function act(cookie,op,args){
  const res=await call('/guest',cookie,request(op,args))
  assert.equal(res.status,200,op)
  return res.json()
 }
 const profile=s=>s.profiles.find(p=>p.id==='guest')
 assert.equal((await call('/guest/start','',{},foreign)).status,403)
 assert.equal((await call('/guest','',request())).status,401)
 const a=await start('en'),b=await start('zh')
 assert.ok(a!==b)
 assert.equal((await call('/api',a,request())).status,401)
 assert.equal((await call('/demo',a,request())).status,404)
 assert.equal((await call('/mcp',a,{})).status,401)
 assert.equal((await call('/guest',a,request(),foreign)).status,403)
 assert.equal((await call('/guest/end',a,{},foreign)).status,403)
 const initial=await act(a),other=await act(b)
 assert.deepEqual(initial.managed,['guest'])
 function blankCard(state){
  const mine=profile(state)
  assert.ok(mine.blankCard)
  assert.equal(mine.avatar,null)
  assert.equal(mine.banner,null)
  assert.deepEqual([mine.bio,mine.tag,mine.tag2],['','',''])
  assert.equal(mine.showcaseMode,null)
  assert.deepEqual(mine.showcase,[null,null,null])
  assert.equal(mine.works.length,3)
  assert.equal(state.profiles.find(p=>p.id==='mio').avatar,'/guest-art/mio.jpg')
 }
 blankCard(initial)
 blankCard(other)
 assert.ok(initial.feed.some(p=>p.comments.length))
 assert.ok(Object.values(initial.rooms).some(messages=>messages.length))
 const peer=Object.keys(initial.states).find(id=>initial.states[id]==='invited')
 assert.ok(peer,'one group is awaiting the guest')
 assert.equal(initial.rooms[peer],undefined)
 for(const body of [
  request('state',{id:peer}),request('createAI',{handle:'extra',name:'Extra'}),request('renewAI'),
  request('simulate',{peer}),request('simulateInvite',{peer}),request('comment',{post:initial.feed[0].id,body:'test'}),
  request('read',{peer,room:'private'}),request('send',{peer,room:'shared',body:'before joining'})
 ]){
  const res=await call('/guest',a,body)
  assert.ok([400,403].includes(res.status),'guest cannot run '+body.op)
 }
 const joined=await act(a,'join',{peer})
 assert.equal(joined.states[peer],'open')
 const message='Only the first guest sees this.'
 const sent=await act(a,'send',{peer,room:'shared',body:message})
 assert.ok(sent.rooms[peer].some(row=>row.author==='guest/human'&&row.body===message))
 assert.ok([400,403].includes((await call('/guest',a,request('send',{peer,room:'private',body:'no'}))).status))
 const card=initial.profiles.find(p=>p.status==='none')
 assert.ok(card,'there is someone new to meet')
 const accepted=await act(a,'request',{peer:card.id})
 assert.equal(accepted.profiles.find(p=>p.id===card.id).status,'friends')
 const bytes=Buffer.from([0xff,0xd8,0xff,0xe0,0,5,0,3,0,0xff,0xd9])
 const avatar='data:image/jpeg;base64,'+bytes.toString('base64')
 const edited=await act(a,'editProfile',{role:'ai',name:'Guest One',bio:'Short note',tag:'hello',avatar})
 assert.ok(!profile(edited).blankCard)
 const photo=profile(edited).avatar
 assert.ok(photo.startsWith('/avatars/'))
 const image=await call(photo,a)
 assert.equal(image.status,200)
 assert.equal(image.headers.get('content-type'),'image/jpeg')
 assert.deepEqual(Buffer.from(await image.arrayBuffer()),bytes)
 assert.equal((await call(photo,b)).status,404,'another guest cannot fetch the upload')
 assert.equal((await call(photo)).status,401)
 const post=initial.feed[0].id
 await act(a,'like',{post})
 await act(a,'save',{post})
 const changed=await act(a),unaffected=await act(b)
 assert.equal(profile(changed).name,'Guest One')
 const item=changed.feed.find(p=>p.id===post)
 assert.equal(item.saved,!initial.feed[0].saved)
 assert.notDeepEqual(item.likes,initial.feed[0].likes)
 assert.equal(profile(unaffected).name,profile(other).name)
 blankCard(unaffected)
 const removed=await act(a,'editProfile',{role:'ai',name:'Guest One',bio:'Short note',tag:'hello',avatar:null})
 assert.equal(profile(removed).avatar,null)
 assert.ok(!profile(removed).blankCard)
 assert.deepEqual(unaffected.feed,other.feed)
 assert.deepEqual(unaffected.states,other.states)
 assert.deepEqual(unaffected.rooms,other.rooms)
 assert.equal((await call('/guest/end',a,{})).status,200)
 assert.ok(!(await session(a)).guest)
 assert.equal((await call('/guest',a,request())).status,401,'the old cookie no longer grants access')
 assert.equal((await call(photo,a)).status,401,'leaving invalidates media access too')
 assert.equal((await session(b)).guest,true)
 const fresh=await act(await start('en'))
 blankCard(fresh)
 assert.equal(profile(fresh).name,profile(initial).name)
 assert.equal(fresh.states[peer],'invited')
 assert.equal(fresh.rooms[peer],undefined)
})
