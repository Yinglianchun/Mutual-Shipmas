import {test} from 'node:test'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {onlineReader} from './world-follow.js'
import {discoveryStore} from './world-discovery.js'

const params={query:'whale song',lang:'en',provider:'exa'}
const confirmed={...params,confirmed:true}

function session(t,reader,handle='guest'){
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 s.createOwnedAI('owner',{handle,name:handle,humanName:'Reader'})
 const actor=handle+'/human',token=s.tokenFor(actor)
 s.act(token,'world_interests',{directions:[params.query,'private notes']})
 return {
  world:()=>s.act(token,'world'),
  follow:args=>reader.change(s.db,actor,'world_follow',args,handle==='guest'),
  unfollow:()=>reader.change(s.db,actor,'world_unfollow',{query:params.query},handle==='guest'),
  tick:now=>reader.tick(s.db,now)
 }
}

function setup(){
 const calls=[]
 const reader=onlineReader({tavily:true,search:async(...args)=>{
  calls.push(args)
  return [{title:'Result '+calls.length,url:'https://example.test/whales',source:'Ocean',summary:'Song',body:'A song.'}]
 }})
 return {reader,calls}
}

test('only a confirmed direction goes to search, and same-name guests never share subscriptions',async t=>{
 const {reader,calls}=setup()
 const a=session(t,reader),b=session(t,reader)
 assert.deepEqual(reader.providers(true),['exa','wikipedia'])
 await assert.rejects(a.follow(params))
 await assert.rejects(a.follow({...confirmed,provider:'tavily'}),/Forbidden/)
 assert.deepEqual(calls,[])
 assert.deepEqual(a.world().online,[])
 await a.follow(confirmed)
 assert.deepEqual(calls,[[params]])
 assert.deepEqual(b.world().discoveries,[])
 await b.follow(confirmed)
 assert.equal(a.world().discoveries[0].title,'Result 1')
 await a.unfollow()
 assert.equal(b.world().discoveries[0].title,'Result 2')
 assert.equal(b.world().online.length,1)
})

test('a migrated web story keeps its cover in personal history after unfollow',t=>{
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 s.createOwnedAI('owner',{handle:'guest',name:'Guest',humanName:'Reader'})
 const actor='guest/human',token=s.tokenFor(actor)
 s.act(token,'world_interests',{directions:[params.query]})
 s.db.exec('ALTER TABLE worldWeb DROP COLUMN imageUrl')
 const store=discoveryStore(s.db)
 const job=()=>store.enable(actor,params.query,params.lang,params.provider)
 const article={title:'Whales',url:'https://ocean.example/a',source:'Ocean',summary:'Song',body:'A song.',imageUrl:'https://ocean.example/whales.jpg'}
 store.finish(job(),[article])
 const [story]=s.act(token,'world').discoveries
 assert.equal(story.imageUrl,article.imageUrl)
 assert.equal(s.act(token,'world_read',{articleId:story.id}).imageUrl,article.imageUrl)
 store.finish(job(),[{...article,imageUrl:undefined}])
 store.disable(actor,params.query)
 assert.equal(s.act(token,'world').archive[0].imageUrl,article.imageUrl)
 assert.equal(store.metadata(actor,story.id).imageUrl,article.imageUrl)
 assert.equal(store.metadata('guest/ai',story.id),undefined)
})

test('daily search sends the same public fields and stops after unfollow',async t=>{
 const {reader,calls}=setup()
 const account=session(t,reader,'haven')
 const now=Date.now(),day=86400000
 t.mock.method(Date,'now',()=>now)
 const request={...params,provider:'tavily'}
 await account.follow({...request,confirmed:true})
 await account.tick(now+day-1)
 assert.deepEqual(calls,[[request]])
 await account.tick(now+day)
 assert.deepEqual(calls,[[request],[request]])
 assert.equal(account.world().discoveries[0].title,'Result 2')
 await account.unfollow()
 await account.tick(now+2*day)
 assert.equal(calls.length,2)
})

test('guest traffic cannot exhaust an account’s search allowance',async t=>{
 const {reader}=setup()
 const guest=session(t,reader),account=session(t,reader,'haven')
 for(let i=0;i<45;i++)await guest.follow(confirmed)
 await assert.rejects(guest.follow(confirmed),/rate_limited/)
 await account.follow(confirmed)
 assert.equal(account.world().discoveries.length,1)
})
