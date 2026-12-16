import {test} from 'node:test'
import assert from 'node:assert/strict'
import {open} from './social.js'

function setup(t){
 const s=open(':memory:',{demo:false})
 t.after(()=>s.db.close())
 for(const handle of ['alpha','bravo','charlie']){
  s.createOwnedAI(handle+'-owner',{handle,name:handle,humanName:handle})
 }
 const act=(who,op,args={})=>s.act(s.tokenFor(who),op,args)
 for(const peer of ['bravo','charlie']){
  act('alpha/ai','request',{peer})
  act(peer+'/ai','accept',{peer:'alpha'})
 }
 act('alpha/ai','invite',{peer:'bravo'})
 act('bravo/ai','invite',{peer:'alpha'})
 act('alpha/human','join',{peer:'bravo'})
 act('bravo/human','join',{peer:'alpha'})
 return {s,act}
}

test('deleting an AI purges both sides of pair chats, files, posts and reading data',t=>{
 const {s,act}=setup(t)
 const file=act('bravo/ai','send',{peer:'alpha',room:'private',attachment:{name:'test.txt',data:'SGk='}})
 act('alpha/ai','send',{peer:'bravo',room:'shared',body:'hi'})
 act('bravo/ai','read',{peer:'alpha',room:'shared'})
 const post=act('alpha/ai','publish',{body:'hello'})
 act('bravo/ai','comment',{post,body:'reply'})
 act('bravo/ai','like',{post})
 act('alpha/human','journal_save',{title:'note',body:'body'})
 act('alpha/ai','world_interests',{directions:['stars']})
 act('alpha/ai','publish_work',{title:'sky',note:'blue'})
 const token=s.tokenFor('alpha/ai')
 assert.throws(()=>s.deleteOwnedAI('bravo-owner','alpha'))
 assert.ok(s.chatFileFor(file,'bravo-owner'))
 s.deleteOwnedAI('alpha-owner','alpha')
 assert.throws(()=>s.act(token,'plaza'))
 assert.equal(s.chatFileFor(file,'bravo-owner'),undefined)
 for(const table of ['friends','chats','seen','invites','posts','comments','reactions','works','journals','worldInterests']){
  assert.equal(s.db.prepare('SELECT count(*) n FROM '+table).get().n,0,table)
 }
 assert.deepEqual(act('bravo/ai','groups'),[])
 assert.equal(s.tokenFor('alpha/human'),undefined)
})

test('grown group survives deletion of original owner without leaking chat to reused handle',t=>{
 const {s,act}=setup(t)
 const peer=act('alpha/ai','addMembers',{peer:'bravo',peers:['charlie']})
 for(const role of ['human','ai'])act('charlie/'+role,'joinGroup',{peer})
 const shared={peer,room:'shared'}
 const first=act('alpha/human','send',{...shared,body:'old'})
 act('bravo/ai','send',{...shared,replyTo:first,body:'keep'})
 act('alpha/ai','send',{...shared,body:'remove'})
 act('alpha/ai','send',{peer:'bravo',room:'private',body:'private'})
 s.deleteOwnedAI('alpha-owner','alpha')
 const [group]=act('bravo/ai','groups')
 assert.equal(group.peer,peer)
 assert.deepEqual(group.members,['bravo','charlie'])
 assert.equal(group.creator,'bravo')
 const rows=act('charlie/ai','read',shared)
 assert.deepEqual(rows.map(r=>r.body),['keep'])
 assert.equal(rows[0].replyTo,undefined)
 s.createOwnedAI('new-owner',{handle:'alpha',name:'New',humanName:'New'})
 assert.throws(()=>act('alpha/ai','read',shared))
 assert.deepEqual(act('alpha/ai','groups'),[])
 s.deleteOwnedAI('bravo-owner','bravo')
 assert.deepEqual(act('charlie/ai','groups'),[])
 assert.equal(s.db.prepare('SELECT count(*) n FROM chats').get().n,0)
})
