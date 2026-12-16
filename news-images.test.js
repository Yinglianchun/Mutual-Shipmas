import test from 'node:test'
import assert from 'node:assert/strict'
import sharp from 'sharp'
import {newsImages,publicAddress,pageCover,capsulePreview} from './news-images.js'
import {open} from './social.js'
import {onlineReader} from './world-follow.js'
import {saveNews,usePublicNews} from './news-store.js'

const url='https://publisher.example/stories/42'
const article={id:'web-one',url,imageUrl:'https://cdn.example/art.jpg'}
const photo=await sharp({create:{width:1550,height:980,channels:3,background:'#368a99'}}).png().toBuffer()

test('page covers use publisher metadata or article photos and ignore unrelated artwork',()=>{
 const find=html=>pageCover(html,url)?.href
 assert.equal(find('<img src="/header.jpg"><article><img src="tiny.png" width="1"><img data-src="story.jpg"></article>'),'https://publisher.example/stories/story.jpg')
 assert.equal(find('<meta content="//cdn.example/cover?a=b&amp;c=d" property="og:image"><article><img src="/banner.jpg"></article>'),'https://cdn.example/cover?a=b&c=d')
 assert.equal(find('<meta name="twitter:image" content="/logo.jpg"><div class="works-cover ui-left"><img src="/comic.jpg"></div>'),'https://publisher.example/comic.jpg')
 assert.equal(find('<meta property="og:image" content="file:///logo.png"><img src="/ad.jpg"><article><img src="qrcode.png"></article>'),undefined)
})

test('photo requests use only public addresses and validate the destination before connecting',async()=>{
 for(const address of ['127.0.0.1','10.20.0.4','169.254.169.254','100.64.2.1','192.168.0.1','203.0.113.1','0.0.0.0','8.8.8.8']){
  const result=await new Promise(resolve=>publicAddress('example.test',{},(err,ip)=>resolve(err?null:ip),(_host,_opts,done)=>done(null,address)))
  assert.equal(result,address==='8.8.8.8'?address:null)
 }
 let requests=0
 const cover=newsImages(()=>{requests++})
 for(const bad of ['http://bad.example','https://127.1/a','https://[::1]','https://local.test:8080','https://name@host.example','https://local','https://a.internal']){
  const target=pageCover('<meta property="og:image" content="'+bad+'">',url)
  assert.equal(target?.href,bad.startsWith('http:')?'https://bad.example/':undefined)
  assert.equal(await cover({...article,id:bad,url:bad}),undefined)
 }
 assert.equal(requests,0)
})

test('previews deduplicate downloads, return bounded JPEGs and try the article on invalid media',async()=>{
 const called=[]
 const cover=newsImages(async(link,page)=>{
  called.push(link.href)
  return {url:link,bytes:page?Buffer.from('<meta property="og:image" content="/alternative.png">'):
   link.href===article.imageUrl?Buffer.from('<svg/>'):photo}
 })
 const [a,b]=await Promise.all([cover(article),cover(article)])
 assert.equal(a,b)
 assert.equal(a,await cover(article))
 assert.deepEqual(called,[article.imageUrl,url,'https://publisher.example/alternative.png'])
 const info=await sharp(a).metadata()
 assert.equal(info.format,'jpeg')
 assert.equal(info.width,1000)
})

test('a sealed draw starts its cover immediately, even for a gift, and opening reuses that download',async t=>{
 const started=[]
 const pending=Promise.withResolvers()
 const coverFor=newsImages(async link=>{
  started.push(link.href)
  await pending.promise
  return {url:link,bytes:photo}
 })
 const main=open(':memory:',{demo:false,coverFor})
 const guest=open(':memory:',{demo:false,coverFor})
 t.after(()=>{pending.resolve();guest.db.close();main.db.close()})
 saveNews(main.db,[{...article,id:'news-one',title:'Stars',topic:'space',source:'Science',summary:'Tonight',body:'Stars tonight.',publishedAt:Date.now()}])
 usePublicNews(guest.db,main.db)
 guest.createOwnedAI('owner',{handle:'guest',name:'Guest',humanName:'Reader'})
 const act=(role,op,args={})=>guest.act(guest.tokenFor('guest/'+role),op,args)
 const sealed=act('ai','capsule_draw')
 assert.deepEqual(started,[article.imageUrl])
 assert.deepEqual(Object.keys(sealed).sort(),['createdAt','from','id','to'])
 act('ai','capsule_gift',{id:sealed.id})
 assert.deepEqual(act('human','world').history,[])
 assert.deepEqual(act('ai','world').history,[])
 const opened=act('human','capsule_open',{id:sealed.id})
 const requested=coverFor(opened)
 pending.resolve()
 assert.ok((await requested).length)
 const preview=await capsulePreview(opened,coverFor)
 assert.match(preview,/^data:image\/jpeg;base64,/)
 const info=await sharp(Buffer.from(preview.split(',')[1],'base64')).metadata()
 assert.equal(info.width,400)
 assert.equal(info.format,'jpeg')
 assert.deepEqual(started,[article.imageUrl])
})

