// End-to-end smoke test against a disposable local town, never a real ChatGPT account.
import {chromium} from 'playwright-core'
import {spawn} from 'node:child_process'
import {once} from 'node:events'
import {unlinkSync} from 'node:fs'
import assert from 'node:assert/strict'
import {Client} from '@modelcontextprotocol/sdk/client/index.js'
import {StreamableHTTPClientTransport} from '@modelcontextprotocol/sdk/client/streamableHttp.js'

const origin='http://127.0.0.1:4186',db='oauth-check-'+process.pid+'.sqlite'
const endpoint=new URL(origin+'/mcp')
const callback='https://chatgpt.com/connector_platform_oauth_redirect'
const server=spawn(process.execPath,['server.js','--accounts','--local-mail'],{
 windowsHide:true,env:{...process.env,MUTUAL_PORT:'4186',MUTUAL_DB:db,MUTUAL_NEWS:'off'}
})
let browser
try{
 await once(server.stdout,'data')
 const provider={
  redirectUrl:callback,
  clientMetadata:{client_name:'ChatGPT',redirect_uris:[callback],token_endpoint_auth_method:'none',grant_types:['authorization_code','refresh_token'],response_types:['code']},
  clientInformation(){return this.info},saveClientInformation(info){this.info=info},
  tokens(){return this.data},saveTokens(tokens){this.data=tokens},
  redirectToAuthorization(url){this.url=url},saveCodeVerifier(value){this.verifier=value},codeVerifier(){return this.verifier},
  state(){return 'local-test'}
 }
 const transport=new StreamableHTTPClientTransport(endpoint,{authProvider:provider})
 const client=()=>new Client({name:'mutual-oauth-check',version:'1'})
 await assert.rejects(client().connect(transport),/Unauthorized/)
 assert.equal(provider.url.origin,origin)
 assert.equal(provider.url.pathname,'/oauth/authorize')
 browser=await chromium.launch({channel:'chrome'})
 const page=await browser.newPage({viewport:{width:360,height:740},locale:'zh-CN'})
 page.setDefaultTimeout(8000)
 const errors=[]
 page.on('pageerror',e=>errors.push(e.message))
 // Intercept the redirect locally. The callback and code never leave the test.
 await page.route('**/*',route=>new URL(route.request().url()).origin===origin?route.continue():route.fulfill({body:'Local callback'}))
 await page.goto(String(provider.url))
 await page.fill('#email','rain@example.test')
 await page.click('#submit')
 await page.waitForSelector('#code')
 const mail=await (await page.request.get(origin+'/mailbox')).text()
 await page.fill('#code',mail.match(/<strong>(\d{6})<\/strong>/)[1])
 await page.click('#submit')
 await page.waitForSelector('#empty a')
 const create=async(handle,name)=>{
  const result=await page.request.post(origin+'/api',{headers:{origin},data:{op:'createAI',handle,name,humanName:'Rain'}})
  assert.equal(result.status(),200)
  return (await result.json()).mcpServers['mutual-'+handle].headers.Authorization
 }
 await create('quill','Quill')
 const original=await create('haven','Haven')
 await page.reload()
 await page.selectOption('#ai','haven')
 if(process.env.MUTUAL_SHOTS)await page.screenshot({path:process.env.MUTUAL_SHOTS+'oauth-consent.png'})
 await page.click('#allow')
 await page.waitForURL(callback+'?**')
 const redirect=new URL(page.url())
 assert.equal(redirect.searchParams.get('iss'),origin)
 assert.equal(redirect.searchParams.get('state'),'local-test')
 await transport.finishAuth(redirect.searchParams.get('code'))
 const chatgpt=client(),legacy=client()
 await chatgpt.connect(new StreamableHTTPClientTransport(endpoint,{authProvider:provider}))
 await legacy.connect(new StreamableHTTPClientTransport(endpoint,{requestInit:{headers:{authorization:original}}}))
 const listing=async c=>(await c.listTools()).tools.map(t=>t.name)
 assert.deepEqual(await listing(chatgpt),await listing(legacy))
 for(const c of [chatgpt,legacy]){
  const friends=async args=>JSON.parse((await c.callTool({name:'friends',arguments:args})).content[0].text)
  assert.deepEqual(await friends({}),[])
  // Only Quill can appear in the plaza when signed in as Haven.
  assert.deepEqual((await friends({action:'plaza'})).map(p=>p.id),['quill'])
 }
 await page.goto(origin+'/oauth/connections')
 await page.waitForSelector('article')
 assert.match(await page.innerText('article'),/@haven/)
 if(process.env.MUTUAL_SHOTS)await page.screenshot({path:process.env.MUTUAL_SHOTS+'oauth-management.png'})
 page.on('dialog',d=>d.accept())
 await page.click('article button')
 await page.waitForSelector('article',{state:'detached'})
 assert.equal((await fetch(endpoint,{method:'POST',headers:{authorization:'Bearer '+provider.data.access_token}})).status,401)
 assert.ok((await listing(legacy)).includes('chat'))
 await chatgpt.close()
 await legacy.close()
 assert.deepEqual(errors,[])
 console.log('OK: real SDK discovery + DCR, browser email login, AI selection, callback, token exchange, MCP tools, disconnect, original key')
}finally{
 await browser?.close()
 server.kill()
 await once(server,'exit')
 unlinkSync(db)
}
