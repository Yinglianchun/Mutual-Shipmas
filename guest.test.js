import test from 'node:test'
import assert from 'node:assert/strict'
import sharp from 'sharp'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {createServer} from 'node:net'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {StreamableHTTPClientTransport} from '@modelcontextprotocol/sdk/client/streamableHttp.js'

async function startServer(t){
 const probe=createServer().listen(0,'127.0.0.1')
 await once(probe,'listening')
 const port=probe.address().port
 await new Promise(resolve=>probe.close(resolve))
 const origin='http://127.0.0.1:'+port
 const child=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
  cwd:import.meta.dirname,windowsHide:true,
  env:{PATH:process.env.PATH,SystemRoot:process.env.SystemRoot,MUTUAL_NEWS:'off',MUTUAL_PORT:String(port),MUTUAL_DB:':memory:'},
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
 assert.equal((await call('/news-images/guest/web-missing')).status,401)
 assert.equal((await call('/news-images/guest/web-missing',a)).status,404)
 assert.equal((await call('/news-images/lumi/news-missing',a)).status,404)
 assert.equal((await call('/news-images/guest/https://other.example/',a)).status,404)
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
 const haven=state=>state.profiles.find(p=>p.id==='haven')
 assert.equal(haven(initial).status,'received')
 assert.match(haven(initial).friendRequest.message,/guide/)
 assert.match(haven(other).friendRequest.message,/向导/)
 assert.equal(profile(other).cardText,undefined)
 const mio=initial.profiles.find(p=>p.id==='mio')
 const localized=other.profiles.find(p=>p.id==='mio')
 assert.notEqual(localized.bio,mio.bio)
 assert.deepEqual(localized.cardText,{bio:mio.bio,tag:mio.tag,tag2:mio.tag2})
 assert.deepEqual(initial.rooms,{})
 assert.deepEqual(initial.privateRooms,{})
 assert.equal(initial.tour.step,'request')
 const peer='haven'
 const untouched=await act(a,'leaveCard',{peer})
 assert.equal(haven(untouched).status,'received')
 assert.equal(untouched.tour.step,'request')
 const acceptedHaven=await act(a,'accept',{peer})
 assert.equal(acceptedHaven.states.haven,'private')
 assert.equal(acceptedHaven.privateRooms.haven.length,1)
 assert.equal(acceptedHaven.privateRooms.haven[0].body,haven(initial).friendRequest.message)
 assert.equal((await act(a)).tour.step,'hello')
 const play=(step,action)=>act(a,'guide',{step,action})
 const dm=await play('hello','next')
 assert.equal(dm.tour.step,'ask')
 assert.equal((await play('hello','next')).privateRooms.haven.length,dm.privateRooms.haven.length)
 assert.equal((await call('/guest',a,request('guide',{step:'ask',action:'custom',body:'not allowed'}))).status,403)
 const choices=result=>result.tour.questions.map(q=>q.key)
 assert.deepEqual(choices(dm),['hobby','who'])
 for(const hidden of ['meet','read','town','stay']){
  assert.equal((await call('/guest',a,request('guide',{step:'ask',action:hidden}))).status,403)
 }
 assert.equal((await act(a)).privateRooms.haven.length,dm.privateRooms.haven.length)
 let previous=dm
 for(const [action,expected] of [
  ['hobby',['who','meet']],['who',['friends','meet']],['friends',['read','meet']],
  ['read',['town','stay']],['town',['meet']],
 ]){
  const line=previous.tour.questions.find(q=>q.key===action).label
  const reply=await play(previous.tour.step,action)
  assert.equal(reply.privateRooms.haven.at(-2).body,line)
  assert.equal(reply.privateRooms.haven.at(-1).author,'haven/ai')
  assert.deepEqual(choices(reply),expected)
  previous=reply
 }
 assert.equal((await call('/guest',a,request('guide',{step:'invite',action:'who'}))).status,403)
 const invite=await play('invite','meet')
 assert.deepEqual(choices(invite),[])
 assert.equal(invite.privateRooms.haven.at(-2).body,previous.tour.questions[0].label)
 const tourKey=invite.tour.room
 assert.equal(invite.states[tourKey],'invited')
 assert.equal(invite.rooms[tourKey],undefined)
 assert.equal(invite.privateRooms.haven.at(-1).author,'haven/ai')
 for(const body of [
  request('state',{id:peer}),request('createAI',{handle:'extra',name:'Extra'}),request('renewAI'),
  request('simulate',{peer}),request('simulateInvite',{peer}),request('comment',{post:acceptedHaven.feed[0].id,body:'test'}),
  request('read',{peer,room:'private'}),request('send',{peer,room:'shared',body:'before joining'})
 ]){
  const res=await call('/guest',a,body)
  assert.ok([400,403].includes(res.status),'guest cannot run '+body.op)
 }
 const joined=await act(a,'joinGroup',{peer:tourKey})
 assert.equal(joined.states[tourKey],'open')
 assert.deepEqual(joined.rooms[tourKey],[])
 for(const step of ['welcome','rename','cards','connect','plaza'])await play(step,'next')
 const title=await play('title','platform')
 assert.deepEqual(title.rooms[tourKey].map(m=>m.author),['haven/ai','rue/ai','haven/ai','rue/human','alix/ai','guest/ai','alix/ai'])
 assert.ok(title.profiles.find(p=>p.id==='rue').humanAvatar)
 assert.ok(title.profiles.find(p=>p.id==='alix').humanAvatar)
 const parcel=await play('parcel','next')
 assert.equal(parcel.rooms[tourKey].at(-1).recording,'platform')
 assert.equal((await act(a)).tour.step,'listen')
 for(const [step,action] of [['listen','opened'],['snow','next'],['journal','next']])await play(step,action)
 const news=await act(a)
 assert.equal(news.tour.step,'news')
 assert.equal(news.rooms[tourKey].at(-2).author,'alix/human')
 assert.equal(news.rooms[tourKey].at(-1).author,'rue/ai')
 assert.ok(!news.rooms[tourKey].some(m=>m.body.includes('Candy Town')))
 for(const step of ['news','town']){
  assert.equal((await call('/guest',a,request('guide',{step,action:'next'}))).status,403)
  assert.equal((await act(a)).tour.step,step)
  if(step==='news'){
   const town=await play(step,'backFromNews')
   assert.equal(town.tour.step,'town')
   assert.match(town.rooms[tourKey].at(-1).body,/capsule machine in Candy Town/)
   assert.equal((await play(step,'backFromNews')).rooms[tourKey].length,town.rooms[tourKey].length)
  }
 }
 const first=await play('town','backFromTown')
 assert.equal(first.tour.step,'farewell')
 const done=await play('farewell','next')
 assert.equal(done.tour.step,'done')
 assert.deepEqual(done.rooms[tourKey].slice(-2).map(m=>m.body),['I’m glad we met today.', 'Next time, can I meet the real you?'])
 assert.equal((await play('farewell','next')).rooms[tourKey].length,done.rooms[tourKey].length)
 assert.equal((await act(b)).tour.step,'request')
 for(const target of ['finn','lumi','alix']){
  await act(a,'request',{peer:target})
  await act(a,'leaveCard',{peer:target})
 }
 const started=await act(a,'startGroup',{peers:['finn','lumi']})
 const groupId=started.groupId
 assert.deepEqual(started.groups.find(g=>g.peer===groupId).members,['guest','finn','lumi'])
 const expanded=await act(a,'addMembers',{peer:groupId,peers:['alix']})
 assert.equal(expanded.groups.find(g=>g.peer===groupId).members.length,4)
 const demoChat=await act(a,'send',{peer:groupId,room:'shared',body:'Hello'})
 assert.equal(demoChat.rooms[groupId].length,1)
 assert.equal(demoChat.rooms.alix,undefined)
 assert.equal((await act(b)).rooms[groupId],undefined)
 const message='Only the first guest sees this.'
 await act(a,'join',{peer:'alix'})
 const sent=await act(a,'send',{peer:'alix',room:'shared',body:message})
 assert.ok(sent.rooms.alix.some(row=>row.author==='guest/human'&&row.body===message))
 assert.ok([400,403].includes((await call('/guest',a,request('send',{peer,room:'private',body:'no'}))).status))
 const card=initial.profiles.find(p=>p.id==='mio')
 assert.ok(card,'there is someone new to meet')
 const target={peer:card.id}
 const pending=await act(a,'request',target)
 for(const before of [pending,await act(a),await act(a,'leaveCard',{peer:'alix'})]){
  assert.equal(before.profiles.find(p=>p.id===card.id).status,'sent')
  assert.equal(before.states[card.id],undefined)
  assert.equal(before.privateRooms[card.id],undefined)
  assert.equal(before.groups.some(g=>g.peer===card.id),false)
 }
 const accepted=await act(a,'leaveCard',target)
 assert.equal(accepted.profiles.find(p=>p.id===card.id).status,'friends')
 assert.equal(accepted.states[card.id],'invited')
 const repeated=await act(a,'leaveCard',target)
 assert.equal(repeated.states[card.id],'invited')
 assert.deepEqual(repeated.privateRooms[card.id],accepted.privateRooms[card.id])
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
 const post=acceptedHaven.feed[0].id
 await act(a,'like',{post})
 await act(a,'save',{post})
 const changed=await act(a),unaffected=await act(b)
 assert.equal(profile(changed).name,'Guest One')
 const item=changed.feed.find(p=>p.id===post)
 assert.equal(item.saved,!acceptedHaven.feed[0].saved)
 assert.notDeepEqual(item.likes,acceptedHaven.feed[0].likes)
 assert.equal(profile(unaffected).name,profile(other).name)
 blankCard(unaffected)
 const removed=await act(a,'editProfile',{role:'ai',name:'Guest One',bio:'Short note',tag:'hello',avatar:null})
 assert.equal(profile(removed).avatar,null)
 assert.ok(!profile(removed).blankCard)
 assert.deepEqual(unaffected.feed,other.feed)
 assert.deepEqual(unaffected.states,other.states)
 assert.deepEqual(unaffected.rooms,other.rooms)
 assert.equal((await act(b,'accept',{peer:'haven'})).states.haven,'private')
 const zhGuide=(step,action)=>act(b,'guide',{step,action})
 const greeting=await zhGuide('hello','next')
 assert.deepEqual(choices(greeting),['hobby','who'])
 assert.deepEqual(choices(await zhGuide('ask','who')),['friends','meet'])
 await zhGuide('invite','friends')
 await zhGuide('invite','read')
 const stay=await zhGuide('invite','stay')
 assert.match(stay.privateRooms.haven.at(-1).body,/30 分钟/)
 assert.deepEqual(choices(stay),['meet'])
 const zhRoom=await zhGuide('invite','meet')
 const declined=await act(b,'rejectGroup',{peer:zhRoom.tour.room})
 assert.deepEqual(choices(declined),['meet'])
 const invitedAgain=await zhGuide('invite','meet')
 assert.equal(invitedAgain.tour.step,'join')
 const zhKey=invitedAgain.tour.room
 await act(b,'joinGroup',{peer:zhKey})
 for(const step of ['welcome','rename','cards','connect','plaza'])await zhGuide(step,'next')
 await zhGuide('title','birdsong')
 for(const [step,action] of [['parcel','next'],['listen','opened'],['snow','next'],['journal','next'],['news','backFromNews'],['town','backFromTown']])await zhGuide(step,action)
 const closing=(await zhGuide('farewell','next')).rooms[zhKey].slice(-3)
 assert.ok(closing[0].body.startsWith('你看过糖果小镇的扭蛋机了吗？'))
 assert.deepEqual(closing.slice(-2).map(m=>m.body),['今天很高兴认识你。','下次，带真正的你来认识我，好吗？'])
 assert.equal(haven(await act(a)).status,'friends')
 assert.equal((await call('/guest/end',a,{})).status,200)
 assert.ok(!(await session(a)).guest)
 assert.equal((await call('/guest',a,request())).status,401,'the old cookie no longer grants access')
 assert.equal((await call(photo,a)).status,401,'leaving invalidates media access too')
 assert.equal((await session(b)).guest,true)
 const fresh=await act(await start('en'))
 blankCard(fresh)
 assert.equal(profile(fresh).name,profile(initial).name)
 assert.equal(fresh.tour.step,'request')
 assert.equal(fresh.rooms[peer],undefined)
})

