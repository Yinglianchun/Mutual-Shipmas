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
    {pageid:1,index:1,title:'一',extract:'鸟'.repeat(300),url:'https://other.example/',thumbnail:{source:'https://upload.wikimedia.org/bird.jpg'}},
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
 assert.equal(request.url.searchParams.get('prop'),'extracts|pageimages')
 assert.equal(rows[0].imageUrl,'https://upload.wikimedia.org/bird.jpg')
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

test('Tavily needs a server key, accepts only public web links and never follows them',async t=>{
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
  return Response.json({images:['https://news.example/unrelated.jpg'],results:links.map(url=>({
   url,title:'Title',content:'A lead',image_url:url.endsWith('/1')?'https://news.example/whale.jpg':undefined
  }))})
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
 assert.equal(rows[1].imageUrl,'https://news.example/whale.jpg')
 await assert.rejects(searchArticles(input,mock({detail:'mock-only'})),{message:'Search unavailable'})
})

test.describe('Exa over MCP',()=>{
 test.beforeEach(t=>{
  const network=t.mock.method(globalThis,'fetch',async()=>{throw Error('Unexpected network access')})
  t.after(()=>assert.equal(network.mock.callCount(),0))
 })

 function transport(reply){
  const requests=[]
  const fetch=async(url,init)=>{
   const rpc=init.body?JSON.parse(init.body):null
   requests.push({url:String(url),headers:Object.fromEntries(new Headers(init.headers)),rpc})
   if(init.method==='GET')return new Response(null,{status:405})
   const envelope={jsonrpc:'2.0',id:rpc.id}
   if(rpc.method==='initialize')return Response.json({...envelope,result:{
    protocolVersion:rpc.params.protocolVersion,capabilities:{tools:{}},serverInfo:{name:'fixture',version:'1'}
   }})
   if(rpc.method==='notifications/initialized')return new Response(null,{status:202})
   if(rpc.method==='tools/call')return Response.json({...envelope,...reply})
   throw Error('Unexpected MCP method')
  }
  return {requests,fetch}
 }
 const input={provider:'exa',query:'  雨燕\n迁徙 ',lang:'zh',journal:'PRIVATE_NOTE',actor:'PRIVATE_USER',history:['PRIVATE_HISTORY']}
 const text=value=>({type:'text',text:value})

 test('only sends the chosen direction, removes duplicate sources and keeps attributed passages',async()=>{
  const passage='雨燕每年都会沿着固定路线迁徙，研究人员通过连续几年的跟踪记录比较了这些路线。'
  const fixture=transport({result:{content:[
   text('Title: 迁徙观察\r\nURL: https://birds.example/a\r\nPublished Date: 2025-01-01\r\nHighlights:\r\n'+passage+'\n'+passage),
   text('Title: 重复来源\nURL: https://birds.example/a\nText: '+passage),
   text('Title: 不安全链接\nURL: http://birds.example/unsafe\nText: '+passage),
   text('Title: 追踪记录\nURL: https://flight.example/b\nContent: '+passage)
  ]}})
  const rows=await searchArticles(input,{fetch:fixture.fetch})
  assert.deepEqual(rows.map(r=>r.url),['https://birds.example/a','https://flight.example/b'])
  assert.deepEqual(rows[0],{url:'https://birds.example/a',title:'迁徙观察',source:'birds.example',summary:passage,body:passage,publishedAt:Date.UTC(2025,0,1)})
  assert.ok(fixture.requests.every(r=>r.url==='https://mcp.exa.ai/mcp'))
  assert.doesNotMatch(JSON.stringify(fixture.requests),/PRIVATE_/)
  const calls=fixture.requests.map(r=>r.rpc).filter(Boolean)
  assert.deepEqual(calls.map(c=>c.method),['initialize','notifications/initialized','tools/call'])
  assert.equal(calls[2].params.name,'web_search_exa')
  const args=calls[2].params.arguments
  assert.deepEqual(Object.keys(args).sort(),['numResults','objective','query'])
  assert.equal(args.query,'雨燕 迁徙')
  assert.equal(args.numResults,4)
  assert.match(args.objective,/中文/)
 })

 test('images stay with their own Exa records and skip logos, icons and private addresses',async()=>{
  const passage='The new comic follows a family of migrating whales.'
  const {fetch}=transport({result:{content:[
   text('Title: A\nURL: https://example.com/a\nImage URL: https://cdn.example/a.jpg\nText: '+passage),
   text('Title: B\nURL: https://example.com/b\nText: ![logo](https://cdn.example/s.jpg)\n![panel](https://cdn.example/b.webp)\n'+passage),
   text('Title: C\nURL: https://example.com/c\nImage: https://cdn.example/favicon.ico\nText: ![](https://127.0.0.1/c.jpg)\n'+passage)
  ]}})
  const rows=await searchArticles(input,{fetch})
  assert.deepEqual(rows.map(r=>r.imageUrl),['https://cdn.example/a.jpg','https://cdn.example/b.webp',undefined])
  assert.ok(rows.every(r=>r.body===passage))
 })

 test('an explicit no-results reply is an empty list',async()=>{
  const {fetch}=transport({result:{content:[text('No search results found.')]}})
  assert.deepEqual(await searchArticles(input,{fetch}),[])
 })

 test('a site restriction dropped by Exa is a miss, even with unrelated web results',async()=>{
  const {fetch}=transport({result:{content:[text(
   'Note: No results matched the site restriction site:reddit.com in the query; these results come from a search with that restriction removed.\n\n'+
   'Title: Another site\nURL: https://other.example/post\nText: An unrelated article about watching the night sky.'
  )]}})
  assert.deepEqual(await searchArticles({...input,query:'site:reddit.com meteors'},{fetch}),[])
 })

 test('RPC failures, tool errors and malformed replies never expose private text',async()=>{
  const detail='SECRET_TOKEN 雨燕 迁徙'
  for(const reply of [
   {error:{code:-32603,message:detail}},
   {result:{isError:true,content:[text(detail)]}},
   {result:{content:[text(detail)]}}
  ]){
   const {fetch}=transport(reply)
   await assert.rejects(searchArticles(input,{fetch}),{message:'Search unavailable'})
  }
 })
})
