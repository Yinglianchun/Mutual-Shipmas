import {randomUUID} from 'node:crypto'

const day=24*60*60*1000
const fields="id,'web' AS topic,title,url,source,summary"
const jobFields='id,actor,query,lang,provider,startedAt'

export function discoveryStore(db){
 db.exec(`
  CREATE TABLE IF NOT EXISTS worldOnline(
    id INTEGER PRIMARY KEY AUTOINCREMENT,actor TEXT NOT NULL,query TEXT NOT NULL,lang TEXT NOT NULL,
    provider TEXT NOT NULL,startedAt INTEGER NOT NULL,checkedAt INTEGER NOT NULL DEFAULT 0,
    error INTEGER NOT NULL DEFAULT 0,pending INTEGER NOT NULL DEFAULT 1,UNIQUE(actor,query));
  CREATE INDEX IF NOT EXISTS worldDue ON worldOnline(startedAt);
  CREATE TABLE IF NOT EXISTS worldWeb(
    id TEXT PRIMARY KEY,actor TEXT NOT NULL,query TEXT,title TEXT NOT NULL,url TEXT NOT NULL,
    source TEXT NOT NULL,summary TEXT NOT NULL,body TEXT NOT NULL);
  CREATE INDEX IF NOT EXISTS worldWebOwner ON worldWeb(actor,query);
 `)
 const one=(s,...p)=>db.prepare(s).get(...p)
 const all=(s,...p)=>db.prepare(s).all(...p)
 const run=(s,...p)=>db.prepare(s).run(...p)
 function transaction(fn){
  db.exec('BEGIN IMMEDIATE')
  try{
   const result=fn()
   db.exec('COMMIT')
   return result
  }catch(e){db.exec('ROLLBACK');throw e}
 }
 // Only a personal read retains a snapshot after a refresh or revocation.
 function retire(actor,query){
  run(`DELETE FROM worldWeb WHERE actor=? AND query=? AND NOT EXISTS
       (SELECT 1 FROM worldHistory WHERE actor=worldWeb.actor AND articleId=worldWeb.id)`,actor,query)
  run('UPDATE worldWeb SET query=NULL WHERE actor=? AND query=?',actor,query)
 }
 function revoke(actor,query){
  const removed=run('DELETE FROM worldOnline WHERE actor=? AND query=?',actor,query).changes
  if(removed)retire(actor,query)
  return !!removed
 }
 return {
  enable(actor,query,lang,provider){
   if(!actor.endsWith('/human')||!['zh','en'].includes(lang)||!['wikipedia','tavily'].includes(provider))throw Error('Forbidden')
   return transaction(()=>{
    const prefs=one('SELECT directions FROM worldInterests WHERE actor=?',actor)
    if(!prefs||!JSON.parse(prefs.directions).includes(query))throw Error('Forbidden')
    return one(`INSERT OR REPLACE INTO worldOnline(actor,query,lang,provider,startedAt)
                VALUES(?,?,?,?,?) RETURNING ${jobFields}`,actor,query,lang,provider,Date.now())
   })
  },
  disable(actor,query){return transaction(()=>revoke(actor,query))},
  saveInterests(actor,directions,save){
   return transaction(()=>{
    save()
    for(const {query} of all('SELECT query FROM worldOnline WHERE actor=?',actor)){
     if(!directions.includes(query))revoke(actor,query)
    }
   })
  },
  due(now=Date.now()){
   return one(`UPDATE worldOnline SET startedAt=?,pending=1 WHERE id=(
               SELECT id FROM worldOnline WHERE startedAt<=? ORDER BY startedAt,id LIMIT 1)
               RETURNING ${jobFields}`,now,now-day)??null
  },
  finish({id,actor,query,startedAt},articles,error=false){
   return transaction(()=>{
    const result=run(`UPDATE worldOnline SET checkedAt=?,error=?,pending=0
                      WHERE id=? AND actor=? AND query=? AND startedAt=? AND pending=1`,
                      Date.now(),Number(error),id,actor,query,startedAt)
    if(!result.changes)return false
    if(error)return true
    retire(actor,query)
    for(const {title,url,source,summary,body} of articles.slice(0,4)){
     const link=URL.parse(url)
     if(link?.protocol!=='https:'||link.username||link.password)continue
     const previous=one(`SELECT id FROM worldWeb WHERE actor=? AND query IS NULL AND url=? AND body=? LIMIT 1`,actor,url,body)
     if(previous)run('UPDATE worldWeb SET query=? WHERE id=?',query,previous.id)
     else run('INSERT INTO worldWeb VALUES(?,?,?,?,?,?,?,?)','web-'+randomUUID(),actor,query,title,url,source,summary,body)
    }
    return true
   })
  },
  read(actor,id){return one(`SELECT ${fields},body FROM worldWeb WHERE actor=? AND id=?`,actor,id)},
  metadata(actor,id){return one(`SELECT ${fields} FROM worldWeb WHERE actor=? AND id=?`,actor,id)},
  state(actor,seen){
   const online=all(`SELECT query,lang,provider,checkedAt,error,
     (SELECT count(*) FROM worldWeb w WHERE w.actor=o.actor AND w.query=o.query) AS count
     FROM worldOnline o WHERE actor=? ORDER BY id`,actor).map(row=>({...row,error:!!row.error}))
   const archive=all(`SELECT ${fields} FROM worldWeb WHERE actor=? AND query IS NULL`,actor)
   const unique=new Map()
   for(const item of all(`SELECT ${fields} FROM worldWeb WHERE actor=? AND query IS NOT NULL ORDER BY rowid`,actor)){
    if(!unique.has(item.url))unique.set(item.url,item)
    else if(seen.has(item.id))archive.push(item)
   }
   return {online,discoveries:[...unique.values()],archive}
  }
 }
}
