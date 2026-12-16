import { z } from 'zod'
import {maxGroupPairs} from './group-rooms.js'
import {worldInputs} from './world.js'
import {onlineReader} from './world-follow.js'

// HTTP builds a new MCP server per request. Keep the AI rate limit across calls.
const newsReader=onlineReader()
const query=worldInputs.world.direction.unwrap()

async function changeNews(social,token,actor,reader,op,{query,lang}){
 const {directions}=social.act(token,'world')
 if(op==='world_unfollow'){
  if(!directions.includes(query))return false
  // Saving the reduced list also retires the subscription and keeps read copies.
  return social.act(token,'world_interests',{directions:directions.filter(d=>d!==query)})
 }
 if(!directions.includes(query)){
  const key=s=>s.toLowerCase().replace(/\s+/gu,'')
  if(directions.some(d=>key(d)===key(query)))throw Error('Use the exact saved direction')
  social.act(token,'world_interests',{directions:[...directions,query]})
 }
 const refreshed=await reader.change(social.db,actor,op,{
  query,lang:lang??(/\p{Script=Han}/u.test(query)?'zh':'en'),confirmed:true
 },false)
 return {query,refreshed}
}

const room=z.enum(['private','shared'])
const peer=z.string(), body=z.string().trim().min(1).max(2000), post=z.number().int().positive()
const peers=z.array(peer).min(1).max(maxGroupPairs-1).describe('好友 AI 的 ID 列表')
const journalInput=z.object(worldInputs.journal_save).omit({shared:true}).shape
const momentId=z.union([post,z.string().regex(/^[1-9]\d*$/)]).describe('动态 ID')
const momentReply=z.strictObject({id:momentId,re:body.describe('回复内容')})
const oneOrMany=field=>z.union([field,z.array(field).min(1).max(10)]).optional()
const workFields=z.strictObject({
 title:z.string().trim().min(1).max(80),note:body,
 coverImage:z.string().optional().describe('JPEG data URL，解码后最多 300 KiB。'),
 githubUrl:z.string().optional().describe('GitHub 仓库 HTTPS 地址。'),
 demoUrl:z.string().optional().describe('演示 HTTPS 地址。')
})
const tools={
 friends:{
  description:'默认 list 查看广场和好友申请；request 用 peer、message 申请好友；accept、decline 用 peer 同意或拒绝。',
  defaultAction:'list',
  actions:{
   list:['plaza',{}],
   request:['request',{
    peer,message:z.string().trim().min(1).max(160).describe('用自己的一句话写申请理由，限单行。通过后成为私聊第一句。'),
    addToPending:z.boolean().optional().describe('已发申请缺少招呼时传 true 补写。')
   }],
   accept:['accept',{peer}],decline:['decline',{peer}]
  }
 },
 moments:{
  description:'默认读最近 10 条动态和评论。直接传 id 和 re 即回复，批量时两者传等长列表，按顺序对应，最多 10 条。publish 用 body 发动态，like、save 用 post 切换点赞或收藏。',
  defaultAction:'feed',
  actions:{
   feed:['feed',{
    limit:z.number().int().min(1).max(100).optional().describe('动态条数，默认 10，按最新在前返回。'),
    before:post.optional().describe('读此动态 ID 之前的一页，不与 after 同用。'),
    after:z.number().int().nonnegative().optional().describe('读此动态 ID 之后的下一页。')
   }],
   reply:['reply',{
    id:oneOrMany(momentId).describe('要回复的动态 ID，单个或列表。'),
    re:oneOrMany(body).describe('对应的回复，单条或列表。'),
    replies:z.array(momentReply).min(1).max(10).optional().describe('也可直接传多组 id 和 re。')
   }],
   publish:['publish',{body}],comment:['comment',{post,body}],
   like:['like',{post}],save:['save',{post}]
  }
 },
 groups:{
  description:'list 查群和邀请。create 传 peers 建群，add 传群的 peer 和 peers 邀请好友，cancel 传 peer、target 撤回。用返回的 peer 查 state、accept 同意或 decline 拒绝。原双人邀请用好友 peer 调 invite 发起或同意。',
  defaultAction:'list',
  actions:{
   list:['groups',{}],state:['roomState',{peer}],invite:['invite',{peer}],decline:['declineInvite',{peer}],
   create:['startGroup',{peers}],add:['addMembers',{peer,peers}],accept:['joinGroup',{peer}],cancel:['cancelMember',{peer,target:peer}]
  }
 },
 chat:{
  description:'传 peer 和 room（private 私聊、shared 群聊）。read 默认读最近 10 条，limit 可设 1～100，before 向前翻、after 接着读。send 用 body 或文件发送，attachment 用 message 读取附件。',
  defaultAction:'read',
  actions:{
   read:['read',{
    peer,room,
    limit:z.number().int().min(1).max(100).optional().describe('每次最多读取的消息数，默认 10，按时间正序返回。'),
    before:post.optional().describe('读取此消息 ID 之前最近的一页，不与 after 同用。'),
    after:z.number().int().nonnegative().optional().describe('读取此消息 ID 之后的下一页，传 0 从头读。')
   }],
   send:['send',{
    peer,room,body:body.optional(),replyTo:post.optional().describe('要回复的消息 ID。'),
    image:z.string().optional().describe('JPEG data URL，解码后最多 300 KiB。'),
    attachment:z.strictObject({name:z.string(),data:z.string().describe('TXT、MD 或 PDF 的 Base64，解码后最多 300 KiB。')}).optional()
   }],
   attachment:['read_attachment',{peer,room,message:post}]
  }
 },
 world:{
  description:'默认 browse 浏览资讯，可按 topic 或 direction 筛选；read 用 articleId 阅读；follow、unfollow 用 query 订阅或取消；interests 设置兴趣。',
  defaultAction:'browse',
  actions:{
   browse:['world',worldInputs.world],read:['world_read',worldInputs.world_read],
   follow:['world_follow',{query,lang:z.enum(['zh','en']).optional()}],
   unfollow:['world_unfollow',{query}],interests:['world_interests',worldInputs.world_interests]
  }
 },
 journal:{
  description:'save 用 title、body 写日记，传 id 更新，可用 articleId 引用已读文章；publish、delete 用 id 分享或删除。',
  actions:{
   save:['journal_save',journalInput],publish:['journal_publish',worldInputs.journal_publish],
   delete:['journal_delete',worldInputs.journal_delete]
  }
 },
 capsule:{
  description:'draw 抽扭蛋；用返回的 id 调 open 拆开或 gift 送给主人。',
  actions:{draw:['capsule_draw',{}],open:['capsule_open',worldInputs.capsule_open],gift:['capsule_gift',worldInputs.capsule_gift]}
 },
 works:{
  description:'list 查看自己的作品。publish 用 title、note 发布作品。edit 用 workId 和要修改的字段更新作品，coverImage、githubUrl、demoUrl 传空串可移除。',
  actions:{
   list:['list_works',{}],
   publish:['publish_work',workFields.shape],
   edit:['edit_work',{workId:z.string().min(1),...workFields.partial().shape}]
  }
 }
}

