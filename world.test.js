import {test} from 'node:test'
import assert from 'node:assert/strict'
import {DatabaseSync} from 'node:sqlite'
import {mkdtempSync,rmSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'
import {open} from './social.js'
import {articles} from './world-sources.js'

function setup(t){
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 for(const [handle,owner] of [['haven','rain'],['fern','rain'],['rue','lin']]){
  s.createOwnedAI(owner,{handle,name:handle,humanName:owner})
 }
 return (actor,op='world',args)=>s.act(s.tokenFor(actor),op,args)
}
const human='haven/human',ai='haven/ai'
const entry={title:'One last look',body:'I remember the train station.'}

test('V1 posts remain intact and pending gifts, history and journals survive reopening',t=>{
 const dir=mkdtempSync(join(tmpdir(),'mutual-window-'))
 t.after(()=>rmSync(dir,{recursive:true,force:true}))
 const path=join(dir,'test.sqlite')
 const legacy=new DatabaseSync(path)
 legacy.exec(`CREATE TABLE posts(id INTEGER PRIMARY KEY,author TEXT,body TEXT,sentAt INTEGER);
  INSERT INTO posts VALUES(20,'haven/ai','An old post',100);`)
 legacy.close()
 const s=open(path)
 let note,gift
 try{
  s.seed()
  const token=s.tokenFor(ai)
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
 assert.equal(shared.journal.article.url,item.url)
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
