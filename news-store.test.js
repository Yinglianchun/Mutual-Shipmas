import test from 'node:test'
import assert from 'node:assert/strict'
import {open} from './social.js'
import {openNews,saveNews,usePublicNews,week} from './news-store.js'
import {discoveryStore} from './world-discovery.js'

const story={url:'https://example.test/one',source:'News',topic:'science',lang:'en',title:'One',summary:'Excerpt',body:'A longer excerpt.'}
function reader(t){
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 s.createOwnedAI('owner',{handle:'moss',name:'Moss',humanName:'Reader'})
 return {db:s.db,act:(op='world',args,role='human')=>s.act(s.tokenFor('moss/'+role),op,args)}
}

test('a seven-day edition expires on the publication boundary, retaining private reads',t=>{
 const {db,act}=reader(t)
 let now=Date.now()
 t.mock.method(Date,'now',()=>now)
 const items=[{...story,publishedAt:now-week+1},{...story,url:story.url+'old',publishedAt:now-week}]
 saveNews(db,items)
 assert.equal(act().articles.length,1)
 const articleId=act().articles[0].id
 act('world_read',{articleId})
 now++
 saveNews(db,items)
 assert.deepEqual(act().articles,[])
 assert.equal(act().archive[0].id,articleId)
 assert.equal(act('world_read',{articleId}).body,story.body)
 assert.throws(()=>act('world_read',{articleId},'ai'))
 assert.equal(act('journal_save',{articleId,title:'Later',body:'Note',quote:'A longer excerpt.'}).quote,story.body)
})

test('sealed public news skips repeats, survives expiry and only opens for the recipient',t=>{
 const {db,act}=reader(t)
 let now=Date.now()
 t.mock.method(Date,'now',()=>now)
 saveNews(db,[{...story,publishedAt:now},{...story,url:story.url+'2',publishedAt:now-5}])
 const first=act('capsule_draw'),second=act('capsule_draw')
 assert.equal(first.articleId,undefined)
 const opened=act('capsule_open',{id:first.id})
 assert.match(opened.id,/^news-/)
 const other=act().articles.find(a=>a.id!==opened.id)
 act('capsule_gift',{id:second.id})
 now+=2*week
 saveNews(db,[])
 assert.equal(act('capsule_draw'),null)
 assert.throws(()=>act('world_read',{articleId:other.id},'ai'))
 assert.throws(()=>act('capsule_open',{id:second.id}))
 assert.equal(act('capsule_open',{id:second.id},'ai').id,other.id)
 assert.equal(act('world_read',{articleId:other.id},'ai').url,other.url)
 assert.throws(()=>act('world_read',{articleId:other.id}))
})

test('readers share public refreshes but not histories and a failed source does not erase others',async t=>{
 const main=reader(t),guest=reader(t)
 let calls=0
 const load=openNews(main.db,['up','down'],async name=>{
  calls++
  if(name==='down')throw Error()
  return [{...story,publishedAt:Date.now()}]
 })
 usePublicNews(guest.db,main.db)
 await Promise.all([load(),load(),load()])
 assert.equal(calls,2)
 const articleId=main.act().articles[0].id
 assert.equal(guest.act('world_read',{articleId}).body,story.body)
 assert.deepEqual(main.act().history,[])
 assert.equal(guest.act().history.length,1)
})

test('a repeated search cannot renew an old result or make an old publication fresh',t=>{
 const {db,act}=reader(t)
 let now=Date.now()
 t.mock.method(Date,'now',()=>now)
 saveNews(db,[])
 const store=discoveryStore(db),query='comics'
 act('world_interests',{directions:[query]})
 const refresh=()=>store.finish(store.enable('moss/human',query,'zh','exa'),[
  {...story,publishedAt:now-week*3},{...story,url:story.url+'two'}])
 refresh()
 assert.equal(act().articles.length,0)
 const hits=act('world',{direction:query}).articles
 assert.equal(hits.length,2)
 const articleId=hits[0].id
 act('world_read',{articleId})
 now+=week
 refresh()
 assert.deepEqual(act('world',{direction:query}).articles,[])
 assert.equal(act().online[0].count,0)
 assert.equal(act('world_read',{articleId}).url,hits[0].url)
})

test('refresh backfills a legacy story image without changing its read snapshot',t=>{
 const {db,act}=reader(t)
 db.exec('CREATE TABLE worldNews(id TEXT PRIMARY KEY,url TEXT UNIQUE,topic TEXT,source TEXT,lang TEXT,title TEXT,summary TEXT,body TEXT,publishedAt INTEGER)')
 const publishedAt=Date.now()-1000,articleId='news-'+crypto.randomUUID(),imageUrl='https://example.test/lead.jpg'
 db.prepare('INSERT INTO worldNews VALUES(?,?,?,?,?,?,?,?,?)').run(articleId,story.url,story.topic,story.source,story.lang,story.title,story.summary,story.body,publishedAt)
 saveNews(db,[])
 assert.ok(!('imageUrl' in act('world_read',{articleId})))
 saveNews(db,[{...story,publishedAt:publishedAt+1,title:'Revised',body:'Changed',imageUrl}])
 saveNews(db,[{...story,publishedAt,imageUrl:'https://example.test/new.jpg'},{...story,publishedAt}])
 assert.equal(act().articles[0].imageUrl,imageUrl)
 const row=act('world_read',{articleId})
 assert.equal(row.imageUrl,imageUrl)
 assert.equal(row.title,story.title)
 assert.equal(row.body,story.body)
 assert.equal(row.publishedAt,publishedAt)
})
