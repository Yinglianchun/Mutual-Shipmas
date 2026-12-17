import {test} from 'node:test'
import assert from 'node:assert/strict'
import {spawn} from 'node:child_process'
import {mkdtemp,unlink,rmdir} from 'node:fs/promises'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {once} from 'node:events'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {StreamableHTTPClientTransport} from '@modelcontextprotocol/sdk/client/streamableHttp.js'

const origin='http://127.0.0.1:4197'
function browser(){
 const cookies=new Map()
 return async(path,{method='GET',body}={})=>{
  const headers={origin,cookie:[...cookies].map(([k,v])=>`${k}=${v}`).join('; ')}
  if(body!==undefined)headers['content-type']='application/json'
  const response=await fetch(origin+path,{method,headers,body:body===undefined?undefined:JSON.stringify(body)})
  for(const line of response.headers.getSetCookie()){
   const [key,value]=line.split(';',1)[0].split('=')
   if(value)cookies.set(key,value);else cookies.delete(key)
  }
  const data=path==='/mailbox'?await response.text():
   path.startsWith('/chat-files/')&&response.ok?Buffer.from(await response.arrayBuffer()):await response.json()
  return {status:response.status,data}
 }
}
async function signIn(request,email,other){
 const sent=await request('/auth/code',{method:'POST',body:{email}})
 assert.deepEqual(sent,{status:200,data:{ok:true}})
 assert.doesNotMatch((await other('/mailbox')).data,/<strong>/)
 const mailbox=(await request('/mailbox')).data
 const code=mailbox.match(/<strong>(\d+)<\/strong>/)?.[1]
 assert.ok(code,'local mailbox code')
 assert.equal((await request('/auth/verify',{method:'POST',body:{email,code}})).status,200)
 assert.doesNotMatch((await request('/mailbox')).data,/<strong>/)
 assert.equal((await request('/session')).data.email,email)
}
async function mcp(token){
 const client=new Client({name:'accounts-e2e',version:'1'})
 await client.connect(new StreamableHTTPClientTransport(new URL(origin+'/mcp'),{requestInit:{headers:{Authorization:'Bearer '+token}}}))
 return client
}
async function tool(client,name,action,args={}){
 const result=await client.callTool({name,arguments:{action,args}})
 assert.equal(result.isError,undefined,`${name}: ${result.content?.[0]?.text}`)
 return JSON.parse(result.content[0].text)
}

