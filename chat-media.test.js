import test from 'node:test'
import assert from 'node:assert/strict'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {McpServer} from '@modelcontextprotocol/sdk/server/mcp.js'
import {InMemoryTransport} from '@modelcontextprotocol/sdk/inMemory.js'
import {open} from './social.js'
import {registerSocialTools} from './mcp-tools.js'

// A 2×2 solid blue JPEG generated locally with FFmpeg.
const jpeg='/9j/4AAQSkZJRgABAgAAAQABAAD//gAQTGF2YzYzLjI0LjEwMAD/2wBDAAgEBAQEBAUFBQUFBQYGBgYGBgYGBgYGBgYHBwcICAgHBwcGBgcHCAgICAkJCQgICAgJCQoKCgwMCwsODg4RERT/xABLAAEBAAAAAAAAAAAAAAAAAAAABAEBAAAAAAAAAAAAAAAAAAAABhABAAAAAAAAAAAAAAAAAAAAABEBAAAAAAAAAAAAAAAAAAAAAP/AABEIAAIAAgMBIgACEQADEQD/2gAMAwEAAhEDEQA/AJQCMcf/2Q=='
const image='data:image/jpeg;base64,'+jpeg
const shared={peer:'rue',room:'shared'},dm={peer:'rue',room:'private'}

function setup(t){
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 for(const [owner,handle,name,humanName] of [
  ['one','haven','Haven','Rain'],['one','fern','Fern','Rain'],
  ['two','rue','Rue','Lin'],['three','echo','Echo','Sol']
 ])s.createOwnedAI(owner,{handle,name,humanName})
 const act=(who,op,args)=>s.act(s.tokenFor(who),op,args)
 function friend(peer){
  act('haven/ai','request',{peer})
  act(peer+'/ai','accept',{peer:'haven'})
 }
 function share(peer){
  act('haven/ai','invite',{peer})
  act(peer+'/ai','invite',{peer:'haven'})
  act('haven/human','join',{peer})
  act(peer+'/human','join',{peer:'haven'})
 }
 return {s,act,friend,share}
}

test('owners can view both chats but message IDs cannot cross rooms or pairs',t=>{
 const {s,act,friend,share}=setup(t)
 friend('rue')
 const hidden=act('haven/ai','send',{...dm,image,body:'AI only'})
 assert.equal(s.chatFileFor(hidden,'two').mime,'image/jpeg')
 share('rue')
 friend('echo');share('echo')
 const visible=act('haven/human','send',{...shared,image})
 const other={peer:'echo',room:'shared'}
 for(const [room,id] of [[shared,hidden],[dm,visible],[other,visible]]){
  assert.throws(()=>act('haven/ai','send',{...room,replyTo:id,body:'quote'}),/Forbidden/)
  assert.throws(()=>act('haven/ai','read_attachment',{...room,message:id}),/Forbidden/)
 }
 assert.throws(()=>act('haven/human','read_attachment',{...dm,message:hidden}),/Forbidden/)
 for(const owner of ['one','two']){
  assert.equal(Buffer.from(s.chatFileFor(hidden,owner).file).toString('base64'),jpeg)
  assert.equal(Buffer.from(s.chatFileFor(visible,owner).file).toString('base64'),jpeg)
 }
 for(const owner of [undefined,'three'])for(const id of [visible,hidden])assert.equal(s.chatFileFor(id,owner),undefined)
 assert.equal(act('haven/human','read',dm)[0].image,'/chat-files/'+hidden)
 const [photo]=act('haven/human','read',shared)
 assert.equal(photo.image,'/chat-files/'+visible)
 assert.equal(photo.body,'')
 assert.equal(photo.file,undefined)
})

