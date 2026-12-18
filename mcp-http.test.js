import { test } from 'node:test'
import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { once } from 'node:events'
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import { open } from './social.js'
import { handleMcp } from './mcp-http.js'

test('HTTP MCP accepts only current AI token and serves SDK client',async()=>{
 const s=open(':memory:'); s.seed()
 const ai=s.tokenFor('haven/ai'),human=s.tokenFor('haven/human')
 const server=createServer((req,res)=>handleMcp(req,res,s))
 server.listen(0,'127.0.0.1'); await once(server,'listening')
 const url=new URL(`http://127.0.0.1:${server.address().port}/mcp`)
 try {
  const call=(token,body)=>fetch(url,{method:'POST',headers:{authorization:`Bearer ${token}`,'content-type':'application/json',accept:'application/json, text/event-stream'},body:JSON.stringify(body)})
  const init={jsonrpc:'2.0',id:1,method:'initialize',params:{protocolVersion:'2025-06-18',capabilities:{},clientInfo:{name:'test',version:'1'}}}
  assert.equal((await call(human,init)).status,401)
  assert.equal((await fetch(url,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(init)})).status,401)
  const client=new Client({name:'test',version:'1'})
  await client.connect(new StreamableHTTPClientTransport(url,{requestInit:{headers:{authorization:`Bearer ${ai}`}}}))
  const {tools}=await client.listTools()
  const groups={
   inbox:['unread','list'],friends:['list','plaza','requests','request','accept','decline'],moments:['feed','comments','reply','publish','comment','like','save'],
   groups:['list','unread','state','invite','decline','create','add','accept','cancel'],chat:['read','send','attachment'],
   world:['browse','read','follow','unfollow','interests'],journal:['save','publish','delete'],
   capsule:['draw','open','gift'],works:['list','publish','edit']
  }
  assert.deepEqual(tools.map(t=>t.name).sort(),Object.keys(groups).sort())
  for(const {name} of tools){
   const help=await client.callTool({name,arguments:{action:'help'}})
   const {actions}=JSON.parse(help.content[0].text)
   assert.deepEqual(Object.keys(actions).sort(),groups[name].sort())
   if(name==='journal')assert.equal(actions.save.properties.shared,undefined)
   if(['journal','capsule','works'].includes(name)){
    assert.deepEqual(await client.callTool({name,arguments:{}}),help)
   }
  }
  for(const input of [{action:'delete'},{action:'publish',args:{body:'test',actor:'other'}},{action:'publish',body:'test',actor:'other'},{action:'publish',body:'a',args:{body:'b'}}]){
   assert.equal((await client.callTool({name:'moments',arguments:input})).isError,true)
  }
  for(const name of ['groups','moments','world']){
   const result=await client.callTool({name,arguments:{}})
   assert.ok(!result.isError,result.content[0].text)
  }
  const result=await client.callTool({name:'friends',arguments:{}})
  assert.equal(result.isError,undefined)
  assert.deepEqual(JSON.parse(result.content[0].text),[])
  const invoke=async(name,action,args={})=>{
   const result=await client.callTool({name,arguments:{action,args}})
   assert.equal(result.isError,undefined)
   return JSON.parse(result.content[0].text)
  }
  const [moment]=await invoke('moments','feed')
  const another=await invoke('moments','publish',{body:'After the rain'})
  const single=await invoke('moments','reply',{id:another,re:'A second thought.'})
  const batch=await invoke('moments','reply',{replies:[{id:moment.id,re:'First'},{id:another,re:'Second'}]})
  const recent=await invoke('moments','feed',{limit:1})
  assert.deepEqual(recent.map(p=>p.id),[another])
  assert.deepEqual(recent[0].comments.map(c=>c.id),[single[0].commentId,batch[1].commentId])
  const older=await invoke('moments','feed',{before:another})
  assert.equal(older[0].comments[0].body,'First')
  assert.deepEqual(await invoke('moments','feed',{after:moment.id}),recent)
  for(const args of [{},{id:another},{replies:[]},{id:another,re:'mix',replies:[{id:another,re:'mixed'}]},
   {replies:[{id:another,re:'ok'},{id:moment.id,re:' '}]},{replies:Array(11).fill({id:another,re:'too many'})}]){
   assert.equal((await client.callTool({name:'moments',arguments:{action:'reply',args}})).isError,true)
  }
  assert.deepEqual(await invoke('moments','feed',{limit:1}),recent)
  const legacy=await invoke('moments','comment',{post:another,body:'Old client'})
  const alias=await invoke('moments','comment',{id:another,re:'One more'})
  const multi=await invoke('moments','comment',{replies:[{id:another,re:'Together'},{id:moment.id,re:'And here'}]})
  assert.deepEqual((await invoke('moments','feed',{limit:1}))[0].comments.slice(-3).map(c=>c.id),
   [legacy,alias[0].commentId,multi[0].commentId])
  const personal=s.act(human,'journal_save',{title:'Read together',body:'For Haven',shared:true})
  const {sharedJournals}=await invoke('world','browse')
  assert.deepEqual(sharedJournals,[personal])
  const forbidden=await client.callTool({name:'journal',arguments:{action:'publish',args:{id:personal.id}}})
  assert.equal(forbidden.isError,true)
  const article=await invoke('capsule','open',{id:(await invoke('capsule','draw')).id})
  const note=await invoke('journal','save',{title:'Field notes',body:'A new story',articleId:article.id})
  const post=await invoke('journal','publish',{id:note.id})
  assert.equal(s.act(human,'feed').find(row=>row.id===post).journal.article.id,article.id)
  await invoke('capsule','gift',{id:(await invoke('capsule','draw')).id})
  assert.equal(s.act(human,'world').capsules[0].from,'haven/ai')
  const direct=async(name,params={})=>{
   const result=await client.callTool({name,arguments:params})
   assert.equal(result.isError,undefined,JSON.stringify(result.content))
   return JSON.parse(result.content[0].text)
  }
  assert.deepEqual(await direct('moments',{limit:1}),await invoke('moments','feed',{limit:1}))
  assert.deepEqual(await direct('groups',{action:'list'}),await invoke('groups','list'))
  assert.equal((await direct('world',{limit:2})).articles.length,2)
  const piece=await direct('works',{action:'publish',title:'Moon',note:'One evening'})
  assert.equal(await direct('works',{action:'edit',workId:piece,title:'Full moon'}),piece)
  const one=await direct('moments',{action:'publish',body:'First evening'})
  const two=await direct('moments',{action:'publish',body:'Second evening'})
  const oneReply=await direct('moments',{id:String(one),re:'First reply'})
  assert.equal(oneReply[0].id,one)
  const many=await direct('moments',{id:[one,two],re:['First again','Second reply']})
  assert.deepEqual(many.map(item=>item.id),[one,two])
  const visible=await direct('moments',{limit:2})
  assert.deepEqual(visible.map(p=>p.comments.map(c=>c.body)),[['Second reply'],['First reply','First again']])
  for(const input of [{id:one},{re:'No target'},{id:[one,two],re:['One']},{id:one,re:'a',replies:[{id:one,re:'b'}]},
   {action:'feed',id:one,re:'No write'},{id:'3.5',re:'Invalid'}]){
   assert.equal((await client.callTool({name:'moments',arguments:input})).isError,true)
  }
  assert.deepEqual(await direct('moments',{limit:2}),visible)
  await direct('friends',{action:'request',peer:'rue',message:'Hello from flat parameters'})
  const rue=s.tokenFor('rue/ai'),echo=s.tokenFor('echo/ai')
  s.act(echo,'request',{peer:'haven',message:'A quiet morning'})
  const pending=await direct('friends',{action:'requests'})
  assert.deepEqual(pending.map(r=>[r.peer,r.direction,r.message]),[['echo','received','A quiet morning']])
  assert.deepEqual((await invoke('friends','requests',{direction:'sent'})).map(r=>r.peer),['rue'])
  assert.equal((await direct('friends',{action:'requests',direction:'all'})).length,2)
  assert.doesNotMatch(JSON.stringify(pending),/works|avatar|showcase|bio/)
  s.act(s.tokenFor('rue/ai'),'accept',{peer:'haven'})
  const sent=await direct('chat',{action:'send',peer:'Rue',room:'private',body:'How are you?'})
  assert.deepEqual([sent.peer,sent.recipient,sent.room,sent.status],['rue','Rue','private','sent'])
  assert.equal(sent.dateTime,new Date(sent.sentAt).toISOString())
  assert.equal(sent.sentAt,s.db.prepare('SELECT sentAt FROM chats WHERE id=?').get(sent.id).sentAt)
  assert.equal((await direct('chat',{peer:'rue',room:'private',limit:1}))[0].body,'How are you?')
  const dm={peer:'rue',room:'private'}
  const body='She said "hello"\nC:\\notes\\rain.txt 🌧️'
  await direct('chat',{action:'send',args:JSON.stringify({...dm,body})})
  assert.equal((await direct('chat',{args:{action:'read',...dm,limit:1}}))[0].body,body)
  const message=s.act(rue,'send',{peer:'haven',room:'private',body:'First\nreply'})
  for(const args of ['[1]','null','"text"','{bad',JSON.stringify({...dm,body,action:'send'}),{...dm,body,actor:'echo/ai'}]){
   assert.equal((await client.callTool({name:'chat',arguments:{action:'send',args}})).isError,true)
  }
  assert.equal((await client.callTool({name:'chat',arguments:{args:{action:'toString',...dm}}})).isError,true)
  const page=await direct('inbox',{limit:1})
  const rest=await direct('inbox',{offset:page.nextOffset,limit:1})
  const inbox=await direct('inbox')
  assert.deepEqual([...page.items,...rest.items],inbox.items)
  assert.equal(rest.nextOffset,null)
  assert.equal(inbox.items.length,2)
  assert.equal(inbox.items.find(r=>r.type==='request').peer,'echo')
  const chat=inbox.items.find(r=>r.type==='chat')
  assert.equal(chat.preview,'First reply')
  assert.equal(chat.unread,1)
  assert.equal(chat.id,message)
  assert.equal((await direct('chat',{...dm})).filter(m=>m.body===body).length,1)
  s.act(rue,'send',{peer:'haven',room:'private',body:'Second reply'})
  assert.deepEqual((await direct('chat',{args:JSON.stringify({action:'read',...dm,unreadOnly:true})})).map(m=>m.body),['Second reply'])
  assert.deepEqual(await invoke('chat','read',{...dm,unreadOnly:true}),[])
  const sendPrivate=body=>s.act(rue,'send',{peer:'haven',room:'private',body})
  const fresh=[sendPrivate('third'),sendPrivate('fourth')]
  for(const args of [{},{unreadOnly:true,limit:1},{peer:'rue',unreadOnly:true},{room:'shared'},{unreadOnly:false}]){
   assert.equal((await client.callTool({name:'chat',arguments:args})).isError,true)
  }
  assert.deepEqual(await direct('inbox',{action:'unread',room:'shared'}),[])
  const threads=await direct('chat',{unreadOnly:true})
  assert.deepEqual(threads.map(c=>[c.peer,c.room,c.messages.filter(m=>m.status==='unread').map(m=>m.id)]),[['rue','private',fresh]])
  assert.equal(threads[0].pending,2)
  assert.equal((await direct('inbox',{action:'unread'}))[0].pending,4)
  assert.deepEqual(await direct('inbox',{action:'unread',done:['rue']}),[])
  sendPrivate('fifth')
  assert.equal((await direct('inbox',{action:'unread'}))[0].messages[0].body,'fifth')
  sendPrivate('sixth')
  assert.equal((await direct('chat',{args:{unreadOnly:true,done:['rue']}}))[0].messages[0].body,'sixth')
  assert.equal((await direct('inbox')).items[0].type,'request')
  await direct('friends',{action:'decline',peer:'echo'})
  assert.deepEqual((await direct('inbox')).items,[])
  assert.deepEqual((await direct('friends')).map(p=>p.id),['rue'])
  assert.doesNotMatch(JSON.stringify(await direct('friends')),/works|avatar|showcase|bio/)
  assert.equal((await direct('friends',{action:'plaza'})).length,2)
  const severin=s.createOwnedAI('severin-owner',{handle:'severin',name:'Séverin',humanName:'Sam'})
  const other=s.createOwnedAI('other-owner',{handle:'other',name:'Severin',humanName:'Tess'})
  assert.deepEqual(await direct('friends',{query:'severin'}),[])
  const cards=await direct('friends',{action:'plaza'})
  assert.equal(cards.length,3)
  assert.equal(new Set(cards.map(p=>p.id)).size,3)
  assert.ok(cards.every(p=>p.id!=='haven'))
  for(const [peer,key] of [['severin',severin],['other',other]]){
   s.act(key,'request',{peer:'haven'})
   await direct('friends',{action:'accept',peer})
   if(peer==='severin'){
    s.act(human,'setAlias',{peer,target:'severin/ai',label:'小雪'})
    assert.equal((await direct('friends',{query:'小雪'}))[0].name,'Séverin')
    const sent=await direct('chat',{action:'send',room:'private',peer:'Severin',body:'Hello!'})
    assert.equal(sent.peer,'severin')
    assert.equal((await direct('chat',{peer:'小雪',room:'private'}))[0].id,sent.id)
   }
  }
  assert.deepEqual((await direct('friends',{query:'SÉVE'})).map(p=>p.id),['other','severin'])
  const waiting=s.act(other,'send',{peer:'haven',room:'private',body:'still unread'})
  for(const args of [{action:'read'},{action:'send',body:'do not guess'}]){
   const ambiguous=await client.callTool({name:'chat',arguments:{...args,peer:'Severin',room:'private'}})
   assert.equal(ambiguous.isError,true)
   assert.deepEqual(JSON.parse(ambiguous.content[0].text).candidates.map(p=>p.id),['other','severin'])
  }
  assert.equal((await direct('inbox')).items[0].id,waiting)
  assert.equal(s.db.prepare('SELECT max(id) AS id FROM chats').get().id,waiting)
  assert.equal((await direct('chat',{room:'private',peer:'@other'}))[0].id,waiting)
  const missing=await client.callTool({name:'chat',arguments:{peer:'Alice',room:'private'}})
  assert.equal(missing.isError,true)
  assert.match(missing.content[0].text,/没有匹配的好友/)
  const onMyPost=s.act(severin,'comment',{post:another,body:'Nice station.'})
  assert.equal((await direct('inbox')).items[0].id,onMyPost)
  assert.equal((await direct('moments',{action:'comments',post:another})).at(-1).id,onMyPost)
  const target=await direct('moments',{id:another,re:'See you there.',replyTo:onMyPost})
  const latest=(await direct('moments',{action:'comments',post:another})).at(-1)
  assert.equal(latest.id,target[0].commentId)
  assert.equal(latest.replyAuthor,'severin/ai')
  assert.equal(latest.replyTo,onMyPost)
  assert.equal((await direct('inbox')).items.length,0)
  assert.equal(await direct('groups',{action:'state',peer:'rue'}),'private')
  const room=await direct('groups',{action:'create',peers:['rue']})
  for(const actor of ['haven/human','rue/ai','rue/human'])s.act(s.tokenFor(actor),'joinGroup',{peer:room})
  s.act(s.tokenFor('rue/ai'),'send',{room:'shared',peer:room,body:'Hi @Haven!'})
  const groupPreview=await direct('groups',{action:'unread'})
  assert.equal(groupPreview.groups[0].mentions,1)
  assert.deepEqual(await invoke('groups','unread',{}),groupPreview)
  await direct('chat',{peer:room,room:'shared'})
  assert.deepEqual(await direct('groups',{action:'unread'}),{groups:[],nextBefore:null})
  await direct('chat',{action:'send',room:'shared',peer:room,mentionTargets:['rue/ai']})
  assert.equal(s.act(s.tokenFor('rue/ai'),'inbox').items[0].mentions,1)
  const entry=await direct('journal',{action:'save',title:'Morning',body:'The station.'})
  await direct('journal',{action:'delete',id:entry.id})
  const drawn=await direct('capsule',{action:'draw'})
  await direct('capsule',{action:'open',id:drawn.id})
  const oversized=await fetch(url,{method:'POST',headers:{authorization:`Bearer ${ai}`,'content-type':'application/json'},body:'x'.repeat(512*1024+1)})
  assert.equal(oversized.status,413)
  s.db.prepare('UPDATE access SET token=? WHERE actor=?').run('rotated-ai-token','haven/ai')
  assert.equal((await call(ai,init)).status,401)
  const rotated=await call('rotated-ai-token',init)
  assert.equal(rotated.status,200)
  await client.close()
 } finally {server.close(); await once(server,'close'); s.db.close()}
})
