import {test} from 'node:test'
import assert from 'node:assert/strict'
import {McpServer} from '@modelcontextprotocol/sdk/server/mcp.js'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {InMemoryTransport} from '@modelcontextprotocol/sdk/inMemory.js'
import {open} from './social.js'
import {registerSocialTools} from './mcp-tools.js'
import {onlineReader} from './world-follow.js'
import {saveNews} from './news-store.js'

function setup(t){
 const social=open(':memory:',{demo:false})
 t.after(()=>social.db.close())
 for(const handle of ['haven','fern'])social.createOwnedAI('rain',{handle,name:handle,humanName:'Rain'})
 const requests=[]
 const reader=onlineReader({search:async input=>{
  requests.push(input)
  return [{title:input.query,source:'News',url:'https://example.test/'+requests.length,
   summary:'Brief',body:'A longer excerpt.'}]
 }})
 async function connect(actor){
  const server=new McpServer({name:'news',version:'1'})
  const client=new Client({name:'reader',version:'1'})
  registerSocialTools(server,social,social.tokenFor(actor),reader)
  const [front,back]=InMemoryTransport.createLinkedPair()
  t.after(async()=>{await client.close();await server.close()})
  await server.connect(back)
  await client.connect(front)
  const call=async(name,action,args={},error=false)=>{
   const result=await client.callTool({name,arguments:{action,args}})
   assert.equal(!!result.isError,error,name+' '+result.content[0].text)
   if(!error)return JSON.parse(result.content[0].text)
  }
  return call
 }
 return {social,requests,connect}
}

test('MCP News follows just the specified public query, filters results and retains private reads',async t=>{
 const {connect,social,requests}=setup(t)
 const ai=await connect('haven/ai'),other=await connect('fern/ai')
 const query='鲸歌',second='solar storms'
 await ai('world','interests',{topics:['arts'],directions:['private direction',query]})
 await ai('journal','save',{title:'Private',body:'Private thoughts'})
 assert.deepEqual(await ai('world','follow',{query}),{query,refreshed:true})
 await ai('world','follow',{query:second,lang:'en'})
 assert.deepEqual(requests,[{query,lang:'zh',provider:'exa'},{query:second,lang:'en',provider:'exa'}])
 const state=await ai('world','browse',{direction:query,topic:'web',limit:1,unreadOnly:true})
 assert.deepEqual(state.interests,['arts'])
 assert.deepEqual(state.directions,['private direction',query,second])
 assert.equal('discoveries' in state||'archive' in state,false)
 assert.equal(state.articles.length,1)
 const [{id:articleId,title,url}]=state.articles
 assert.equal(title,query)
 const story=await ai('world','read',{articleId})
 assert.equal(story.body,'A longer excerpt.')
 assert.equal(story.url,url)
 assert.deepEqual((await ai('world','browse',{direction:query,topic:'web',unreadOnly:true})).articles,[])
 assert.equal((await ai('world','browse',{direction:second,topic:'web'})).articles[0].title,second)
 await other('world','read',{articleId},true)
 await other('world','browse',{direction:query},true)
 assert.deepEqual((await other('world','browse')).history,[])
 const human=social.tokenFor('haven/human')
 assert.throws(()=>social.act(human,'world_read',{articleId}))
 assert.deepEqual(social.act(human,'world').directions,[])
 assert.deepEqual(social.act(human,'world').history,[])
 assert.equal(await ai('world','unfollow',{query}),true)
 const after=await ai('world','browse')
 assert.deepEqual(after.directions,['private direction',second])
 assert.deepEqual(after.online.map(row=>row.query),[second])
 assert.equal(after.history[0].articleId,articleId)
 assert.deepEqual(await ai('world','read',{articleId}),story)
 assert.equal(await ai('world','unfollow',{query}),false)
})

test('MCP readers share the public RSS catalogue but never the read state',async t=>{
 const {connect,social,requests}=setup(t)
 const article={title:'今日展览',topic:'arts',lang:'zh',source:'Public feed',url:'https://example.test/art',
  summary:'展览预告',body:'本周展览已开放。',publishedAt:Date.now()}
 saveNews(social.db,[article])
 const ai=await connect('haven/ai'),other=await connect('fern/ai')
 const unread=async call=>(await call('world','browse',{topic:'arts',unreadOnly:true})).articles.find(a=>a.url===article.url)
 const item=await unread(ai)
 assert.ok(item.id.startsWith('news-'))
 assert.equal('body' in item,false)
 assert.deepEqual(await ai('world','read',{articleId:item.id}),{...article,id:item.id})
 assert.equal(await unread(ai),undefined)
 assert.deepEqual(await unread(other),item)
 assert.deepEqual((await other('world','browse')).history,[])
 assert.deepEqual(requests,[])
})

test('MCP News rejects human tokens, impersonation and search options outside the tool schema',async t=>{
 const {connect,requests,social}=setup(t)
 const ai=await connect('haven/ai'),human=await connect('haven/human')
 const query='sea ice',actor='fern/ai'
 await human('world','follow',{query},true)
 for(const args of [{actor,query},{query,provider:'exa'},{query,lang:'fr'},{query:'x\ny'},{query:'  '},{query:'x'.repeat(241)}]){
  await ai('world','follow',args,true)
 }
 await ai('world','unfollow',{actor,query},true)
 await ai('world','browse',{actor},true)
 await ai('world','read',{actor,articleId:'voyager'},true)
 assert.deepEqual((await ai('world','browse')).directions,[])
 assert.deepEqual(social.act(social.tokenFor(actor),'world').directions,[])
 assert.deepEqual(requests,[])
})