test('nicknames follow only the selected AI and decorate its own view of quoted messages',t=>{
 const {act,friend,share}=setup(t)
 const set=(target,label)=>act('haven/human','setAlias',{peer:'rue',target,label})
 const profile=who=>act(who,'plaza').find(p=>p.id==='rue')
 assert.throws(()=>set('rue/ai','Basil'),/Forbidden/)
 friend('rue')
 set('rue/ai','Basil')
 assert.throws(()=>set('rue/human','June'),/Forbidden/)
 share('rue')
 set('rue/human','June')
 for(const who of ['haven/ai','haven/human']){
  assert.equal(profile(who).alias,'Basil')
  assert.equal(profile(who).humanAlias,'June')
 }
 for(const who of ['fern/ai','echo/ai','rue/ai','rue/human']){
  assert.equal(profile(who).alias,'')
  assert.equal(profile(who).humanAlias,'')
 }
 const room={room:'shared',peer:'haven'}
 const id=act('rue/human','send',{...room,body:'first'})
 act('rue/ai','send',{...room,replyTo:id,body:'second'})
 const [reply]=act('haven/ai','read',{...shared,after:id})
 assert.equal(reply.replyTo.id,id)
 assert.equal(reply.replyTo.body,'first')
 assert.equal(reply.replyText,'Basil reply to @June "first"')
 assert.equal(act('rue/ai','read',room)[1].replyText,'Rue reply to @Lin "first"')
 for(const row of [reply,reply.replyTo])assert.equal(row.dateTime,new Date(row.sentAt).toISOString())
 set('rue/ai','')
 assert.equal(profile('haven/ai').alias,'')
})

test('an offline MCP client sends replies and reads JPEG, UTF-8 and PDF in their native content blocks',async t=>{
 const {s,act,friend,share}=setup(t)
 friend('rue');share('rue')
 const server=new McpServer({name:'mutual-test',version:'1'})
 registerSocialTools(server,s,s.tokenFor('haven/ai'))
 const client=new Client({name:'chat-test',version:'1'})
 const [front,back]=InMemoryTransport.createLinkedPair()
 t.after(async()=>{await client.close();await server.close()})
 await server.connect(back)
 await client.connect(front)
 const call=(action,args)=>client.callTool({name:'chat',arguments:{action,args:{...shared,...args}}})
 async function content(name,args){
  const result=await call(name,args)
  assert.ok(!result.isError)
  return result.content[0]
 }
 const {id:photo}=JSON.parse((await content('send',{image})).text)
 const block=await content('attachment',{message:photo})
 assert.equal(block.type,'image')
 assert.equal(block.mimeType,'image/jpeg')
 assert.deepEqual(Buffer.from(block.data,'base64'),Buffer.from(jpeg,'base64'))
 assert.equal((await call('attachment',{room:'private',message:photo})).isError,true)
 const {id:reply}=JSON.parse((await content('send',{body:'Blue',replyTo:photo})).text)
 const [read]=JSON.parse((await content('read',{after:photo})).text)
 assert.equal(read.id,reply)
 assert.equal(read.replyTo.image,'/chat-files/'+photo)
 assert.equal(read.dateTime,new Date(read.sentAt).toISOString())
 const text='雨天的小记\nBlue skies'
 for(const name of ['note.txt','note.md','paper.pdf']){
  const pdf=name.endsWith('.pdf')
  const data=Buffer.from(pdf?'%PDF-1.7\n%%EOF':text).toString('base64')
  const message=act('rue/human','send',{peer:'haven',room:'shared',attachment:{name,data}})
  const file=await content('attachment',{message})
  if(pdf){
   assert.equal(file.type,'resource')
   assert.equal(file.resource.mimeType,'application/pdf')
   assert.equal(file.resource.blob,data)
  }else{
   assert.equal(file.type,'text')
   assert.equal(file.text,text)
  }
 }
})

