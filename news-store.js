import {randomUUID} from 'node:crypto'
import {sources,fetchSource} from './news-sources.js'

// Guests read the same public catalogue, without copying accounts or reader state.
const catalogues=new WeakMap()
export const week=7*86400000

// Only the server fetches public channels. Readers share one refresh and
// continue to see the last successful edition during subsequent requests.
export function openNews(db,feeds=sources,fetchOne=fetchSource){
 saveNews(db,[])
 let pending=null,next=0
 const cached=()=>db.prepare('SELECT 1 FROM worldNews WHERE publishedAt>? LIMIT 1').get(Date.now()-week)
 async function refresh(){
  const results=await Promise.allSettled(feeds.map(s=>fetchOne(s)))
  if(!db.isOpen)return
  const items=results.flatMap(r=>r.status==='fulfilled'?r.value:[])
  saveNews(db,items)
  next=Date.now()+(items.length?30*60000:60000)
 }
 return async function prepareNews(){
  if(Date.now()<next)return
  pending??=refresh().catch(()=>{next=Date.now()+60000;console.warn('News refresh failed')}).finally(()=>{pending=null})
  if(!cached())await pending
 }
}
export function usePublicNews(guest,db){
 catalogues.set(guest,db)
}

export function saveNews(db,items){
 db.exec('CREATE TABLE IF NOT EXISTS worldNews(id TEXT PRIMARY KEY,url TEXT NOT NULL UNIQUE,topic TEXT NOT NULL,source TEXT NOT NULL,lang TEXT NOT NULL,title TEXT NOT NULL,summary TEXT NOT NULL,body TEXT NOT NULL,publishedAt INTEGER NOT NULL,imageUrl TEXT);CREATE INDEX IF NOT EXISTS newsPublished ON worldNews(publishedAt)')
 if(!db.prepare('PRAGMA table_info(worldNews)').all().some(c=>c.name==='imageUrl'))db.exec('ALTER TABLE worldNews ADD COLUMN imageUrl TEXT')
 catalogues.set(db,db)
 const now=Date.now()
 const insert=db.prepare(`INSERT OR IGNORE INTO worldNews(id,url,topic,source,lang,title,summary,body,publishedAt,imageUrl) VALUES(?,?,?,?,?,?,?,?,?,?)
  ON CONFLICT(url) DO UPDATE SET imageUrl=excluded.imageUrl WHERE worldNews.imageUrl IS NULL AND excluded.imageUrl IS NOT NULL`)
 db.exec('BEGIN IMMEDIATE')
 try{
  for(const a of items){
   if(!(a.publishedAt>now-week&&a.publishedAt<=now))continue
   insert.run(a.id??'news-'+randomUUID(),a.url,a.topic,a.source,a.lang??'en',a.title,a.summary,a.body,a.publishedAt,a.imageUrl||null)
  }
  // Keep reads and sealed gifts. Temporary guest stores expire after 30 minutes.
  db.prepare(`DELETE FROM worldNews WHERE publishedAt<=?
    AND NOT EXISTS (SELECT 1 FROM worldHistory WHERE articleId=worldNews.id)
    AND NOT EXISTS (SELECT 1 FROM capsules WHERE articleId=worldNews.id)`).run(now-week-30*60000)
  db.exec('COMMIT')
 }catch(e){db.exec('ROLLBACK');throw e}
}

const fields='id,url,topic,source,lang,title,summary,publishedAt,imageUrl'
function optionalImage(row){
 if(row?.imageUrl===null)delete row.imageUrl
 return row
}
export function newsArticle(db,id,body=false){
 const source=catalogues.get(db)
 return optionalImage(source?.prepare('SELECT '+fields+(body?',body':'')+' FROM worldNews WHERE id=?').get(id))
}

export function currentNews(db,seen=[],archive=[]){
 const source=catalogues.get(db)
 if(!source)return undefined
 const items=source.prepare(`WITH publishers AS (
   SELECT *,row_number() OVER (PARTITION BY source ORDER BY publishedAt DESC) AS n FROM worldNews WHERE publishedAt>?
  ), sections AS (
   SELECT *,row_number() OVER (PARTITION BY topic,lang ORDER BY n,publishedAt DESC) AS r FROM publishers
  ) SELECT ${fields} FROM sections WHERE r<=6 ORDER BY publishedAt DESC`).all(Date.now()-week)
 const listed=new Set(items.map(a=>a.id))
 for(const id of seen){
  if(!id.startsWith('news-')||listed.has(id))continue
  const item=newsArticle(db,id)
  if(item)archive.push(item)
 }
 return items.map(optionalImage)
}
