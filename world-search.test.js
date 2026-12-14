import {test} from 'node:test'
import assert from 'node:assert/strict'
import {searchArticles} from './world-search.js'

const query='whale song'
const mock=data=>({fetch:async()=>Response.json(data)})

test('Wikipedia sends only the direction and fixed parameters, preserves rank and links by page ID',async()=>{
 let request
 const rows=await searchArticles({query:'  雨燕\n &x=1\u202e',lang:'zh',journal:'private'},{
  fetch:async(url,init)=>{
   request={url:new URL(url),init}
   return Response.json({query:{pages:[
    {pageid:8,index:2,title:'八',extract:'第一段\n 第二段'},
    {pageid:1,index:1,title:'一',extract:'鸟'.repeat(300),url:'https://other.example/'},
    {pageid:'1&x=1',title:'bad',extract:'bad'},{pageid:2,title:'empty'}
   ]}})
  }
 })
 assert.equal(request.url.origin,'https://zh.wikipedia.org')
 assert.equal(request.url.searchParams.get('gsrsearch'),'雨燕 &x=1')
 assert.equal(request.url.searchParams.has('x'),false)
 assert.ok(!request.url.href.includes('private'))
 assert.match(request.init.headers['User-Agent'],/MutualWorldWindow/)
 assert.equal(request.init.redirect,'error')
 assert.equal(rows.length,2)
 assert.equal(rows[0].url,'https://zh.wikipedia.org/?curid=1')
 assert.equal(rows[0].summary.length,180)
 assert.deepEqual(rows[1],{url:'https://zh.wikipedia.org/?curid=8',title:'八',body:'第一段 第二段',source:'维基百科',summary:'第一段 第二段'})
})

test('no hits differs from an upstream error, malformed JSON, oversized body or timeout',async()=>{
 assert.deepEqual(await searchArticles({query},mock({batchcomplete:true})),[])
 for(const fetch of [
  mock({error:{info:query}}).fetch, mock({}).fetch,
  async()=>new Response(query,{status:429}),async()=>new Response(query),
  async()=>Response.json({batchcomplete:true,extra:'鸟'.repeat(100000)}),
  async()=>{throw Error(query)},
  async(url,{signal})=>{await new Promise(resolve=>setTimeout(resolve,10));signal.throwIfAborted();return Response.json({batchcomplete:true})}
 ])await assert.rejects(searchArticles({query},{fetch,timeoutMs:1}),{message:'Search unavailable'})
})

test('invalid inputs never reach a provider',async()=>{
 let count=0
 for(const input of [{query:'\0'},{query:'a'.repeat(241)},{query,lang:'attacker.example'},{query,provider:'other'}]){
  await assert.rejects(searchArticles(input,{fetch:()=>count++}),/Invalid search/)
 }
 assert.equal(count,0)
})

test('Tavily is opt-in, accepts only public web links and never follows them',async t=>{
 const before=process.env.TAVILY_API_KEY
 t.after(()=>{
  if(before===undefined)delete process.env.TAVILY_API_KEY
  else process.env.TAVILY_API_KEY=before
 })
 delete process.env.TAVILY_API_KEY
 const input={query,provider:'tavily',journal:'private'}
 let requests=[]
 const fetch=async(url,init)=>{
  requests.push({url,init})
  const links=['javascript:alert(1)','http://bad.example','https://127.1','https://[::1]','https://a@b.example','https://localhost','file:///x',
   ...Array.from({length:5},(_,i)=>'https://news.example/'+i)]
  return Response.json({results:links.map(url=>({url,title:'Title',content:'A lead'}))})
 }
 await assert.rejects(searchArticles(input,{fetch}),/not configured/)
 assert.equal(requests.length,0)
 process.env.TAVILY_API_KEY='mock-only'
 const rows=await searchArticles(input,{fetch})
 assert.equal(requests.length,1)
 const [{url,init}]=requests
 assert.equal(url,'https://api.tavily.com/search')
 assert.equal(init.headers.Authorization,'Bearer mock-only')
 assert.equal(init.redirect,'error')
 assert.deepEqual(JSON.parse(init.body),{query,search_depth:'basic',max_results:4})
 assert.equal(rows.length,4)
 assert.deepEqual(rows[0],{title:'Title',source:'news.example',summary:'A lead',body:'A lead',url:'https://news.example/0'})
 await assert.rejects(searchArticles(input,mock({detail:'mock-only'})),{message:'Search unavailable'})
})