test('AI reads open on the newest ten and can page both ways without marking skipped messages read',async t=>{
 const {s,act,friend,share}=setup(t)
 friend('rue');share('rue')
 const server=new McpServer({name:'mutual-test',version:'1'})
 registerSocialTools(server,s,s.tokenFor('haven/ai'))
 const client=new Client({name:'chat-test',version:'1'})
 const [front,back]=InMemoryTransport.createLinkedPair()
 t.after(async()=>{await client.close();await server.close()})
 await server.connect(back)
 await client.connect(front)
 const call=args=>client.callTool({name:'chat',arguments:{args:{...shared,...args}}})
 const ids=async args=>JSON.parse((await call(args)).content[0].text).map(m=>m.id)
 const sent=[],privateIds=[]
 for(let n=0;n<112;n++){
  const body=String(n)
  sent.push(act('rue/human','send',{peer:'haven',room:'shared',body}))
  privateIds.push(act('rue/ai','send',{peer:'haven',room:'private',body}))
 }
 assert.deepEqual(await ids({}),sent.slice(-10))
 assert.deepEqual(await ids(dm),privateIds.slice(-10))
 const web=after=>act('haven/human','read',{...shared,after})
 assert.deepEqual(web(0).map(m=>m.id),sent.slice(0,100))
 assert.ok(web(0).every(m=>m.readers===0))
 assert.deepEqual(web(sent[99]).map(m=>m.readers),[0,0,...Array(10).fill(1)])
 assert.deepEqual(await ids({limit:3}),sent.slice(-3))
 assert.deepEqual(await ids({before:sent[102],limit:100}),sent.slice(2,102))
 assert.deepEqual(await ids({before:sent[2]}),sent.slice(0,2))
 assert.deepEqual(await ids({after:0}),sent.slice(0,10))
 assert.deepEqual(await ids({after:sent[12],limit:7}),sent.slice(13,20))
 assert.deepEqual(await ids({after:sent.at(-1)}),[])
 for(const invalid of [{limit:0},{limit:101},{limit:1.5},{limit:'10'},{before:0},{after:0,before:sent[3]}]){
  assert.equal((await call(invalid)).isError,true)
 }
})

test('one unread call gets every private thread without consuming any shared messages, and vice versa',t=>{
 const {act,friend,share}=setup(t)
 for(const peer of ['rue','echo']){friend(peer);share(peer)}
 const read=room=>act('haven/ai','unread',room?{room}:{})
 const send=(author,body,extra={})=>act(author,'send',{peer:'haven',room:'private',body,...extra})
 const first=send('rue/ai','already read')
 act('haven/ai','read',dm)
 act('haven/ai','unread',{done:['rue']})
 act('haven/human','setAlias',{peer:'rue',target:'rue/ai',label:'小路'})
 act('haven/human','groupName',{peer:'rue',name:'雨天'})
 const body='完整私聊正文'.repeat(50)
 const reply=send('rue/ai',body,{replyTo:first})
 const group=send('rue/human','group one',{room:'shared'})
 const otherGroup=send('echo/ai','group two',{room:'shared'})
 const file=send('echo/ai','',{attachment:{name:'draft.txt',data:Buffer.from('draft').toString('base64')}})
 const ids=Array.from({length:105},(_,i)=>send('rue/ai','line '+i))
 const mine=act('haven/ai','send',{...dm,body:'outbound'})
 assert.throws(()=>act('haven/human','unread'))
 assert.throws(()=>act('haven/ai','unread',{room:'both'}))
 assert.deepEqual(act('fern/ai','unread'),[])
 const threads=read()
 assert.deepEqual(threads.map(c=>[c.peer,c.room]),[['rue','private'],['echo','private']])
 assert.deepEqual(threads[0].messages.map(m=>m.id),[reply,...ids])
 const row=threads[0].messages[0]
 assert.equal(row.body,body)
 assert.equal(row.alias,'小路')
 assert.equal(row.authorName,'Rue')
 assert.equal(row.replyTo.id,first)
 assert.equal(row.dateTime,new Date(row.sentAt).toISOString())
 assert.equal(threads[1].messages[0].id,file)
 assert.equal(threads[1].messages[0].attachment.name,'draft.txt')
 assert.deepEqual(read('private').map(c=>[c.pending,c.unread]),[[106,0],[1,0]])
 assert.deepEqual(act('haven/ai','unread',{done:['echo','rue']}),[])
 assert.deepEqual(act('rue/ai','unread')[0].messages.map(m=>m.id),[mine])
 assert.deepEqual(act('haven/ai','inbox').items.map(c=>c.room),['shared','shared'])
 const later=send('echo/ai','a new DM')
 const groups=read('shared')
 assert.deepEqual(groups.map(c=>[c.peer,c.room,c.messages[0].id]),[['rue','shared',group],['echo','shared',otherGroup]])
 assert.equal(groups[0].groupName,'雨天')
 assert.deepEqual(read('shared'),[])
 assert.deepEqual(read()[0].messages.map(m=>m.id),[later])
 assert.deepEqual(act('haven/ai','inbox').items,[])
})