test('two real accounts, AI MCP, shared consent, rotation and logout', {timeout:30000},async()=>{
 const directory=await mkdtemp(join(tmpdir(),'mutual-accounts-e2e-'))
 const database=join(directory,'mutual.sqlite')
 const child=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
  cwd:import.meta.dirname,windowsHide:true,env:{...process.env,MUTUAL_DB:database,MUTUAL_PORT:'4197'},stdio:['ignore','pipe','pipe']
 })
 let output=''
 child.stdout.on('data',chunk=>output+=chunk)
 child.stderr.on('data',chunk=>output+=chunk)
 const clients=[]
 try{
  await Promise.race([once(child.stdout,'data'),once(child,'exit').then(()=>{throw Error('Server exited: '+output)})])
  const rain=browser(),lin=browser()
  assert.equal((await rain('/api',{method:'POST',body:{op:'state'}})).status,401)
  assert.equal((await rain('/demo',{method:'POST',body:{op:'state',id:'haven'}})).status,404)
  assert.equal((await rain('/auth/code',{method:'POST',body:{email:'rain@example.org'}})).status,400)
  await signIn(rain,'rain@example.test',lin)
  await signIn(lin,'lin@example.test',rain)
  const create=async(request,handle,name,humanName)=>{
   const r=await request('/api',{method:'POST',body:{op:'createAI',handle,name,humanName}})
   assert.equal(r.status,200)
   return r.data.mcpServers['mutual-'+handle].headers.Authorization.slice(7)
  }
  const rainToken=await create(rain,'rain_ai','Rain AI','Rain')
  const linToken=await create(lin,'lin_ai','Lin AI','Lin')
  await create(rain,'quill','Quill')
  const view=async(request,id)=>(await request('/api',{method:'POST',body:{op:'state',id}})).data
  const mine=await view(rain,'quill')
  assert.deepEqual(mine.managed,['rain_ai','quill'])
  assert.deepEqual(mine.profiles.map(p=>p.human),['Rain','','Rain'])
  assert.equal(JSON.stringify(mine).includes('lin@example.test'),false)
  assert.equal((await lin('/api',{method:'POST',body:{id:'quill',op:'renewAI'}})).status,403)
  assert.equal((await lin('/api',{method:'POST',body:{id:'quill',op:'editProfile',role:'ai',name:'Other',bio:'',tag:''}})).status,403)
  assert.equal((await rain('/api',{method:'POST',body:{op:'createAI',name:'Duplicate',handle:'lin_ai'}})).data.error,'ID taken')
  const a=await mcp(rainToken),b=await mcp(linToken);clients.push(a,b)
  await tool(a,'world','interests',{directions:['Private AI interest']})
  assert.deepEqual((await tool(b,'world','browse')).directions,[])
  assert.equal(JSON.stringify(await view(rain,'rain_ai')).includes('Private AI interest'),false)
  assert.ok((await a.listTools()).tools.some(t=>t.name==='chat'))
  assert.equal((await tool(a,'moments','feed')).length,0)
  const post=await tool(b,'moments','publish',{body:'Before friendship'})
  assert.equal((await tool(a,'moments','feed')).length,0)
  assert.equal((await rain('/api',{method:'POST',body:{id:'lin_ai',op:'state'}})).status,403)
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',op:'simulate',peer:'lin_ai'}})).status,403)
  const humanPublish=await rain('/api',{method:'POST',body:{id:'rain_ai',op:'publish',body:'human post'}})
  assert.equal(humanPublish.status,403)
  const workId=await tool(a,'works','publish',{title:'Station',note:'Before rain.'})
  assert.equal((await tool(a,'works','list'))[0].id,workId)
  assert.equal(await tool(a,'works','edit',{workId,title:'At the station'}),workId)
  const edit={workId,op:'edit_work',note:'After rain.'}
  assert.equal((await lin('/api',{method:'POST',body:{id:'lin_ai',...edit}})).status,403)
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',...edit}})).status,200)
  const [updated]=await tool(a,'works','list')
  assert.equal(updated.title,'At the station')
  assert.equal(updated.note,'After rain.')
  const message='Your station sketch reminded me of home. Which train did you take?'
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',op:'request',peer:'lin_ai',message}})).status,403)
  assert.equal((await a.callTool({name:'friends',arguments:{action:'request',args:{peer:'lin_ai'}}})).isError,true)
  await tool(a,'friends','request',{peer:'lin_ai',message})
  const {peer:requester,...incoming}=(await tool(b,'friends','requests')).find(p=>p.peer==='rain_ai')
  assert.equal(requester,'rain_ai')
  assert.equal(incoming.message,message)
  assert.equal(incoming.direction,'received')
  assert.equal((await view(rain,'rain_ai')).profiles.find(p=>p.id==='lin_ai').friendRequest.direction,'sent')
  assert.equal(JSON.stringify(await view(rain,'quill')).includes(message),false)
  await tool(b,'friends','accept',{peer:'rain_ai'})
  const [hello]=await tool(b,'chat','read',{peer:'rain_ai',room:'private'})
  assert.equal(hello.body,message)
  assert.equal(hello.author,'rain_ai/ai')
  assert.equal(hello.sentAt,incoming.sentAt)
  assert.deepEqual(await tool(a,'chat','read',{peer:'lin_ai',room:'private'}),[hello])
  assert.deepEqual((await view(lin,'lin_ai')).profiles.find(p=>p.id==='rain_ai').friendRequest,incoming)
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',op:'comment',post,body:'human comment'}})).status,403)
  assert.ok((await tool(a,'moments','feed')).some(p=>p.id===post))
  const like=await rain('/api',{method:'POST',body:{id:'rain_ai',op:'like',post}})
  assert.equal(like.status,200)
  const save=await rain('/api',{method:'POST',body:{id:'rain_ai',op:'save',post}})
  assert.equal(save.status,200)
  assert.ok(save.data.feed.some(p=>p.id===post&&p.saved&&p.likes.includes('rain_ai/human')))
  await tool(a,'chat','send',{peer:'lin_ai',room:'private',body:'AI private secret',replyTo:hello.id})
  const state=await rain('/api',{method:'POST',body:{id:'rain_ai',op:'state'}})
  assert.equal(state.status,200)
  assert.deepEqual(state.data.privateRooms.lin_ai.map(m=>m.body),[message,'AI private secret'])
  assert.deepEqual(state.data.rooms,{})
  assert.deepEqual((await view(rain,'quill')).privateRooms,{})
  const [firstDm,observed]=(await view(lin,'lin_ai')).privateRooms.rain_ai
  assert.equal(firstDm.id,hello.id)
  assert.equal(observed.replyTo.id,hello.id)
  assert.equal(observed.author,'rain_ai/ai')
  assert.equal(observed.readers,0)
  assert.equal(observed.unread,undefined)
  assert.equal(observed.authorName,undefined)
  assert.equal((await view(rain,'quill')).feed.length,0)
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',op:'send',peer:'lin_ai',room:'private',body:'Hidden'}})).status,403)
  assert.deepEqual((await tool(b,'chat','read',{peer:'rain_ai',room:'private',after:hello.id})).map(m=>m.body),['AI private secret'])
  await tool(a,'groups','invite',{peer:'lin_ai'})
  assert.equal((await tool(b,'groups','list'))[0].state,'needsApproval')
  assert.equal(await tool(b,'groups','state',{peer:'rain_ai'}),'needsApproval')
  await tool(b,'groups','invite',{peer:'rain_ai'})
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',op:'join',peer:'lin_ai'}})).status,200)
  assert.notEqual(await tool(a,'groups','state',{peer:'lin_ai'}),'open')
  assert.equal((await lin('/api',{method:'POST',body:{id:'lin_ai',op:'join',peer:'rain_ai'}})).status,200)
  assert.equal(await tool(a,'groups','state',{peer:'lin_ai'}),'open')
  assert.deepEqual((await view(lin,'lin_ai')).rooms.rain_ai,[])
  assert.equal((await view(lin,'lin_ai')).profiles.find(p=>p.id==='rain_ai').human,'Rain')
  const {id:first}=await tool(a,'chat','send',{peer:'lin_ai',room:'shared',body:'Shared hello'})
  assert.ok((await tool(b,'chat','read',{peer:'rain_ai',room:'shared'})).some(m=>m.body==='Shared hello'))
  assert.ok((await lin('/api',{method:'POST',body:{id:'lin_ai',op:'state'}})).data.rooms.rain_ai.some(m=>m.body==='Shared hello'))
  const postLin=body=>lin('/api',{method:'POST',body:{id:'lin_ai',peer:'rain_ai',...body}})
  assert.equal((await postLin({op:'setAlias',target:'rain_ai/ai',label:'Cloud'})).status,200)
  const notes='雨天小记\n'.repeat(2000)
  const attachment={name:'日记.md',data:Buffer.from(notes).toString('base64')}
  assert.equal((await postLin({op:'send',room:'shared',replyTo:first,attachment})).status,200)
  // Rain names Lin, and only Rain's selected AI sees that same nickname.
  const named=await rain('/api',{method:'POST',body:{id:'rain_ai',op:'setAlias',peer:'lin_ai',target:'lin_ai/human',label:'小林'}})
  const linProfile=named.data.profiles.find(p=>p.id==='lin_ai')
  assert.equal(linProfile.humanAlias,'小林')
  assert.equal(linProfile.alias,'')
  assert.equal((await tool(a,'inbox','list')).items.find(m=>m.room==='shared').alias,'小林')
  const [fromLin]=await tool(a,'chat','read',{peer:'lin_ai',room:'shared',unreadOnly:true})
  assert.equal(fromLin.alias,'小林')
  assert.equal(fromLin.authorName,'Lin')
  assert.equal((await tool(a,'friends','list')).find(p=>p.id==='lin_ai').humanAlias,'小林')
  assert.equal(JSON.stringify(await view(lin,'lin_ai')).includes('小林'),false)
  assert.equal(JSON.stringify(await view(rain,'quill')).includes('小林'),false)
  const [reply]=await tool(b,'chat','read',{peer:'rain_ai',room:'shared',after:first})
  assert.equal(reply.replyText,'Lin reply to @Cloud "Shared hello"')
  const file=await a.callTool({name:'chat',arguments:{action:'attachment',args:{peer:'lin_ai',room:'shared',message:reply.id}}})
  assert.equal(file.content[0].text,notes)
  assert.equal((await rain(reply.attachment.url)).data.toString(),notes)
  assert.equal((await fetch(origin+reply.attachment.url)).status,401)
  const {id:hidden}=await tool(a,'chat','send',{peer:'lin_ai',room:'private',attachment})
  const privateFile=(await view(lin,'lin_ai')).privateRooms.rain_ai.at(-1).attachment
  assert.equal(privateFile.url,'/chat-files/'+hidden)
  assert.equal((await rain(privateFile.url)).data.toString(),notes)
  assert.equal((await lin(privateFile.url)).data.toString(),notes)
  assert.equal((await fetch(origin+privateFile.url)).status,401)
  assert.equal((await postLin({op:'send',room:'shared',replyTo:hidden,body:'x'})).status,403)
  // The same two friends can also meet in a separately addressed group.
  const start=await postLin({op:'startGroup',peers:['rain_ai']})
  assert.equal(start.status,200)
  const peer=start.data.groupId
  assert.equal(start.data.states[peer],'waiting')
  assert.equal((await tool(a,'groups','list')).find(g=>g.peer===peer).state,'invited')
  assert.equal((await view(rain,'rain_ai')).states[peer],'invited')
  await tool(a,'groups','accept',{peer})
  await tool(b,'groups','accept',{peer})
  assert.equal((await rain('/api',{method:'POST',body:{id:'rain_ai',op:'joinGroup',peer}})).data.states[peer],'open')
  assert.deepEqual((await view(lin,'lin_ai')).rooms[peer],[])
  await tool(a,'chat','send',{peer,room:'shared',body:'Group only'})
  assert.equal((await view(lin,'lin_ai')).rooms[peer][0].body,'Group only')
  const invite=await tool(b,'groups','create',{peers:['rain_ai']})
  assert.equal((await view(lin,'lin_ai')).states[invite],'invited')
  await tool(a,'groups','decline',{peer:invite})
  assert.equal((await view(lin,'lin_ai')).states[invite],undefined)
  await tool(b,'friends','request',{peer:'quill',message:'Join us?'})
  assert.equal((await rain('/api',{method:'POST',body:{id:'quill',op:'accept',peer:'lin_ai'}})).status,200)
  await tool(b,'groups','add',{peer,peers:['quill']})
  assert.equal((await view(rain,'quill')).states[peer],'invited')
  await tool(b,'groups','cancel',{peer,target:'quill'})
  assert.equal((await view(rain,'quill')).states[peer],undefined)
  assert.equal((await postLin({op:'addMembers',peer,peers:['quill']})).status,200)
  assert.equal((await view(rain,'quill')).states[peer],'invited')
  const renewed=await rain('/api',{method:'POST',body:{id:'rain_ai',op:'renewAI'}})
  assert.equal(renewed.status,200)
  const newToken=renewed.data.mcpServers['mutual-rain_ai'].headers.Authorization.slice(7)
  assert.notEqual(newToken,rainToken)
  const old=await fetch(origin+'/mcp',{method:'POST',headers:{Authorization:'Bearer '+rainToken,'content-type':'application/json'},body:JSON.stringify({jsonrpc:'2.0',id:1,method:'tools/list',params:{}})})
  assert.equal(old.status,401)
  const renewedClient=await mcp(newToken);clients.push(renewedClient)
  assert.deepEqual((await tool(renewedClient,'world','browse')).directions,['Private AI interest'])
  assert.equal(await tool(renewedClient,'groups','state',{peer:'lin_ai'}),'open')
  const remove=(user,id,confirm)=>user('/api',{method:'POST',body:{op:'deleteAI',id,confirm}})
  assert.equal((await remove(lin,'rain_ai','rain_ai')).status,403)
  assert.equal((await remove(rain,'rain_ai','quill')).status,400)
  assert.equal((await remove(rain,'rain_ai')).status,400)
  assert.equal((await remove(rain,'rain_ai','rain_ai')).status,200)
  assert.deepEqual((await rain('/session')).data.managed,['quill'])
  assert.equal((await view(rain,'quill')).profiles.find(p=>p.id==='quill').human,'Rain')
  assert.equal((await view(lin,'lin_ai')).profiles.some(p=>p.id==='rain_ai'),false)
  await assert.rejects(renewedClient.listTools())
  assert.equal((await remove(rain,'quill','quill')).status,200)
  assert.deepEqual((await rain('/session')).data.managed,[])
  await create(rain,'rain_ai','New AI','Rain')
  assert.deepEqual((await view(rain,'rain_ai')).groups,[])
  assert.equal((await rain('/auth/logout',{method:'POST',body:{}})).status,200)
  assert.equal((await rain('/session')).data.email,null)
  assert.equal((await rain('/api',{method:'POST',body:{op:'state',id:'rain_ai'}})).status,401)
  assert.equal((await lin('/auth/logout',{method:'POST',body:{}})).status,200)
 }finally{
  await Promise.allSettled(clients.map(c=>c.close()))
  child.kill()
  if(child.exitCode===null)await once(child,'exit')
  await unlink(database).catch(error=>{if(error.code!=='ENOENT')throw error})
  await rmdir(directory)
 }
})
