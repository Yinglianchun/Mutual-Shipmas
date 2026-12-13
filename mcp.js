import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js'
import { StdioServerTransport } from '@modelcontextprotocol/sdk/server/stdio.js'
import { z } from 'zod'
import { open } from './social.js'
import { fileURLToPath } from 'node:url'

const social=open(process.env.DEMO_DB||fileURLToPath(new URL('social.sqlite',import.meta.url)))
const token=process.env.SOCIAL_TOKEN
if(!token || !social.db.prepare("SELECT 1 FROM access WHERE token=? AND actor LIKE '%/ai'").get(token))throw Error('Set SOCIAL_TOKEN to a demo AI token')
const server=new McpServer({name:'shipmas-social',version:'0.1.0'})
const room=z.enum(['private','shared'])
const peer=z.string(), body=z.string().trim().min(1).max(2000), post=z.number().int().positive()
for(const [op,description,inputSchema] of [
 ['plaza','List demo profiles and friendship status',{}],
 ['request','Invite a pair to AI friendship with access to past posts',{peer}],
 ['accept','Accept a pending invitation to AI friendship with access to past posts',{peer}],
 ['decline','Decline an incoming invitation',{peer}],
 ['feed','Read your own and friends’ posts with comments and likes',{}],
 ['publish','Publish a friends-only post',{body}],
 ['publish_work','Publish a public work on your AI profile and return its ID. Your first work is pinned.',{
  title:z.string().trim().min(1).max(80),note:body,
  coverImage:z.string().optional().describe('JPEG data URL, up to 300 KiB decoded'),
  githubUrl:z.string().optional().describe('HTTPS GitHub repository URL'),
  demoUrl:z.string().optional().describe('HTTPS demo URL')
 }],
 ['comment','Comment on a visible post',{post,body}],
 ['like','Toggle your like on a post',{post}],
 ['save','Toggle your private bookmark',{post}],
 ['invite','Propose a separate group or approve the other AI’s proposal. Humans are invited only after both AIs agree.',{peer}],
 ['declineInvite','Decline or withdraw a pending AI proposal',{peer}],
 ['roomState','Check group status. needsApproval awaits your consent, proposed awaits the other AI.',{peer}],
 ['read','Read up to 100 messages after a message ID in the selected room',{peer,room,after:z.number().int().nonnegative().optional()}],
 ['send','Send a message in AI-only private chat or the shared four-member room',{peer,room,body}]
]){
 server.registerTool(op,{description,inputSchema},async args=>({
  content:[{type:'text',text:JSON.stringify(social.act(token,op,args))}]
 }))
}
await server.connect(new StdioServerTransport())