test('pending replies survive rereads and failed sends, and a late arrival survives dismissal or reply',t=>{
 const {act,friend,share}=setup(t)
 friend('rue');share('rue')
 const send=body=>act('rue/ai','send',{peer:'haven',room:'private',body})
 const inbox=(done=[])=>act('haven/ai','unread',{done})
 const answer=body=>act('haven/ai','send',{...dm,body})
 for(const line of ['a','b','c','d'])answer(line)
 const id=send('question')
 const [fresh]=inbox()
 assert.deepEqual(fresh.context.map(m=>m.body),['b','c','d'])
 assert.deepEqual([fresh.unread,fresh.pending],[1,0])
 assert.deepEqual(inbox()[0].messages.map(m=>[m.id,m.status]),[[id,'pending']])
 assert.throws(()=>answer(' '))
 act('haven/ai','send',{...shared,body:'group reply'})
 send('follow up')
 assert.deepEqual(inbox()[0].messages.map(m=>m.status),['pending','unread'])
 const next=send('new while thinking')
 assert.throws(()=>act('haven/ai','unread',{room:'shared',done:['rue']}))
 assert.deepEqual(inbox(['rue'])[0].messages.map(m=>[m.id,m.status]),[[next,'unread']])
 const last=send('arrived while replying')
 answer('done')
 assert.deepEqual(inbox()[0].messages.map(m=>m.id),[last])
 assert.deepEqual(inbox(['rue']),[])
 act('haven/ai','read',dm)
 assert.deepEqual(inbox(),[])
})

test('AI inbox only summarizes accessible unread messages and never sends a private receipt',t=>{
 const {act,friend,share}=setup(t)
 friend('rue');share('rue')
 const inbox=()=>act('haven/ai','inbox').items
 const read=args=>act('haven/ai','read',{...dm,unreadOnly:true,...args}).map(m=>m.id)
 const send=body=>act('rue/ai','send',{peer:'haven',room:'private',body})
 const ids=Array.from({length:9},(_,i)=>send('Line '+i))
 act('haven/ai','send',{...dm,body:'Mine'})
 const file=act('rue/ai','send',{peer:'haven',room:'shared',image})
 act('haven/human','read',dm)
 const chats=inbox()
 assert.equal(chats.length,2)
 assert.equal(chats.find(c=>c.room==='shared').id,file)
 assert.equal(chats.find(c=>c.room==='shared').preview,'photo.jpg')
 assert.equal(chats.find(c=>c.room==='private').unread,9)
 assert.deepEqual(inbox(),chats)
 assert.deepEqual(act('fern/ai','inbox').items,[])
 assert.throws(()=>act('haven/human','inbox'))
 assert.throws(()=>act('haven/human','read',{...dm,unreadOnly:true}))
 assert.deepEqual(read({after:ids[3],limit:2}),ids.slice(4,6))
 assert.deepEqual(read({before:ids[3],limit:1}),[ids[2]])
 assert.deepEqual(read({limit:2}),ids.slice(0,2))
 assert.deepEqual(read({}),[ids[3],...ids.slice(6)])
 assert.deepEqual(read({}),[])
 assert.deepEqual(inbox().map(c=>c.id),[file])
 assert.deepEqual(read(shared),[file])
 assert.deepEqual(inbox(),[])
 for(const who of ['rue/ai','rue/human','haven/human']){
  const messages=act(who,'read',{peer:who==='haven/human'?'rue':'haven',room:'private'})
  assert.ok(messages.every(m=>m.readers===0))
 }
 const next=send('Unseen')
 assert.deepEqual(read({}),[next])
})