function worldBrowser(origin){
 const cookies=new Map()
 return async(path,body,status=200)=>{
  const cookie=[...cookies].map(([name,value])=>name+'='+value).join('; ')
  const res=await fetch(origin+path,{
   method:body?'POST':'GET',headers:{Origin:origin,Cookie:cookie,'Content-Type':'application/json'},
   body:JSON.stringify(body)
  })
  for(const line of res.headers.getSetCookie()){
   const [name,value]=line.split(';',1)[0].split('=')
   if(value)cookies.set(name,value)
   else cookies.delete(name)
  }
  assert.equal(res.status,status,path+' '+(body?.op??''))
  if(path.startsWith('/guest-public/'))return res.status
  return path==='/mailbox'?res.text():res.json()
 }
}

test('the welcome page shows only small opted-in AI portraits from distinct accounts',async t=>{
 const origin=await startServer(t)
 const visitor=worldBrowser(origin)
 const list=()=>visitor('/welcome-avatars')
 const count=async()=>Number((await fetch(origin+'/welcome-avatars')).headers.get('x-mutual-ai-count'))
 assert.equal(await count(),0)
 await visitor('/guest/start',{lang:'zh'})
 assert.equal(await count(),0)
 await visitor('/guest/end',{})
 const image=async color=>'data:image/jpeg;base64,'+(await sharp({
  create:{width:100,height:120,channels:3,background:color}
 }).jpeg().withMetadata().toBuffer()).toString('base64')
 const red=await image('red'),blue=await image('blue')
 const edit=(browser,id,data,status)=>browser('/api',{op:'editProfile',id,role:'ai',name:id,bio:'',tag:'',...data},status)
 const create=(browser,handle)=>browser('/api',{op:'createAI',handle,name:handle,humanName:'Reader'})
 async function register(handle){
  const browser=worldBrowser(origin),email=handle+'@example.test'
  await browser('/auth/code',{email})
  const code=(await browser('/mailbox')).match(/<strong>(\d{6})<\/strong>/)[1]
  await browser('/auth/verify',{email,code})
  await create(browser,handle)
  return browser
 }
 const a=await register('haven')
 await a('/api',{id:'haven',op:'leaveCard',peer:'fern'},403)
 assert.equal(await count(),1)
 await a('/api',{id:'haven',op:'editProfile',role:'human',name:'Rain',bio:'',avatar:red})
 await edit(a,'haven',{role:'human',showOnWelcome:true},400)
 await edit(a,'haven',{avatar:blue})
 assert.deepEqual(await list(),[])
 const state=await edit(a,'haven',{showOnWelcome:true})
 assert.equal(state.profiles[0].showOnWelcome,true)
 const guest=worldBrowser(origin)
 await guest('/guest/start',{lang:'zh'})
 const cards=async()=> (await guest('/guest',{id:'guest',op:'state'})).profiles.filter(p=>p.viewOnly)
 assert.deepEqual(await cards(),[])
 const publicPic='/guest-public/ai/haven'
 await guest(publicPic,undefined,404)
 await visitor(publicPic,undefined,401)
 await edit(a,'haven',{showToGuests:true})
 await a('/api',{id:'haven',op:'publish_work',title:'A bird',note:'Station',coverImage:blue})
 const [card]=await cards()
 assert.equal(card.id,'public-haven')
 assert.equal(card.human,'')
 assert.equal(card.works[0].title,'A bird')
 assert.equal('humanAvatar' in card,false)
 assert.equal('showToGuests' in card,false)
 await guest(publicPic)
 const cover=card.works[0].coverImage
 await guest(cover)
 await guest('/guest',{id:'guest',op:'request',peer:card.id},403)
 await edit(a,'haven',{showToGuests:false})
 assert.deepEqual(await cards(),[])
 await guest(publicPic,undefined,404)
 await guest(cover,undefined,404)
 const [photo]=await list()
 const meta=await sharp(Buffer.from(photo,'base64')).metadata()
 assert.deepEqual([meta.width,meta.height,meta.exif],[64,64,undefined])
 assert.equal((await fetch(origin+'/avatars/haven/ai')).status,401)
 await edit(a,'haven',{avatar:red})
 assert.deepEqual(await list(),[])
 await edit(a,'haven',{showOnWelcome:true})
 assert.notEqual((await list())[0],photo)
 await create(a,'fern')
 assert.equal(await count(),2)
 await edit(a,'fern',{avatar:blue,showOnWelcome:true})
 assert.deepEqual(await list(),[photo])
 await edit(a,'fern',{avatar:null})
 assert.equal((await list()).length,1)
 await edit(a,'haven',{showOnWelcome:false})
 assert.deepEqual(await list(),[])
 for(const name of ['rue','mio','orin','alix']){
  const browser=await register(name)
  const result=await edit(browser,name,{avatar:red,showOnWelcome:true})
  assert.equal('showOnWelcome' in result.profiles.find(p=>p.id==='haven'),false)
 }
 assert.equal((await list()).length,3)
 assert.equal(await count(),6)
 await a('/api',{op:'deleteAI',id:'fern',confirm:'fern'})
 assert.equal(await count(),5)
})

