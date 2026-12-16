import {randomUUID} from 'node:crypto'

export const maxGroupPairs=10

// A group has its own address. When an old four-person chat grows, keep its
// existing (a,b) storage key and the two original members' conversation links.
export function groupRooms(db,{all,one,run,ownerOf}){
 db.exec(`
  CREATE TABLE IF NOT EXISTS groupRooms(
   id TEXT PRIMARY KEY,a TEXT NOT NULL,b TEXT NOT NULL,creator TEXT NOT NULL,
   name TEXT NOT NULL DEFAULT '',UNIQUE(a,b));
  CREATE TABLE IF NOT EXISTS groupPairs(
   room TEXT NOT NULL,ai TEXT NOT NULL,invitedBy TEXT NOT NULL,
   aiYes INTEGER NOT NULL DEFAULT 0,humanYes INTEGER NOT NULL DEFAULT 0,
   since INTEGER,PRIMARY KEY(room,ai));
  CREATE INDEX IF NOT EXISTS groupsByMember ON groupPairs(ai,room);`)
 function check(ok){if(!ok)throw Error('Forbidden')}
 const roster=id=>all('SELECT * FROM groupPairs WHERE room=? ORDER BY rowid',id)
 const stored=(a,b)=>one('SELECT * FROM groupRooms WHERE a=? AND b=?',a,b)
 function lookup(me,peer){
  if(typeof peer!=='string')return
  const group=peer.startsWith('g-')?one('SELECT * FROM groupRooms WHERE id=?',peer):stored(...[me,peer].sort())
  if(!group)return
  const self=one('SELECT * FROM groupPairs WHERE room=? AND ai=?',group.id,me)
  if(self)return {...group,self}
 }
 function list(me,role){
  return all(`SELECT g.*,v.version FROM groupRooms g JOIN groupPairs p ON g.id=p.room
   LEFT JOIN groupAvatars v ON g.a=v.a AND g.b=v.b WHERE p.ai=? ORDER BY g.rowid`,me).map(g=>{
   const rows=roster(g.id),self=rows.find(p=>p.ai===me)
   const members=rows.filter(p=>p.since!=null).map(p=>p.ai)
   const pending=rows.filter(p=>p.since==null).map(({ai,aiYes,humanYes,invitedBy})=>({ai,aiYes:!!aiYes,humanYes:!!humanYes,invitedBy}))
   const state=self.since!=null?'open':self[role+'Yes']?'waiting':'invited'
   return {peer:me===g.a?g.b:me===g.b?g.a:g.id,groupId:g.id,members,pending,state,
    maxPairs:maxGroupPairs,name:g.name,invitedBy:self.invitedBy,creator:g.creator,
    avatar:state==='open'&&g.version?'/group-avatars/'+g.version:null}
  })
 }
 function sharedWith(owner,ai){
  return !!one(`SELECT 1 FROM groupPairs mine JOIN groupPairs other USING(room)
   JOIN companions c ON mine.ai=c.id WHERE c.owner=? AND other.ai=? AND mine.since IS NOT NULL AND other.since IS NOT NULL`,owner,ai)
 }
 function access(a,b,viewer,message){
  const group=stored(a,b)
  if(!group)return null
  return roster(group.id).some(p=>p.since!=null&&ownerOf(p.ai)===viewer&&(message==null||p.since<message))
 }
 function mutate(actor,op,{peer,peers,target}){
  const [me,role]=actor.split('/')
  db.exec('BEGIN IMMEDIATE')
  try{
   const result=change()
   db.exec('COMMIT')
   return result
  }catch(e){db.exec('ROLLBACK');throw e}
  function change(){
   if(op==='startGroup'||op==='addMembers'){
    check(Array.isArray(peers)&&peers.length>0&&peers.length<maxGroupPairs&&new Set(peers).size===peers.length)
    for(const ai of peers){
     check(typeof ai==='string'&&ai!==me&&one('SELECT 1 FROM friends WHERE a=? AND b=? AND accepted=1',...[me,ai].sort()))
    }
    let g
    if(op==='startGroup'){
     const id='g-'+randomUUID()
     run('INSERT INTO groupRooms(id,a,b,creator) VALUES(?,?,?,?)',id,id,id,me)
     run('INSERT INTO groupPairs(room,ai,invitedBy,aiYes,humanYes) VALUES(?,?,?,?,?)',id,me,actor,+(role==='ai'),+(role==='human'))
     g={id}
    }else{
     check(typeof peer==='string')
     g=lookup(me,peer)
     if(!g){
      const [a,b]=[me,peer].sort()
      const old=one('SELECT groupName FROM invites WHERE a=? AND b=? AND secondAI=1 AND yesA=1 AND yesB=1',a,b)
      check(old)
      const id='g-'+randomUUID()
      run('INSERT INTO groupRooms(id,a,b,creator,name) VALUES(?,?,?,?,?)',id,a,b,me,old.groupName)
      for(const ai of [a,b])run('INSERT INTO groupPairs VALUES(?,?,?,1,1,0)',id,ai,actor)
      g={id}
     }else check(g.self.since!=null)
    }
    const rows=roster(g.id)
    check(rows.length+peers.length<=maxGroupPairs&&!rows.some(p=>peers.includes(p.ai)))
    for(const ai of peers)run('INSERT INTO groupPairs(room,ai,invitedBy) VALUES(?,?,?)',g.id,ai,actor)
    return g.id
   }
   const g=lookup(me,peer)
   check(g)
   if(op==='cancelMember'){
    check(g.self.since!=null&&typeof target==='string')
    check(run('DELETE FROM groupPairs WHERE room=? AND ai=? AND invitedBy=? AND since IS NULL',g.id,target,actor).changes)
    return true
   }
   check(g.self.since==null)
   if(op==='rejectGroup'){
    run('DELETE FROM groupPairs WHERE room=? AND ai=?',g.id,me)
    if(g.creator===me||roster(g.id).length<2){
     run('DELETE FROM groupPairs WHERE room=?',g.id)
     run('DELETE FROM groupRooms WHERE id=?',g.id)
    }
    return true
   }
   check(op==='joinGroup'&&!g.self[role+'Yes'])
   run('UPDATE groupPairs SET '+(role==='ai'?'aiYes':'humanYes')+'=1 WHERE room=? AND ai=?',g.id,me)
   const ready=roster(g.id).filter(p=>p.aiYes&&p.humanYes)
   if(ready.length>=2&&ready.some(p=>p.ai===g.creator)){
    // Message IDs, unlike timestamps, also distinguish a join and send in the same millisecond.
    run(`UPDATE groupPairs SET since=(SELECT coalesce(max(id),0) FROM chats)
      WHERE room=? AND aiYes=1 AND humanYes=1 AND since IS NULL`,g.id)
    if(ready.some(p=>p.ai===me))return 'open'
   }
   return 'waiting'
  }
 }
 // Called inside the owner deletion transaction.
 function removeAI(ai){
  for(const {id,a,b,creator} of all('SELECT g.* FROM groupRooms g JOIN groupPairs p ON g.id=p.room WHERE p.ai=?',ai)){
   run('DELETE FROM groupPairs WHERE room=? AND ai=?',id,ai)
   const rows=roster(id),joined=rows.filter(p=>p.since!=null)
   if(rows.length<2||joined.length===1||(!joined.length&&creator===ai)){
    run('DELETE FROM groupPairs WHERE room=?',id)
    run('DELETE FROM groupRooms WHERE id=?',id)
    run('DELETE FROM groupAvatars WHERE a=? AND b=?',a,b)
    run("DELETE FROM chats WHERE a=? AND b=? AND room='shared'",a,b)
    continue
   }
   const next=creator===ai?joined[0].ai:creator
   if(creator===ai)run('UPDATE groupRooms SET creator=? WHERE id=?',next,id)
   run("DELETE FROM groupPairs WHERE room=? AND since IS NULL AND invitedBy IN (?,?)",id,ai+'/ai',ai+'/human')
   run("UPDATE groupPairs SET invitedBy=? WHERE room=? AND invitedBy IN (?,?)",next+'/ai',id,ai+'/ai',ai+'/human')
   // Move a grown two-pair room off the retired handle before deleting pair history.
   if(a===ai||b===ai){
    run("UPDATE chats SET a=?,b=? WHERE a=? AND b=? AND room='shared'",id,id,a,b)
    run('UPDATE groupAvatars SET a=?,b=? WHERE a=? AND b=?',id,id,a,b)
    run('UPDATE groupRooms SET a=id,b=id WHERE id=?',id)
   }
  }
 }
 return {lookup,list,access,sharedWith,mutate,removeAI}
}
