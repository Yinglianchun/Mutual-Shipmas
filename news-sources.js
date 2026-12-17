import {XMLParser} from 'fast-xml-parser'
import {Parser} from 'htmlparser2'

export const sources=[
 {source:'科技新報 · 天文',url:'https://technews.tw/category/natural-science/天文/feed/',topic:'space',lang:'zh'},
 {source:'科技新報 · 環境科學',url:'https://technews.tw/category/natural-science/環境科學/feed/',topic:'nature',lang:'zh'},
 {source:'泛科學',url:'https://pansci.asia/feed',topic:'science',lang:'zh'},
 {source:'中国新闻网 · 文化',url:'https://www.chinanews.com.cn/rss/culture.xml',topic:'arts',lang:'zh'},
 {source:'研之有物 · 人文與社會科學',url:'https://research.sinica.edu.tw/humanities-and-social-sciences/feed/',topic:'history',lang:'zh'},
 {source:'NASA',url:'https://www.nasa.gov/feed/',topic:'space',lang:'en'},
 {source:'Phys.org · Ecology',url:'https://phys.org/rss-feed/biology-news/ecology/',topic:'nature',lang:'en'},
 {source:'ScienceDaily',url:'https://www.sciencedaily.com/rss/top/science.xml',topic:'science',lang:'en'},
 {source:'Colossal',url:'https://www.thisiscolossal.com/feed/',topic:'arts',lang:'en'},
 // Public publisher feeds also used by Haven Bridge's world_watcher.DEFAULT_SOURCES.
 {source:'Mongabay',url:'https://news.mongabay.com/feed/',topic:'nature',lang:'en'},
 {source:'OpenAI',url:'https://openai.com/news/rss.xml',topic:'science',lang:'en'},
 {source:'arXiv · AI',url:'https://export.arxiv.org/api/query?search_query=cat%3Acs.AI%20OR%20cat%3Acs.CL%20OR%20cat%3Acs.HC&sortBy=submittedDate&sortOrder=descending&max_results=20',topic:'science',lang:'en'},
 {source:'The Public Domain Review',url:'https://publicdomainreview.org/rss.xml',topic:'history',lang:'en'},
 {source:'ESA / Hubble',url:'https://esahubble.org/images/feed/',topic:'space',lang:'en'},
 {source:'Smithsonian · Art',url:'https://www.smithsonianmag.com/rss/arts-culture/',topic:'arts',lang:'en'},
 {source:'Smithsonian · History',url:'https://www.smithsonianmag.com/rss/history/',topic:'history',lang:'en'},
 {source:'Smithsonian · Nature',url:'https://www.smithsonianmag.com/rss/science-nature/',topic:'nature',lang:'en'},
 {source:'NASA Science',url:'https://science.nasa.gov/feed/',topic:'space',lang:'en'},
 {source:'ESA Science',url:'https://www.esa.int/rss/science.rss',topic:'space',lang:'en'},
 {source:'Archaeology',url:'https://archaeology.org/feed/',topic:'history',lang:'en'},
 {source:'ARTnews',url:'https://www.artnews.com/feed/',topic:'arts',lang:'en'},
 {source:'Science News',url:'https://www.sciencenews.org/feed',topic:'science',lang:'en'},
 {source:'Ars Technica · Science',url:'https://feeds.arstechnica.com/arstechnica/science',topic:'science',lang:'en'},
 {source:'Solidot',url:'https://www.solidot.org/index.rss',topic:'digital',lang:'zh'},
 {source:'少数派',url:'https://sspai.com/feed',topic:'digital',lang:'zh'},
 {source:'The Verge',url:'https://www.theverge.com/rss/index.xml',topic:'digital',lang:'en'},
 {source:'WIRED',url:'https://www.wired.com/feed/rss',topic:'digital',lang:'en'},
 {source:'科技新報 · AI',url:'https://technews.tw/category/ai/feed/',topic:'science',lang:'zh'}
]

const maxBytes=2*1024*1024
const list=value=>value==null?[]:[].concat(value)
const valueOf=node=>typeof node==='string'?node:node?.['#text']??''
const entities={nbsp:' ',amp:'&',quot:'"',apos:"'",lt:'<',gt:'>',hellip:'…',ndash:'–',mdash:'—',
 lsquo:'‘',rsquo:'’',ldquo:'“',rdquo:'”'}
