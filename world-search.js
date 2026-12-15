import {isIP} from 'node:net'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {StreamableHTTPClientTransport} from '@modelcontextprotocol/sdk/client/streamableHttp.js'

const userAgent='MutualWorldWindow/1.0 (https://mutualtown.cn/; reader-initiated article search)'
const clean=value=>typeof value==='string'
 ?value.toWellFormed().replace(/[\p{Cc}\p{Bidi_Control}\s]+/gu,' ').trim():''

function article(title,url,source,lead,imageUrl){
 const body=[...clean(lead)].slice(0,2000).join('')
 title=[...clean(title)].slice(0,300).join('')
 if(!title||!body)return null
 const chars=[...body]
 return {title,url,source,summary:chars.length>180?chars.slice(0,179).join('')+'…':body,body,...(imageUrl&&{imageUrl})}
}

function webLink(raw){
 if(typeof raw!=='string'||raw.length>2048||!/^https:\/\//i.test(raw)||/[\s\p{Cc}\p{Bidi_Control}\\]/u.test(raw))return null
 const link=URL.parse(raw)
 if(!link||link.username||link.password||link.port)return null
 const host=link.hostname.replace(/\.$/,'')
 if(isIP(host)||!host.includes('.')||/\.(localhost|local|internal)$/i.test(host))return null
 return link
}

function cover(raw,alt=''){
 const link=webLink(raw)
 if(!link||/\.(svg|ico)$/i.test(link.pathname)||/(?:^|[\W_])(?:favicon|icon|logo|avatar|sprite|pixel|spacer|emoji|banner|advert|ads?)(?:[\W_]|$)|头像|图标|广告/i.test(alt+' '+link.pathname))return
 return link.href
}

function webResult(row){
 const link=webLink(row?.url)
 if(!link)return null
 return article(row.title,link.href,link.hostname.replace(/\.$/,''),row.content,cover(row.imageUrl??row.image_url??row.image))
}

// Exa's hosted MCP returns plain text records. Keep the cited passages,
// not the engine's headers, repeated titles, menus or Markdown images.
function exaRows(content){
 const rows=new Map()
 const text=content.filter(c=>c.type==='text').map(c=>c.text).join('\n').replaceAll('\r','')
 // Exa can silently broaden an empty site search to unrelated domains.
 if(/^Note: No results matched the site restriction\b/i.test(text.trimStart()))return []
 const records=text.split(/(?=^Title: [^\n]+\nURL: )/m)
 for(const record of records){
  const match=record.match(/^Title: ([^\n]+)\nURL: ([^\n]+)\n(?:[^\n]*\n){0,6}?(?:Highlights|Text|Content):[ \t]*([\s\S]*)$/)
  if(!match)continue
  const [,title,url,excerpt]=match
  const lines=excerpt.split('\n')
   .map(line=>clean(line.replace(/!\[[^\]]*\]\([^)]+\)/g,'').replace(/\[([^\]]+)\]\([^)]+\)/g,'$1').replace(/^[#>*\s]+/,'').replaceAll('**','')))
   .filter(line=>line.length>=15&&!line.startsWith(title)&&!/^https?:|^\||^\[?\.{3}/i.test(line))
  const paragraphs=lines.filter(line=>line.length>=30&&/[。？！.!?]/u.test(line))
  const body=[...new Set(paragraphs.length?paragraphs:lines)]
  const header=record.slice(0,record.length-excerpt.length)
  let imageUrl=cover(header.match(/^Image(?: URL)?:[ \t]*(\S+)/im)?.[1])
  if(!imageUrl){
   for(const [,alt,src] of excerpt.matchAll(/!\[([^\]\n]*)\]\((https:\/\/[^\s)]+)(?: "[^"]*")?\)/gi)){
    imageUrl=cover(src,alt)
    if(imageUrl)break
   }
  }
  const row=webResult({title,url,content:body.join(' … '),imageUrl})
  const stamp=Date.parse(record.match(/\nPublished(?: Date)?: ([^\n]+)/)?.[1]??'')
  if(row&&Number.isFinite(stamp)&&stamp<=Date.now())row.publishedAt=stamp
  if(row&&!rows.has(row.url))rows.set(row.url,row)
 }
 if(!rows.size&&!/^(?:no (?:search )?results|no relevant results)/i.test(text.trim())&&!text.includes('Title: '))throw Error('Search unavailable')
 return [...rows.values()]
}

async function exaSearch(query,lang,fetcher,timeoutMs){
 const client=new Client({name:'mutual-news',version:'1'})
 const deadline=AbortSignal.timeout(timeoutMs)
 const transport=new StreamableHTTPClientTransport(new URL('https://mcp.exa.ai/mcp'),{
  fetch:(url,init)=>fetcher(url,{...init,redirect:'error',
   signal:init?.signal?AbortSignal.any([deadline,init.signal]):deadline})
 })
 try{
  await client.connect(transport)
  const objective=lang==='zh'
   ?'寻找与检索词直接相关的中文网页，优先最近七天发布的原始来源；如果没有近期结果，也可提供创作者、出版方发布的相关介绍，附上文章标题、网址和原文片段。排除盗版、无关的聚合页和广告。'
   :'Find relevant English articles, prioritizing original publications from the past seven days and using older sources only when needed. Include source URLs and relevant passages. Exclude ads, piracy and link aggregators.'
  const result=await client.callTool({name:'web_search_exa',arguments:{query,numResults:4,objective}},undefined,{signal:deadline})
  if(result.isError)throw Error()
  return exaRows(result.content)
 }catch{
  throw Error('Search unavailable')
 }finally{
  await client.close()
 }
}

async function request(fetcher,url,init,timeoutMs){
 try{
  const response=await fetcher(url,{...init,redirect:'error',signal:AbortSignal.timeout(timeoutMs)})
  if(!response.ok){
   await response.body?.cancel()
   throw Error()
  }
  let size=0
  const chunks=[]
  for await(const chunk of response.body){
   size+=chunk.byteLength
   if(size>256*1024)throw Error()
   chunks.push(chunk)
  }
  return JSON.parse(Buffer.concat(chunks).toString('utf8'))
 }catch{
  // Network errors may contain the query URL or authentication details.
  throw Error('Search unavailable')
 }
}

export async function searchArticles({query,lang='en',provider='wikipedia'},options={}){
 query=clean(query)
 if(!query||[...query].length>240||!['en','zh'].includes(lang))throw Error('Invalid search')
 const {fetch:fetcher=globalThis.fetch,timeoutMs=provider==='exa'?15000:7000}=options
 let rows
 if(provider==='exa'){
  rows=await exaSearch(query,lang,fetcher,timeoutMs)
 }else if(provider==='wikipedia'){
  const origin=`https://${lang}.wikipedia.org`
  const params=new URLSearchParams({
   action:'query',generator:'search',gsrsearch:query,gsrlimit:4,prop:'extracts|pageimages',piprop:'thumbnail',pithumbsize:640,pilimit:4,
   exintro:1,explaintext:1,exchars:1000,exlimit:4,format:'json',formatversion:2
  })
  const data=await request(fetcher,origin+'/w/api.php?'+params,{headers:{'User-Agent':userAgent}},timeoutMs)
  if(data?.error||!data?.batchcomplete&&!data?.query)throw Error('Search unavailable')
  const pages=data.query?.pages??[]
  if(!Array.isArray(pages))throw Error('Search unavailable')
  rows=pages.filter(p=>Number.isSafeInteger(p?.pageid)&&p.pageid>0)
   .sort((a,b)=>a.index-b.index)
   .map(p=>article(p.title,origin+'/?curid='+p.pageid,lang==='zh'?'维基百科':'Wikipedia',p.extract,cover(p.thumbnail?.source)))
 }else if(provider==='tavily'){
  const key=process.env.TAVILY_API_KEY?.trim()
  if(!key)throw Error('Tavily not configured')
  const data=await request(fetcher,'https://api.tavily.com/search',{
   method:'POST',headers:{Authorization:'Bearer '+key,'Content-Type':'application/json'},
   body:JSON.stringify({query,search_depth:'basic',max_results:4})
  },timeoutMs)
  if(!Array.isArray(data?.results))throw Error('Search unavailable')
  rows=data.results.map(webResult)
 }else throw Error('Invalid search provider')
 return rows.filter(Boolean).slice(0,4)
}