test('a slow or missing capsule cover never holds the article until the full download',async()=>{
 const news={...article,id:'news-late'}
 const pending=Promise.withResolvers()
 const coverFor=newsImages(()=>pending.promise)
 const download=coverFor(news)
 assert.equal(await capsulePreview(news,coverFor),undefined)
 pending.resolve({url:new URL(news.imageUrl),bytes:photo})
 assert.ok(await download)
 assert.ok(await capsulePreview(news,coverFor))
 assert.equal(await capsulePreview(news,async()=>undefined),undefined)
 assert.equal(await capsulePreview(news,async()=>{throw Error('Offline')}),undefined)
})

test('missing previews are cached briefly and a full first viewport is queued, not dropped',async()=>{
 let count=0,active=0,peak=0
 const cover=newsImages(async()=>{
  count++
  active++
  peak=Math.max(peak,active)
  await new Promise(resolve=>setImmediate(resolve))
  active--
  throw Error('Offline')
 })
 const requests=Array.from({length:9},(_,i)=>({id:'news-'+i,url}))
 assert.ok((await Promise.all(requests.map(cover))).every(x=>!x))
 await cover(requests[0])
 assert.equal(peak,4)
 assert.equal(count,9)
})

test('a private search cover does not leak to another reader, mark read or outlive an unread result',async t=>{
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 s.createOwnedAI('account',{handle:'lily',name:'Lily',humanName:'Reader'})
 const actor='lily/human',token=s.tokenFor(actor),query='Comics'
 const reader=onlineReader({search:async()=>[{...article,source:'Publisher',title:'Issue 4',summary:'A comic',body:'The full note'}]})
 s.act(token,'world_interests',{directions:[query]})
 await reader.change(s.db,actor,'world_follow',{query,lang:'en',provider:'exa',confirmed:true})
 const [{id}]=s.act(token,'world').discoveries
 assert.equal(reader.articleForImage(s.db,actor,id).imageUrl,article.imageUrl)
 assert.equal(reader.articleForImage(s.db,'lily/ai',id),undefined)
 assert.equal(reader.articleForImage(s.db,'another/human',id),undefined)
 assert.deepEqual(s.act(token,'world').history,[])
 await reader.change(s.db,actor,'world_unfollow',{query})
 assert.equal(reader.articleForImage(s.db,actor,id),undefined)
})

test('guests share public articles, but a personal search and its photos never enter that catalogue',async t=>{
 const [main,a,b]=Array.from({length:3},()=>open(':memory:',{demo:false}))
 t.after(()=>{for(const s of [main,a,b])s.db.close()})
 const actor='guest/human',query='Tidal pools'
 const reader=onlineReader({search:async()=>[{...article,source:'Shore',title:'Tides',summary:'Today',body:'Today at low tide.',publishedAt:Date.now()}]})
 saveNews(main.db,[{title:'Stars',url:'https://public.example/stars',source:'Science',topic:'space',summary:'Tonight',body:'Stars tonight.',publishedAt:Date.now()}])
 for(const s of [a,b]){
  s.createOwnedAI('owner',{handle:'guest',name:'Guest',humanName:'Reader'})
  usePublicNews(s.db,main.db)
 }
 a.act(a.tokenFor(actor),'world_interests',{directions:[query]})
 await reader.change(a.db,actor,'world_follow',{query,lang:'en',provider:'exa',confirmed:true},true)
 const [privateItem]=a.act(a.tokenFor(actor),'world').discoveries
 assert.equal(reader.articleForImage(a.db,actor,privateItem.id).imageUrl,article.imageUrl)
 assert.equal(reader.articleForImage(b.db,actor,privateItem.id),undefined)
 assert.deepEqual(b.act(b.tokenFor(actor),'world').articles.map(a=>a.title),['Stars'])
 assert.deepEqual(main.db.prepare('SELECT title FROM worldNews').all().map(a=>a.title),['Stars'])
})