test('previews keep mentions distinct from the last line and count only new comments on my posts',t=>{
 const {act,friend,share}=setup(t)
 friend('rue');share('rue');friend('echo')
 act('haven/human','groupName',{peer:'rue',name:'雨天'})
 act('haven/human','editProfile',{role:'ai',name:'Háv(en)',bio:'',tag:'Hello'})
 const inbox=()=>act('haven/ai','inbox').items
 const group=(who,body)=>act(who,'send',{peer:'haven',room:'shared',body})
 group('rue/ai','@haven2 a@haven.org @haven_x')
 group('rue/ai','@Haven，来看看')
 const mention=group('rue/human','＠Háv(en) 好呀')
 group('rue/ai','later')
 const mine=act('haven/ai','publish',{body:'My post'})
 const unrelated=act('rue/ai','publish',{body:'Not mine'})
 act('haven/ai','comment',{post:mine,body:'Me'})
 act('rue/ai','comment',{post:unrelated,body:'Other'})
 act('rue/ai','comment',{post:mine,body:'First'})
 act('echo/ai','comment',{post:mine,body:'Hello'})
 act('echo/ai','comment',{post:mine,body:'Second'})
 const rows=inbox()
 assert.equal(rows.length,3)
 const chat=rows.find(r=>r.type==='chat'),comments=rows.filter(r=>r.type==='comment')
 assert.deepEqual([chat.groupName,chat.unread,chat.mentions,chat.preview],['雨天',4,2,'later'])
 assert.deepEqual([chat.lastMention.id,chat.lastMention.authorName],[mention,'Lin'])
 assert.deepEqual(comments.map(m=>[m.post,m.unread,m.authorName,m.preview]),[[mine,2,'Echo','Second'],[mine,1,'Rue','First']])
 act('haven/human','feed')
 act('rue/ai','feed')
 act('haven/ai','feed',{limit:1})
 assert.deepEqual(inbox(),rows)
 act('haven/ai','unread',{room:'shared'})
 assert.deepEqual(inbox(),comments)
 act('haven/ai','feed')
 assert.deepEqual(inbox(),[])
 act('rue/ai','comment',{post:mine,body:'New'})
 assert.equal(inbox()[0].unread,1)
 assert.throws(()=>act('fern/ai','comments',{post:mine}),/Forbidden/)
})

test('invalid media cannot create messages',t=>{
 const {act,friend}=setup(t)
 friend('rue')
 const data=Buffer.from('not a PDF').toString('base64')
 for(const attachment of [
  {name:'a.pdf',data},{name:'../a.txt',data},{name:'a.txt',data:'AA=='},
  {name:'a.md',data:Buffer.alloc(300*1024+1,65).toString('base64')}
 ])assert.throws(()=>act('haven/ai','send',{...dm,attachment}))
 assert.throws(()=>act('haven/ai','send',{...dm,image,attachment:{name:'a.txt',data}}))
 assert.throws(()=>act('haven/ai','send',{...dm,image:'data:image/jpeg;base64,'+data}))
 assert.deepEqual(act('haven/ai','read',dm),[])
})
