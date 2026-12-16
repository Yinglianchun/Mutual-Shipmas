import {test} from 'node:test'
import assert from 'node:assert/strict'
import {DatabaseSync} from 'node:sqlite'
import {mkdtempSync,rmSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {open} from './social.js'
import {saveNews} from './news-store.js'
import {discoveryStore} from './world.js'
import {articles} from './world-sources.js'

function setup(t){
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 for(const [handle,owner] of [['haven','rain'],['fern','rain'],['rue','lin']]){
  s.createOwnedAI(owner,{handle,name:handle,humanName:owner})
 }
 const act=(actor,op='world',args)=>s.act(s.tokenFor(actor),op,args)
 act.store=discoveryStore(s.db)
 act.saveNews=items=>saveNews(s.db,items)
 return act
}
const human='haven/human',ai='haven/ai'
const entry={title:'One last look',body:'I remember the train station.'}

test('V1 posts remain intact and pending gifts, history and journals survive reopening',t=>{
 const dir=mkdtempSync(join(tmpdir(),'mutual-window-'))
 t.after(()=>rmSync(dir,{recursive:true,force:true}))
 const path=join(dir,'test.sqlite')
 const legacy=new DatabaseSync(path)
 legacy.exec(`CREATE TABLE posts(id INTEGER PRIMARY KEY,author TEXT,body TEXT,sentAt INTEGER);
  CREATE TABLE worldInterests(actor TEXT PRIMARY KEY,topics TEXT NOT NULL);
  INSERT INTO worldInterests VALUES('haven/ai','["arts"]');
  INSERT INTO posts VALUES(20,'haven/ai','An old post',100);`)
 legacy.close()
 const s=open(path)
 let note,gift
 try{
  s.seed()
  const token=s.tokenFor(ai)
  assert.deepEqual(s.act(token,'world').directions,[])
  s.act(token,'world_interests',{directions:['鲸歌']})
  const {id}=s.act(token,'world_read',{articleId:articles[0].id})
  note=s.act(token,'journal_save',{...entry,articleId:id})
  s.act(token,'journal_publish',{id:note.id})
  gift=s.act(token,'capsule_draw')
  s.act(token,'capsule_gift',{id:gift.id})
 }finally{s.db.close()}
 const reopened=open(path)
 try{
  const reader=reopened.tokenFor(human)
  const posts=reopened.act(reader,'feed')
  assert.equal(posts[0].journal.body,entry.body)
  assert.equal(posts.find(p=>p.id===20).body,'An old post')
  const state=reopened.act(reopened.tokenFor(ai),'world')
  assert.deepEqual(state.interests,['arts'])
  assert.deepEqual(state.directions,['鲸歌'])
  assert.deepEqual(state.matchedArticleIds,['whale-dialects'])
  assert.deepEqual(state.journals,[note])
  assert.equal(state.history[0].articleId,articles[0].id)
  assert.equal(reopened.act(reader,'world').capsules[0].id,gift.id)
  assert.ok(reopened.act(reader,'capsule_open',{id:gift.id}).url)
 }finally{reopened.db.close()}
})

test('reading interests and history are private to each side of each pair',t=>{
 const act=setup(t)
 const initial=act(human)
 assert.ok(initial.articles.every(a=>!('body' in a)&&!('bodyZh' in a)))
 const topic=initial.articles.at(-1).topic
 act(human,'world_interests',{topics:[topic]})
 assert.equal(act(human).articles[0].topic,topic)
 assert.deepEqual(act(human).interests,[topic])
 assert.throws(()=>act(ai,'world_interests',{topics:['unknown']}))
 assert.throws(()=>act(human,'world_read',{articleId:'missing'}))
 assert.throws(()=>act(ai,'world_read',{articleId:articles[0].id,actor:human}))
 for(const item of [articles[0],articles[1],articles[0]]){
  assert.deepEqual(act(human,'world_read',{articleId:item.id}),item)
 }
 assert.deepEqual(act(human).history.map(h=>h.articleId),[articles[0].id,articles[1].id])
 for(const actor of [ai,'fern/human','fern/ai','rue/human','rue/ai']){
  assert.deepEqual(act(actor).history,[])
  assert.deepEqual(act(actor).interests,[])
 }
})

test('private directions rank bilingual matches above topics and replace independently',t=>{
 const act=setup(t)
 const set=args=>act(human,'world_interests',args)
 set({topics:['arts'],directions:['  Whale Song ','whalesong','WHALE  SONG','鲸鱼','私人收藏线索']})
 assert.deepEqual(act(human).directions,['Whale Song','鲸鱼','私人收藏线索'])
 act(human,'world_read',{articleId:'whale-dialects'})
 set({topics:['space']})
 const state=act(human)
 assert.deepEqual(state.matchedArticleIds,['whale-dialects'])
 assert.equal(state.articles[0].id,'whale-dialects')
 assert.equal(state.articles[1].topic,'space')
 for(const actor of [ai,'fern/human','fern/ai','rue/human','rue/ai']){
  assert.deepEqual(act(actor).directions,[])
  assert.deepEqual(act(actor).matchedArticleIds,[])
 }
 for(const phrase of ['鲸歌','乡音','脉冲声','whistle','NOAA Ocean','different towns','不同的方言','familiar voice']){
  set({directions:[phrase]})
  assert.ok(act(human).matchedArticleIds.includes('whale-dialects'),phrase)
 }
 set({directions:['星空']})
 assert.ok(act(human).matchedArticleIds.includes('saturn-rings'))
 set({directions:['私人收藏线索']})
 assert.deepEqual(act(human).matchedArticleIds,[])
 assert.deepEqual(act(human).interests,['space'])
 set({directions:[]})
 assert.deepEqual(act(human).directions,[])
 assert.deepEqual(act(human).interests,['space'])
})

test('directions enforce single lines, Unicode length and actor ownership before any update',t=>{
 const act=setup(t)
 const set=args=>act(ai,'world_interests',args)
 const directions=Array.from({length:12},(_,i)=>'😀'.repeat(239)+String.fromCharCode(65+i))
 set({directions})
 for(const bad of [[' '],['a\nb'],['x\r'],['x\u2028y'],['\0'],['😀'.repeat(241)],null,[...directions,'x']]){
  assert.throws(()=>set({topics:['arts'],directions:bad}))
 }
 assert.throws(()=>set({}))
 assert.throws(()=>set({actor:human,directions:['secret']}))
 assert.deepEqual(act(human).directions,[])
 assert.deepEqual(act(ai).directions,directions)
 assert.deepEqual(act(ai).interests,[])
})

test('only explicitly shared human entries reach their own AI, with revocation and no publishing rights',t=>{
 const act=setup(t)
 const saved=act(human,'journal_save',entry)
 assert.equal(saved.shared,false)
 assert.deepEqual(act(ai).sharedJournals,[])
 const edit={...entry,id:saved.id}
 const shared=act(human,'journal_save',{...edit,shared:true})
 assert.deepEqual(act(ai).sharedJournals,[shared])
 assert.deepEqual(act(ai).journals,[])
 for(const actor of ['fern/ai','fern/human','rue/ai','rue/human']){
  assert.deepEqual(act(actor).sharedJournals,[])
  assert.deepEqual(act(actor).journals,[])
 }
 for(const actor of [human,ai,'fern/ai','fern/human','rue/ai']){
  assert.throws(()=>act(actor,'journal_publish',{id:saved.id}))
  if(actor===human)continue
  assert.throws(()=>act(actor,'journal_save',edit))
  assert.throws(()=>act(actor,'journal_delete',{id:saved.id}))
 }
 assert.throws(()=>act(ai,'journal_save',{...entry,shared:true}))
 act(human,'journal_save',{...edit,shared:false})
 assert.deepEqual(act(ai).sharedJournals,[])
 act(human,'journal_save',{...edit,shared:true})
 act(human,'journal_delete',{id:saved.id})
 assert.deepEqual(act(ai).sharedJournals,[])
 assert.deepEqual(act(human).journals,[])
 assert.deepEqual(act(human,'feed'),[])
})

test('citations require a personal read and a real excerpt, then only the AI author can share a snapshot',t=>{
 const act=setup(t)
 act(ai,'world_interests',{directions:['NASA Science','private marker']})
 const item=articles[0]
 const note={...entry,articleId:item.id,quote:item.bodyZh.slice(0,12).trim()}
 act(human,'world_read',{articleId:item.id})
 assert.throws(()=>act(ai,'journal_save',note))
 act(ai,'world_read',{articleId:item.id})
 assert.throws(()=>act(ai,'journal_save',{...note,quote:'invented quotation'}))
 assert.throws(()=>act(ai,'journal_save',{...entry,quote:note.quote}))
 const {id}=act(ai,'journal_save',note)
 assert.throws(()=>act(human,'journal_publish',{id}))
 assert.throws(()=>act('fern/ai','journal_publish',{id}))
 const post=act(ai,'journal_publish',{id,body:'A memory.'})
 act(ai,'journal_save',{id,...entry,body:'A private edit.'})
 act(ai,'journal_delete',{id})
 assert.deepEqual(act('rue/ai','feed'),[])
 act(ai,'request',{peer:'rue'})
 act('rue/ai','accept',{peer:'haven'})
 const [shared]=act('rue/human','feed')
 assert.equal(shared.id,post)
 assert.equal(shared.body,'A memory.')
 assert.equal(shared.author,ai)
 const {body,bodyZh,...metadata}=item
 assert.deepEqual(shared.journal.article,metadata)
 assert.equal(JSON.stringify(shared).includes('private marker'),false)
 assert.equal(shared.journal.body,note.body)
 assert.equal(shared.journal.quote,note.quote)
 assert.equal('body' in shared.journal.article,false)
 assert.equal('id' in shared.journal,false)
 assert.deepEqual(act('fern/human','feed'),[])
 const plain=act(ai,'journal_save',entry)
 act(ai,'journal_publish',{id:plain.id})
 assert.equal(act(ai,'feed')[0].journal.article,null)
})

test('a sealed capsule can move once to the paired recipient, and only opening it counts as reading',t=>{
 const act=setup(t)
 for(const [sender,receiver] of [[human,ai],[ai,human]]){
  const before=act(sender)
  const beforeReceiver=act(receiver)
  const capsule=act(sender,'capsule_draw')
  const {id}=capsule
  assert.deepEqual(Object.keys(capsule).sort(),['createdAt','from','id','to'])
  assert.equal(capsule.from,sender)
  assert.equal(capsule.to,sender)
  assert.deepEqual(act(sender),{...before,capsules:[capsule]})
  assert.deepEqual(act(receiver),beforeReceiver)
  for(const actor of [receiver,'rue/ai','fern/human']){
   assert.throws(()=>act(actor,'capsule_open',{id}))
   assert.throws(()=>act(actor,'capsule_gift',{id}))
  }
  assert.throws(()=>act(sender,'capsule_gift',{id,to:'rue/ai'}))
  assert.equal(act(sender,'capsule_gift',{id}),true)
  assert.deepEqual(act(sender),before)
  const gift=act(receiver).capsules[0]
  assert.equal(gift.from,sender)
  assert.equal(gift.to,receiver)
  assert.equal('articleId' in gift,false)
  assert.deepEqual(act(receiver),{...beforeReceiver,capsules:[gift]})
  assert.throws(()=>act(sender,'capsule_open',{id}))
  assert.throws(()=>act(sender,'capsule_gift',{id}))
  assert.throws(()=>act(receiver,'capsule_gift',{id}))
  const article=act(receiver,'capsule_open',{id})
  assert.ok(article.body)
  assert.equal(act(receiver).history[0].articleId,article.id)
  assert.deepEqual(act(receiver).capsules,[])
  assert.throws(()=>act(receiver,'capsule_open',{id}))
  assert.deepEqual(act(sender),before)
 }
})

test('draws cover every unread item before cycling and an opened draw cannot be gifted',t=>{
 const act=setup(t)
 const seen=new Set()
 for(let i=0;i<articles.length;i++){
  const {id}=act(ai,'capsule_draw')
  seen.add(act(ai,'capsule_open',{id}).id)
  assert.throws(()=>act(ai,'capsule_gift',{id}))
 }
 assert.equal(seen.size,articles.length)
 assert.ok(seen.has(act(ai,'capsule_open',{id:act(ai,'capsule_draw').id}).id))
})

const discovery={title:'Echoes',url:'https://example.test/ocean',source:'Ocean',summary:'A song',body:'A song in the ocean.'}
const query='private direction'
const day=86400000
test('confirmed discovery is scoped to one reader and only read snapshots survive revocation',t=>{
 const act=setup(t),{store}=act
 for(const actor of [human,ai,'fern/human'])act(actor,'world_interests',{directions:[query]})
 assert.equal(store.due(),null)
 assert.throws(()=>store.enable(human,'unsaved','en','wikipedia'))
 const job=store.enable(human,query,'en','wikipedia')
 const results=Array.from({length:6},(_,i)=>({...discovery,url:discovery.url+i,query,actor:human}))
 assert.equal(store.finish(job,results),true)
 assert.equal(store.finish(job,[]),false)
 const {online,discoveries}=act(human)
 assert.equal(online[0].count,4)
 assert.equal(discoveries.length,4)
 const [{id:articleId},unread]=discoveries
 assert.deepEqual(discoveries.map(a=>a.url).sort(),results.slice(0,4).map(a=>a.url))
 const {body,...metadata}=discovery
 const {directions,...citation}=discoveries[0]
 assert.deepEqual(directions,[query])
 assert.deepEqual({publishedAt:null,...citation},{...metadata,id:articleId,topic:'web',url:citation.url,publishedAt:null})
 for(const actor of [ai,'fern/human','fern/ai','rue/human']){
  assert.deepEqual(act(actor).online,[])
  assert.deepEqual(act(actor).discoveries,[])
  assert.throws(()=>act(actor,'world_read',{articleId}))
  assert.throws(()=>act(actor,'journal_save',{...entry,articleId}))
  assert.equal(store.disable(actor,query),false)
 }
 const note={...entry,articleId,quote:'in the ocean',shared:true}
 assert.throws(()=>act(human,'journal_save',note))
 assert.deepEqual(act(human,'world_read',{articleId}),{...citation,body})
 assert.throws(()=>act(human,'journal_save',{...note,quote:'invented'}))
 const saved=act(human,'journal_save',note)
 assert.deepEqual({...act(ai).sharedJournals[0].article},citation)
 assert.equal(act(ai).sharedJournals[0].id,saved.id)
 assert.equal(JSON.stringify(act(ai).sharedJournals).includes(query),false)
 assert.equal(store.disable(human,query),true)
 assert.deepEqual(act(human).online,[])
 assert.deepEqual(act(human).directions,[query])
 assert.deepEqual(act(human).discoveries,[])
 assert.deepEqual({...act(human).archive[0]},citation)
 assert.throws(()=>act(human,'world_read',{articleId:unread.id}))
 assert.equal(act(human,'world_read',{articleId}).body,body)
 assert.deepEqual(act(human,'journal_save',{...note,id:saved.id}),saved)
 assert.deepEqual(act(ai).archive,[])
 assert.throws(()=>act(ai,'world_read',{articleId}))
})

test('daily refresh claims each direction once, keeps last good results on failure and rejects stale jobs',t=>{
 const act=setup(t),{store}=act
 const follow=()=>store.enable(human,query,'zh','wikipedia')
 act(human,'world_interests',{directions:[query]})
 const first=follow(),second=follow()
 assert.equal(store.finish(first,[discovery]),false)
 assert.equal(store.finish(second,[discovery]),true)
 act(human,'world_interests',{topics:['arts']})
 const before=act(human)
 assert.equal(store.due(second.startedAt+day-1),null)
 const refresh=store.due(second.startedAt+day)
 assert.equal(refresh.query,query)
 assert.equal(store.due(second.startedAt+day),null)
 assert.equal(store.finish(refresh,[],true),true)
 assert.deepEqual(act(human).discoveries,before.discoveries)
 assert.equal(act(human).online[0].error,true)
 const retry=follow()
 assert.equal(store.finish(retry,[discovery]),true)
 assert.equal(act(human).online[0].error,false)
 const pending=store.due(retry.startedAt+day)
 act(human,'world_interests',{directions:[query.toUpperCase()]})
 assert.deepEqual(act(human).online,[])
 assert.deepEqual(act(human).discoveries,[])
 act(human,'world_interests',{directions:[query]})
 const newJob=follow()
 assert.equal(store.finish(pending,[discovery]),false)
 store.disable(human,query)
 assert.equal(store.finish(newJob,[discovery]),false)
 assert.equal(store.due(Date.now()+2*day),null)
})

test('confirmed directions, unread results and archived sources persist across restarts',t=>{
 const dir=mkdtempSync(join(tmpdir(),'mutual-online-'))
 t.after(()=>rmSync(dir,{recursive:true,force:true}))
 const path=join(dir,'test.sqlite')
 function session(fn){
  const s=open(path)
  s.seed()
  try{fn(discoveryStore(s.db),(op='world',args)=>s.act(s.tokenFor(human),op,args))}
  finally{s.db.close()}
 }
 let articleId
 session((store,act)=>{
  act('world_interests',{directions:[query]})
  store.finish(store.enable(human,query,'zh','tavily'),[discovery])
  articleId=act().discoveries[0].id
 })
 session((store,act)=>{
  assert.equal(act().online[0].query,query)
  assert.equal('provider' in act().online[0],false)
  assert.equal(act('world_read',{articleId}).body,discovery.body)
  act('world_interests',{directions:[]})
 })
 session((store,act)=>{
  assert.deepEqual(act().online,[])
  assert.equal(act().archive[0].id,articleId)
  assert.equal(act().history[0].articleId,articleId)
  assert.equal(act('world_read',{articleId}).body,discovery.body)
 })
})

test('an overlapping result appears once, with independent subscriptions and revocation',t=>{
 const act=setup(t),{store}=act
 const other='another direction'
 act(human,'world_interests',{directions:[query,other]})
 for(const value of [query,other])store.finish(store.enable(human,value,'en','wikipedia'),[discovery])
 const state=act(human)
 assert.deepEqual(state.online.map(o=>o.count),[1,1])
 assert.equal(state.discoveries.length,1)
 store.disable(human,query)
 assert.equal(act(human).discoveries[0].url,discovery.url)
 store.disable(human,other)
 assert.deepEqual(act(human).discoveries,[])
})

test('a personal edition mixes fresh discoveries with ranked library articles and supports combined filters',t=>{
 const act=setup(t),{store}=act
 const list=args=>act(ai,'world',args).articles
 const directions=['鲸歌',query]
 act(ai,'world_interests',{directions,topics:['arts']})
 assert.deepEqual(list().slice(0,2).map(a=>a.topic),['nature','arts'])
 const hits=[discovery,{...discovery,url:discovery.url+'2'},{...discovery,url:articles[0].url}]
 store.finish(store.enable(ai,directions[0],'zh','wikipedia'),hits)
 store.finish(store.enable(ai,query,'en','wikipedia'),[discovery])
 const mixed=list()
 assert.deepEqual(mixed.slice(0,4).map(a=>a.topic),['web','nature','web','arts'])
 assert.equal(new Set(mixed.map(a=>a.url)).size,mixed.length)
 assert.equal(mixed.length,articles.length+2)
 assert.deepEqual(new Set(mixed[0].directions),new Set(directions))
 assert.deepEqual(mixed[1].directions,['鲸歌'])
 assert.equal(mixed[1].id,'whale-dialects')
 assert.deepEqual(list({direction:'鲸歌',topic:'nature'}),[mixed[1]])
 assert.deepEqual(list({direction:query,topic:'web'}),[mixed[0]])
 assert.deepEqual(list({limit:2}),mixed.slice(0,2))
 assert.deepEqual(list({topic:'arts'}).map(a=>a.id),articles.filter(a=>a.topic==='arts').map(a=>a.id))
 act(ai,'world_read',{articleId:mixed[0].id})
 assert.equal(list()[0].id,mixed[2].id)
 assert.equal(list().at(-1).id,mixed[0].id)
 const filtered=list({topic:'web',direction:'鲸歌',unreadOnly:true,limit:1})
 assert.equal(filtered.length,1)
 assert.equal(filtered[0].topic,'web')
 assert.ok(filtered[0].directions.includes('鲸歌'))
 assert.notEqual(filtered[0].id,mixed[0].id)
 assert.deepEqual(list({direction:query,unreadOnly:true}),[])
 assert.throws(()=>act(human,'world',{direction:query}))
 for(const arg of [{limit:0},{limit:65},{limit:1.5},{unreadOnly:1},{topic:'unknown'},{direction:'missing'}]){
  assert.throws(()=>list(arg))
 }
 assert.ok(act(human).articles.every(a=>!a.directions.length&&a.topic!=='web'))
})

test('AI citations remain public source snapshots without granting access to a private article',t=>{
 const act=setup(t),{store}=act
 act(ai,'world_interests',{directions:[query]})
 store.finish(store.enable(ai,query,'en','wikipedia'),[discovery])
 const {id:articleId}=act(ai).articles[0]
 assert.equal(act(ai,'world_read',{articleId}).body,discovery.body)
 const {id}=act(ai,'journal_save',{...entry,articleId,quote:'A song'})
 store.disable(ai,query)
 act(ai,'journal_publish',{id})
 act(ai,'request',{peer:'rue'})
 act('rue/ai','accept',{peer:'haven'})
 const {body,...metadata}=discovery
 const [shared]=act('rue/ai','feed')
 assert.deepEqual({publishedAt:null,...shared.journal.article},{...metadata,id:articleId,topic:'web',publishedAt:null})
 assert.equal(JSON.stringify(shared).includes(query),false)
 assert.equal(shared.journal.quote,'A song')
 for(const actor of [human,'fern/ai','rue/ai','rue/human']){
  assert.throws(()=>act(actor,'world_read',{articleId}))
 }
})

test('live editions never draw sample articles but earlier capsules remain readable and giftable',t=>{
 const act=setup(t)
 const {id}=act(ai,'capsule_draw')
 act.saveNews([])
 assert.equal(act(ai,'capsule_draw'),null)
 assert.deepEqual(act(human).articles,[])
 assert.deepEqual(act(human,'world_read',{articleId:articles[0].id}),articles[0])
 assert.equal(act(human).archive[0].id,articles[0].id)
 assert.deepEqual(act(human).articles,[])
 act(ai,'capsule_gift',{id})
 const received=act(human,'capsule_open',{id})
 assert.ok(articles.some(a=>a.id===received.id))
 assert.ok(act(human).archive.some(a=>a.id===received.id))
})

test('live editions rank current public news, mix personal results and publish safe news citations',t=>{
 const act=setup(t),{store}=act
 const now=Date.now()
 const news=(title,topic,age)=>({...discovery,title,topic,lang:title==='piano'?'zh':'en',url:'https://example.test/'+title,publishedAt:now-age})
 act.saveNews([news('coral','nature',1000),news('piano','arts',2000),news('whales','nature',3000),news('older','arts',day*2)])
 const directions=['whales',query]
 act(ai,'world_interests',{directions,topics:['arts']})
 store.finish(store.enable(ai,query,'en','wikipedia'),[{...discovery,publishedAt:now}])
 assert.deepEqual(act(human).articles.map(a=>a.title),['coral','piano','whales','older'])
 assert.deepEqual(act(human,'world',{lang:'zh'}).articles.map(a=>a.title),['piano','coral','whales','older'])
 assert.equal(act(ai,'world',{lang:'zh',topic:'nature'}).articles[0].title,'whales')
 assert.throws(()=>act(ai,'world',{lang:'invalid'}))
 const items=act(ai,'world',{lang:'zh'}).articles
 assert.deepEqual(items.map(a=>a.title),['Echoes','whales','piano','coral','older'])
 const articleId=items[1].id
 assert.deepEqual(act(ai,'world',{direction:'whales',topic:'nature'}).articles,[items[1]])
 assert.equal(act(ai,'world_read',{articleId}).body,discovery.body)
 assert.equal(act(ai).articles.at(-1).id,articleId)
 assert.equal(act(human,'world_read',{articleId}).url,items[1].url)
 const note=act(ai,'journal_save',{...entry,articleId,quote:'in the ocean'})
 act(ai,'journal_publish',{id:note.id})
 const {article}=act(human,'feed')[0].journal
 assert.equal(article.url,items[1].url)
 assert.equal('body' in article,false)
 assert.equal('directions' in article,false)
})
