import {isIP} from 'node:net'

const userAgent='MutualWorldWindow/1.0 (https://mutualtown.cn/; reader-initiated article search)'
const clean=value=>typeof value==='string'
 ?value.toWellFormed().replace(/[\p{Cc}\p{Bidi_Control}\s]+/gu,' ').trim():''

function article(title,url,source,lead){
 const body=[...clean(lead)].slice(0,2000).join('')
 title=[...clean(title)].slice(0,300).join('')
 if(!title||!body)return null
 const chars=[...body]
 return {title,url,source,summary:chars.length>180?chars.slice(0,179).join('')+'…':body,body}
}

function webResult(row){
 const raw=row?.url
 if(typeof raw!=='string'||raw.length>2048||!/^https:\/\//i.test(raw)||/[\s\p{Cc}\p{Bidi_Control}\\]/u.test(raw))return null
 const link=URL.parse(raw)
 if(!link||link.username||link.password||link.port)return null
 const host=link.hostname.replace(/\.$/,'')
 if(isIP(host)||!host.includes('.')||/\.(localhost|local|internal)$/i.test(host))return null
 return article(row.title,link.href,host,row.content)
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
 const {fetch:fetcher=globalThis.fetch,timeoutMs=7000}=options
 let rows
 if(provider==='wikipedia'){
  const origin=`https://${lang}.wikipedia.org`
  const params=new URLSearchParams({
   action:'query',generator:'search',gsrsearch:query,gsrlimit:4,prop:'extracts',
   exintro:1,explaintext:1,exchars:1000,exlimit:4,format:'json',formatversion:2
  })
  const data=await request(fetcher,origin+'/w/api.php?'+params,{headers:{'User-Agent':userAgent}},timeoutMs)
  if(data?.error||!data?.batchcomplete&&!data?.query)throw Error('Search unavailable')
  const pages=data.query?.pages??[]
  if(!Array.isArray(pages))throw Error('Search unavailable')
  rows=pages.filter(p=>Number.isSafeInteger(p?.pageid)&&p.pageid>0)
   .sort((a,b)=>a.index-b.index)
   .map(p=>article(p.title,origin+'/?curid='+p.pageid,lang==='zh'?'维基百科':'Wikipedia',p.extract))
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