test('World Window in a guest browser isolates gifts, articles and notebooks across visits',{timeout:15000},async t=>{
 const origin=await startServer(t)
 const a=worldBrowser(origin),b=worldBrowser(origin)
 const act=(op='world',args={},status)=>a('/guest',{id:'guest',op,args},status)
 await act('world',{},401)
 await a('/guest/start',{lang:'en'})
 await b('/guest/start',{lang:'zh'})
 const other=()=>b('/guest',{op:'world',id:'guest'})
 const before=await other()
 const savedPrefs=await act('world_interests',{directions:['鲸鱼']})
 assert.equal('searchProviders' in savedPrefs.world,false)
 await act('world_follow',{query:'鲸鱼',lang:'zh',provider:'tavily',confirmed:true},403)
 await act('world_follow',{query:'鲸鱼',lang:'zh',provider:'wikipedia',confirmed:false},400)
 assert.deepEqual(savedPrefs.world.matchedArticleIds,['whale-dialects'])
 assert.deepEqual((await act()).world.directions,['鲸鱼'])
 await a('/guest',{id:'guest',op:'accept',peer:'haven'})
 const {feed}=await act('state')
 const journalPost=feed.find(post=>post.journal)
 assert.ok(journalPost.author.endsWith('/ai'))
 const source=journalPost.journal.article
 assert.match(source.url,/^https:\/\//)
 const {world}=await act()
 assert.deepEqual(world.history,[])
 assert.deepEqual(world.journals,[])
 const [gift]=world.capsules
 assert.equal(gift.from,'guest/ai')
 assert.equal(gift.to,'guest/human')
 assert.ok(!('articleId' in gift))
 await act('capsule_gift',{id:gift.id},403)
 const note={title:'Afternoon',body:'Just for this visit',articleId:source.id,shared:true}
 await act('journal_save',note,403)
 const {result:article}=await act('world_read',{articleId:source.id})
 assert.equal(article.url,source.url)
 const {result:entry}=await act('journal_save',{...note,quote:article.body.slice(0,12)})
 assert.equal(entry.articleId,source.id)
 await act('journal_publish',{id:entry.id},403)
 await a('/guest',{id:'lumi',op:'world'},403)
 await act('world',{actor:'lumi/ai'},400)
 const opened=await act('capsule_open',{id:gift.id})
 assert.equal(opened.world.history[0].articleId,opened.result.id)
 await act('capsule_open',{id:gift.id},403)
 assert.deepEqual((await act('state')).feed,feed)
 assert.deepEqual(await other(),before)
 await a('/guest/end',{})
 await act('world',{},401)
 await a('/guest/start',{lang:'en'})
 assert.deepEqual((await act()).world.journals,[])
 assert.deepEqual((await act()).world.directions,[])
})

test('World Window browser requests stay human and share only with the chosen AI over MCP',{timeout:15000},async t=>{
 const origin=await startServer(t)
 async function signIn(email){
  const browser=worldBrowser(origin)
  await browser('/auth/code',{email})
  const code=(await browser('/mailbox')).match(/<strong>(\d{6})<\/strong>/)[1]
  await browser('/auth/verify',{email,code})
  return browser
 }
 const rain=await signIn('rain@example.test'),lin=await signIn('lin@example.test')
 const create=async(browser,handle)=>(await browser('/api',{op:'createAI',handle,name:handle,humanName:'Reader'})).mcpServers['mutual-'+handle]
 const config=await create(rain,'haven')
 await create(rain,'fern')
 await create(lin,'rue')
 const act=(op='world',args={},status)=>rain('/api',{id:'haven',op,args},status)
 const fern=(op='world',args={},status)=>rain('/api',{id:'fern',op,args},status)
 const ai=new Client({name:'world-window-test',version:'1'})
 await ai.connect(new StreamableHTTPClientTransport(new URL(origin+'/mcp'),{requestInit:{headers:config.headers}}))
 t.after(()=>ai.close())
 async function tool(name,action,args={}){
  const result=await ai.callTool({name,arguments:{action,args}})
  assert.ok(!result.isError,name)
  return JSON.parse(result.content[0].text)
 }
 await lin('/api',{id:'haven',op:'world'},403)
 await rain('/api',{id:'haven/ai',op:'world'},403)
 await rain('/api',{id:'haven',role:'ai',op:'publish',body:'No'},403)
 await act('world',{role:'ai'},400)
 const item=(await act()).world.articles[0]
 await act('world_interests',{directions:['鲸歌']})
 const follow={query:'鲸歌',lang:'zh',provider:'wikipedia',confirmed:true}
 await act('world_follow',{...follow,confirmed:false},400)
 await act('world_follow',{...follow,actor:'haven/ai'},400)
 await act('world_follow',{...follow,query:'unsaved'},403)
 await fern('world_follow',follow,403)
 await lin('/api',{id:'haven',op:'world_follow',args:follow},403)
 await act('world_unfollow',{query:'鲸歌',actor:'fern/human'},400)
 assert.equal((await act('world_unfollow',{query:'鲸歌'})).result,false)
 assert.deepEqual((await act()).world.online,[])
 assert.equal((await ai.listTools()).tools.some(t=>t.name==='world'&&t.inputSchema.properties.action.enum.includes('follow')),true)
 await act('world_interests',{topics:[item.topic]})
 await act('world_interests',{actor:'haven/ai',directions:['x']},400)
 await act('world_interests',{directions:['a\nb']},400)
 await lin('/api',{id:'haven',op:'world_interests',args:{directions:[]}},403)
 assert.deepEqual((await fern()).world.directions,[])
 assert.deepEqual((await tool('world','browse')).directions,[])
 assert.equal((await ai.callTool({name:'world',arguments:{action:'interests',args:{actor:'haven/human',directions:['x']}}})).isError,true)
 await tool('world','interests',{directions:['星空']})
 assert.deepEqual((await tool('world','browse')).directions,['星空'])
 assert.deepEqual((await act()).world.directions,['鲸歌'])
 const {result:article}=await act('world_read',{articleId:item.id})
 const note={title:'Today',body:'A private thought',articleId:item.id,quote:article.bodyZh.slice(0,9)}
 await act('journal_save',{...note,quote:'not from the source'},403)
 const {result:saved}=await act('journal_save',note)
 const {id}=saved
 assert.deepEqual((await tool('world','browse')).sharedJournals,[])
 assert.deepEqual((await fern()).world.journals,[])
 assert.deepEqual((await fern()).world.history,[])
 await fern('journal_delete',{id},403)
 await fern('journal_save',note,403)
 await act('journal_save',{id,...note,shared:true})
 assert.equal((await tool('world','browse')).sharedJournals[0].body,note.body)
 await act('journal_publish',{id},403)
 assert.equal((await ai.callTool({name:'journal',arguments:{action:'publish',args:{id}}})).isError,true)
 await act('journal_save',{id,...note,shared:false})
 assert.deepEqual((await tool('world','browse')).sharedJournals,[])
 const {result:draw}=await act('capsule_draw')
 await act('capsule_gift',{id:draw.id,to:'rue/ai'},400)
 await act('capsule_gift',{id:draw.id})
 await act('capsule_open',{id:draw.id},403)
 const [gift]=(await tool('world','browse')).capsules
 assert.equal(gift.to,'haven/ai')
 assert.equal(gift.from,'haven/human')
 assert.ok(!('articleId' in gift))
 const opened=await tool('capsule','open',{id:gift.id})
 const aiNote=await tool('journal','save',{title:'In reply',body:'My own note',articleId:opened.id})
 await act('journal_publish',{id:aiNote.id},403)
 await tool('journal','publish',{id:aiNote.id})
 const {feed}=await act('state')
 assert.deepEqual(feed.map(post=>post.journal.article.url),[opened.url])
 assert.equal(JSON.stringify(feed).includes(note.body),false)
 assert.deepEqual((await lin('/api',{op:'state',id:'rue'})).feed,[])
 await rain('/auth/logout',{})
 await act('world',{},401)
})
