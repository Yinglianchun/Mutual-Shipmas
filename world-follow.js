import {z} from 'zod'
import {discoveryStore} from './world-discovery.js'
import {searchArticles} from './world-search.js'

const query=z.string().trim().min(1)
const follow=z.strictObject({query,lang:z.enum(['en','zh']),provider:z.enum(['exa','wikipedia','tavily']),confirmed:z.literal(true)})
const unfollow=z.strictObject({query})

// A guest has its own short-lived SQLite database. Never key these stores by
// the display handle "guest", which is the same in every guest session.
export function onlineReader({search=searchArticles,tavily=!!process.env.TAVILY_API_KEY?.trim()}={}){
 const stores=new WeakMap()
 function store(db){
  if(!stores.has(db))stores.set(db,discoveryStore(db))
  return stores.get(db)
 }
 const providers=guest=>tavily&&!guest?['exa','wikipedia','tavily']:['exa','wikipedia']
 // Recycling guest sessions must not bypass the limit or exhaust a reader's allowance.
 const requests=new Map()
 let resetAt=0
 async function run(db,job){
  const {query,lang,provider}=job
  try{
   if(!providers(false).includes(provider))throw Error('Unavailable')
   const items=await search({query,lang,provider})
   return db.isOpen&&store(db).finish(job,items)
  }catch{
   if(db.isOpen)store(db).finish(job,[],true)
   return false
  }
 }
 return {
  providers,
  // Looking up a photo must not record a read or change the feed order.
  articleForImage(db,actor,id){return store(db).read(actor,id)},
  async change(db,actor,op,args,guest){
   if(op==='world_unfollow')return store(db).disable(actor,unfollow.parse(args).query)
   const {query,lang,provider}=follow.parse(args)
   if(!providers(guest).includes(provider))throw Error('Forbidden')
   if(Date.now()>=resetAt){resetAt=Date.now()+60000;requests.clear()}
   const key=guest?'anonymous':actor
   const used=requests.get(key)??0
   if(used>=45)throw Error('rate_limited')
   const job=store(db).enable(actor,query,lang,provider)
   requests.set(key,used+1)
   return run(db,job)
  },
  async tick(db,now){
   const job=store(db).due(now)
   if(job)await run(db,job)
  }
 }
}
