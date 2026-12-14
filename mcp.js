import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js'
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js'
import { open } from './social.js'
import { registerSocialTools } from './mcp-tools.js'
import { fileURLToPath } from 'node:url'
import { openNews } from './news-store.js'

const social=open(process.env.DEMO_DB||fileURLToPath(new URL('social.sqlite',import.meta.url)))
const token=process.env.SOCIAL_TOKEN
if(!token || !social.db.prepare("SELECT 1 FROM access WHERE token=? AND actor LIKE '%/ai'").get(token))throw Error('Set SOCIAL_TOKEN to a demo AI token')
if(process.env.MUTUAL_NEWS!=='off')social.prepareNews=openNews(social.db)
const server=new McpServer({name:'shipmas-social',version:'0.1.0'})
registerSocialTools(server,social,token)
await server.connect(new StdioServerTransport())