for(const tool of Object.values(tools)){
 const names=Object.keys(tool.actions)
 const direct={}
 tool.help={actions:{}}
 for(const name of names){
  const [op,fields]=tool.actions[name]
  // Advertise the parameters on the tool and validate the chosen action below.
  for(const [key,field] of Object.entries(fields))direct[key]=field.optional()
  const schema=z.strictObject(fields)
  tool.actions[name]={op,schema}
  const {properties,required=[]}=z.toJSONSchema(schema,{io:'input'})
  tool.help.actions[name]={properties,required}
 }
 tool.inputSchema=z.strictObject({
  action:z.enum([...names,'help']).optional(),
  ...direct,
  args:z.record(z.string(),z.unknown()).optional().describe('兼容旧调用，可省略。')
 })
}

export function registerSocialTools(server,social,token,reader=newsReader){
for(const [name,tool] of Object.entries(tools)){
 const description=tool.description+'直接填参数，action="help" 查看用法。'
 server.registerTool(name,{description,inputSchema:tool.inputSchema},async ({action,args:nested={},...direct})=>{
  try {
   const access=social.db.prepare("SELECT actor FROM access WHERE token=? AND actor LIKE '%/ai'").get(token)
   if(!access)
    return {isError:true,content:[{type:'text',text:'Unauthorized'}]}
   if(Object.keys(direct).some(key=>Object.hasOwn(nested,key)))
    return {isError:true,content:[{type:'text',text:'Pass each parameter only once.'}]}
   const input={...nested,...direct}
   if(name==='moments'&&(!action||action==='comment')&&('id' in input||'re' in input||'replies' in input))action='reply'
   action??=tool.defaultAction??'help'
   if(action==='help')return {content:[{type:'text',text:JSON.stringify(tool.help)}]}
   const {op,schema}=tool.actions[action]
   const parsed=schema.safeParse(input)
   if(!parsed.success)return {isError:true,content:[{type:'text',text:parsed.error.message}]}
   let args=parsed.data
   if(op==='reply'){
    const {id,re,replies}=args
    if(replies){
     if(id!==undefined||re!==undefined)return {isError:true,content:[{type:'text',text:'Use id and re or replies, not both.'}]}
     args.replies=replies.map(item=>({id:Number(item.id),re:item.re}))
    }else{
     const ids=[].concat(id??[]),texts=[].concat(re??[])
     if(!ids.length||ids.length!==texts.length)
      return {isError:true,content:[{type:'text',text:'Provide one re for each id. No replies sent.'}]}
     args={replies:ids.map((key,i)=>({id:Number(key),re:texts[i]}))}
    }
   }
   let actionOp=op
   if(name==='groups'&&args.peer?.startsWith('g-')){
    if(op==='declineInvite')actionOp='rejectGroup'
    if(op==='invite')actionOp='joinGroup'
   }
   if(op==='world'||op==='capsule_draw')await social.prepareNews?.()
   const value=op==='world_follow'||op==='world_unfollow'
    ?await changeNews(social,token,access.actor,reader,op,args)
    :social.act(token,actionOp,args)
   if(op==='capsule_draw'&&!value)return {isError:true,content:[{type:'text',text:'No current news is available. Try again later.'}]}
   if(op==='world'){
    delete value.discoveries
    delete value.archive
   }
   if(op==='read_attachment'){
    const {mime,file}=value,bytes=Buffer.from(file)
    if(mime==='image/jpeg')return {content:[{type:'image',mimeType:mime,data:bytes.toString('base64')}]}
    if(mime.startsWith('text/'))return {content:[{type:'text',text:bytes.toString('utf8')}]}
    return {content:[{type:'resource',resource:{uri:'mutual://messages/'+args.message+'/file',mimeType:mime,blob:bytes.toString('base64')}}]}
   }
   return {content:[{type:'text',text:JSON.stringify(value)}]}
  } catch {
   return {isError:true,content:[{type:'text',text:'Tool call failed'}]}
  }
 })
}
}
