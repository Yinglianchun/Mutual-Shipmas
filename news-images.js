import {lookup} from 'node:dns'
import {get} from 'node:https'
import {isIP} from 'node:net'
import {setTimeout as delay} from 'node:timers/promises'
import {Parser} from 'htmlparser2'
import ipaddr from 'ipaddr.js'
import sharp from 'sharp'

// These URLs come from publishers, including search results on unfamiliar hosts.
// Check the address actually used by TLS, on every hop, without a second lookup.
export function publicAddress(host,options,done,resolve=lookup){
 resolve(host,{family:4},(error,address)=>{
  if(error||!ipaddr.isValid(address)||ipaddr.parse(address).range()!=='unicast')return done(Error('Invalid image host'))
  done(null,address,4)
 })
}

function link(raw,base){
 if(!raw||typeof raw!=='string'||raw.length>2048)return
 const url=URL.parse(raw,base)
 if(!url||url.protocol!=='https:'||url.username||url.password||url.port||
    !url.hostname.includes('.')||isIP(url.hostname)||url.hostname.startsWith('[')||
    /\.(local|internal|localhost)\.?$/i.test(url.hostname))return
 return url
}

async function download(url,page,signal,redirects=2){
 const response=await new Promise((resolve,reject)=>{
  get(url,{agent:false,lookup:publicAddress,family:4,signal,headers:{
   'User-Agent':'MutualWorldWindow/1.0 (https://mutualtown.cn/; article previews)',
   Accept:page?'text/html, application/xhtml+xml':'image/avif,image/webp,image/png,image/jpeg,image/gif',
   'Accept-Encoding':'identity'
  }},resolve).on('error',reject)
 })
 try{
  const {statusCode:status,headers}=response
  if(status>=300&&status<400&&redirects>0){
   const next=link(headers.location,url)
   if(next)return download(next,page,signal,redirects-1)
  }
  const type=headers['content-type']?.split(';')[0].toLowerCase().trim()
  const limit=page?320*1024:5*1024*1024
  if(status!==200||!type||!(page?/^(text\/html|application\/xhtml\+xml)$/:/^image\/(jpeg|png|webp|gif|avif)$/).test(type))return
  if(!page&&Number(headers['content-length'])>limit)return
  const chunks=[]
  let size=0
  for await(const part of response){
   size+=part.length
   if(size>limit&&!page)return
   chunks.push(size<=limit?part:part.subarray(0,part.length-(size-limit)))
   if(page&&size>=limit)break
  }
  return {url,bytes:Buffer.concat(chunks)}
 }finally{response.destroy()}
}

// Never take the first arbitrary <img> on a page. It is often a masthead or ad.
export function pageCover(html,base){
 let meta,photo,articleDepth=0
 const parser=new Parser({
  onopentag(tag,a){
   if(articleDepth)articleDepth++
   else if(tag==='article'||/(?:^|\s)(?:content_maincontent_content|article-body|comic-cover|works-cover|post-content)(?:\s|$)/i.test(a.class))articleDepth=1
   if(meta)return
   if(tag==='meta'&&/^(og:image(:secure_url|:url)?|twitter:image(:src)?|thumbnailurl)$/i.test(a.property||a.name||a.itemprop))meta=usable(a.content)
   if(tag==='link'&&a.rel==='image_src')meta=usable(a.href)
   if(!photo&&tag==='img'&&(articleDepth||a.itemprop==='image'||/^(?:comicCover|coverImage)$/i.test(a.id))){
    if(Number(a.width)<96||Number(a.height)<70)return
    photo=usable(a['data-src']||a['data-original']||a.src)
   }
  },
  onclosetag(){if(articleDepth)articleDepth--}
 })
 function usable(raw){
  const url=link(raw?.replace(/^http:\/\//i,'https://'),base)
  if(url&&!/(?:^|[/_.-])(?:logo|avatar|qrcode|qr-code|icon|placeholder|pixel|default[-_]?share)(?:[/_.-]|$)|\.svg$/i.test(url.pathname))return url
 }
 parser.end(html)
 return meta??photo
}

async function preview(url,fetch,signal){
 if(!url)return
 const result=await fetch(url,false,signal)
 const data=result?.bytes
 if(!data||!(/^\xff\xd8\xff|^\x89PNG\r\n\x1a\n|^GIF8[79]a|^RIFF....WEBP|^....ftypavif/s.test(data.toString('latin1',0,12))))return
 const image=sharp(data,{limitInputPixels:20_000_000,failOn:'error'})
 const {width,height}=await image.metadata()
 if(!(width>=100&&height>=72)||width>height*5||height>width*4)return
 return image.rotate().resize(1000,1400,{fit:'inside',withoutEnlargement:true}).flatten({background:'white'}).jpeg({quality:83}).toBuffer()
}

async function load(article,fetch){
 const signal=AbortSignal.timeout(8500)
 const source=link(article.url)
 if(!source)return
 const direct=link(article.imageUrl)
 const bytes=await preview(direct,fetch,signal).catch(()=>undefined)
 if(bytes||signal.aborted)return bytes
 const page=await fetch(source,true,signal)
 if(!page)return
 const fallback=pageCover(page.bytes.toString('utf8'),page.url)
 if(fallback&&fallback.href!==direct?.href)return preview(fallback,fetch,signal)
}

// Send a small first frame with an opened capsule. A slow publisher must not
// hold up the reader. The normal image request reuses the in-flight download.
export async function capsulePreview(article,coverFor){
 if(!article?.id.startsWith('news-'))return
 try{
  const bytes=await Promise.race([coverFor(article),delay(120)])
  if(!bytes)return
  const small=await sharp(bytes).resize(400,520,{fit:'inside',withoutEnlargement:true}).jpeg({quality:66}).toBuffer()
  return 'data:image/jpeg;base64,'+small.toString('base64')
 }catch{return undefined}
}

// Cache only after the caller has checked the current reader's access. The
// bounded in-memory cache also coalesces visits from the two feed tabs.
export function newsImages(fetch=download){
 const cache=new Map()
 const waiting=[]
 let bytes=0,active=0
 async function schedule(article){
  if(active>=4)await new Promise(resolve=>waiting.push(resolve))
  else active++
  try{return await load(article,fetch)}
  catch{return undefined}
  finally{
   if(waiting.length)waiting.shift()()
   else active--
  }
 }
 return async article=>{
  const key=article.id
  const prior=cache.get(key)
  if(prior&&(prior.pending||prior.expires>Date.now())&&prior.image===article.imageUrl)return prior.pending??prior.bytes
  if(waiting.length>=24)return
  if(prior)bytes-=prior.bytes?.length??0
  const entry={image:article.imageUrl}
  cache.set(key,entry)
  entry.pending=schedule(article)
  const result=await entry.pending
  if(cache.get(key)!==entry)return result
  entry.pending=null
  entry.bytes=result
  entry.expires=Date.now()+(result?1800000:90000)
  bytes+=result?.length??0
  for(const [key,item] of cache){
   if(bytes<=16*1024*1024&&cache.size<=160)break
   if(item.pending)continue
   cache.delete(key)
   bytes-=item.bytes?.length??0
  }
  return result
 }
}