function decode(text){
 return text
  .replace(/&(#x[\da-f]+|#\d+|[a-z]+);/gi,(raw,key)=>{
   if(key[0]!=='#')return entities[key]??raw
   const n=key[1].toLowerCase()==='x'?parseInt(key.slice(2),16):Number(key.slice(1))
   return n>0&&n<=0x10ffff?String.fromCodePoint(n):''
  })
}
function plain(node){
 return decode(valueOf(node))
  .replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1\s*>/gi,' ')
   .replace(/<!--[\s\S]*?-->|<\/?[A-Za-z][^>]*>/g,' ')
  .replace(/[\p{Cc}\p{Bidi_Control}\s]+/gu,' ').trim()
  .replace(/Do stories and artists like this matter to you\? Become a Colossal Member.*/,'')
  .replace(/The post .* appeared first on .*\.$/i,'').trim()
  .replace(/\s*\[(?:…|\.{3})\]$/,'…')
}
function articleImage(item,base){
 let best,score=0
 function consider(raw,attrs,rank){
  if(!raw?.trim()||raw.length>2048)return
  const url=URL.parse(raw,base)
  if(!url||url.protocol!=='https:'||url.username||url.password||url.href===base.href||url.href.length>2048)return
  if(/(?:^|[\/_.-])(?:logo|avatar|icon|sprite|emoji|pixel|1x1|tracker|tracking|blank|spacer|placeholder|transparent|gravatar)(?:[\/_.-]|$)|\.(?:svg|ico|mp4|mp3|pdf)$/i.test(url.hostname+url.pathname))return
  const w=parseInt(attrs.width??attrs['@_width']),h=parseInt(attrs.height??attrs['@_height'])
  if(w<80||h<60)return
  if(w<300||h<160)rank-=3
  if(rank>score){best=url.href;score=rank}
 }
 const thumbnail=thumb=>consider(decode(thumb['@_url']??''),thumb,4)
 for(const group of [item,...list(item['media:group'])]){
  for(const media of [...list(group['media:content']),...list(group.enclosure),...list(group.link).filter(l=>l?.['@_rel']==='enclosure')]){
   list(media?.['media:thumbnail']).forEach(thumbnail)
   if(media?.['@_medium']&&media['@_medium']!=='image')continue
   if(media?.['@_type']&&!/^image\//i.test(media['@_type']))continue
   consider(decode(media?.['@_url']??media?.['@_href']??''),media,8)
  }
  list(group['media:thumbnail']).forEach(thumbnail)
 }
 for(const node of [item['content:encoded'],item.content,item.description,item.summary]){
  if(score===8)break
  const html=valueOf(node)
  if(!html)continue
  let figure=false
  new Parser({
   onopentag(name,attrs){
    if(name==='figure')figure=true
    if(name==='img')for(const key of ['data-src','data-lazy-src','src'])consider(attrs[key],attrs,figure?7:6)
   },
   onclosetag(name){if(name==='figure')figure=false}
  }).end(html.includes('<')?html:decode(html))
 }
 return best
}
function excerpt(text,limit){
 return text.length<=limit?text:text.slice(0,limit-1).replace(/[\uD800-\uDBFF]$/,'').trimEnd()+'…'
}

function parseFeed(xml,{source,topic,lang}){
 if(/<!DOCTYPE|<!ENTITY/i.test(xml))throw Error('Unsupported feed')
 const doc=new XMLParser({ignoreAttributes:false,parseTagValue:false,processEntities:false}).parse(xml)
 const channel=doc.rss?.channel??doc.feed
 if(!channel)throw Error('Invalid news feed')
 const rows=[]
 const now=Date.now()
 for(const item of list(channel.item??channel.entry)){
  const date=valueOf(item?.pubDate??item?.published??item?.['dc:date']??item?.updated)
  const publishedAt=Date.parse(date)
  if(!/\d{4}/.test(date)||!Number.isFinite(publishedAt)||publishedAt>now)continue
  const link=list(item.link).find(l=>!l?.['@_rel']||l['@_rel']==='alternate')
  const raw=(link?.['@_href']??valueOf(link)).replaceAll('&amp;','&').trim()
  const url=URL.parse(raw)
  if(!url||url.protocol!=='https:'||url.username||url.password||raw.length>2048)continue
  const title=plain(item.title)
  const lead=plain(item.description??item.summary)
  // NASA's HTML begins with unrelated promotional cards. Its RSS description is clean.
  const body=(source==='NASA'&&lead)||plain(item['content:encoded']??item.content)||lead
  if(!title||!body||body===title)continue
  const imageUrl=articleImage(item,url)
  rows.push({source,topic,lang,title,url:url.href,summary:excerpt(lead||body,160),body:excerpt(body,1200),publishedAt,...(imageUrl&&{imageUrl})})
 }
 rows.sort((a,b)=>b.publishedAt-a.publishedAt)
 const seen=new Set()
 return rows.filter(row=>!seen.has(row.url)&&seen.add(row.url)).slice(0,10)
}

export async function fetchSource(source,{fetch=globalThis.fetch}={}){
 const response=await fetch(source.url,{redirect:'error',signal:AbortSignal.timeout(7000),
  headers:{'User-Agent':'MutualWorldWindow/1.0 (https://mutualtown.cn/; RSS reader)'}})
 if(!response.ok||Number(response.headers.get('content-length'))>maxBytes){
  await response.body?.cancel()
  throw Error('News feed unavailable')
 }
 const chunks=[]
 let size=0
 for await(const chunk of response.body){
  size+=chunk.byteLength
  if(size>maxBytes)throw Error('News feed too large')
  chunks.push(chunk)
 }
 return parseFeed(Buffer.concat(chunks).toString('utf8'),source)
}
