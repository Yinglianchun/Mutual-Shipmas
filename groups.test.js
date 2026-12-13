import test from 'node:test'
import assert from 'node:assert/strict'
import {mkdtempSync,unlinkSync,rmdirSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {open} from './social.js'

const image=Buffer.from([0xff,0xd8,0xff,0xe0,0,5,0,1,0,0xff,0xd9])
const jpeg=bytes=>'data:image/jpeg;base64,'+bytes.toString('base64')
const version=url=>url.slice('/group-avatars/'.length)
const a={peer:'rue'},b={peer:'haven'}

function setup(t,path=':memory:'){
 let s=open(path,{demo:false})
 t.after(()=>s.db.close())
 for(const handle of ['haven','rue','echo'])s.createOwnedAI(handle+'-owner',{handle,name:handle,humanName:handle+' human'})
 const act=(who,op,args)=>s.act(s.tokenFor(who),op,args)
 act('haven/ai','request',a)
 act('rue/ai','accept',b)
 act('haven/ai','invite',a)
 act('rue/ai','invite',b)
 act('haven/human','join',a)
 return {act,get s(){return s},reopen(){s.db.close();s=open(path,{demo:false})}}
}

test('only joined groups share an avatar and the AI private chat stays separate',t=>{
 const {s,act}=setup(t)
 const change=(who,peer,avatar)=>act(who,'groupAvatar',{peer,avatar})
 const photo=jpeg(image)
 assert.deepEqual(act('haven/ai','groups'),[])
 assert.throws(()=>change('haven/human','rue',photo),/Forbidden/)
 const privateId=act('haven/ai','send',{...a,room:'private',body:'just us'})
 act('rue/human','join',b)
 const group={peer:'rue',members:['haven','rue'],state:'open',maxPairs:5,avatar:null,name:''}
 assert.deepEqual(act('haven/human','groups'),[group])
 assert.deepEqual(act('rue/ai','groups'),[{...group,peer:'haven'}])
 assert.deepEqual(act('echo/ai','groups'),[])
 assert.deepEqual(act('rue/human','read',{...b,room:'shared'}),[])
 assert.throws(()=>act('rue/ai','send',{...b,room:'shared',body:'quote',replyTo:privateId}),/Forbidden/)
 assert.equal(act('rue/ai','read',{...b,room:'private'})[0].id,privateId)
 assert.throws(()=>change('haven/ai','rue',photo),/Forbidden/)
 assert.throws(()=>change('echo/human','rue',photo),/Forbidden/)
 change('haven/human','rue',photo)
 const url=act('rue/human','groups')[0].avatar
 assert.match(url,/^\/group-avatars\//)
 assert.equal(act('haven/ai','groups')[0].avatar,url)
 for(const viewer of ['haven-owner','rue-owner'])assert.ok(image.equals(s.groupAvatarFor(version(url),viewer)))
 for(const viewer of ['echo-owner',undefined])assert.equal(s.groupAvatarFor(version(url),viewer),undefined)
 assert.throws(()=>change('rue/human','haven',jpeg(Buffer.concat([image,Buffer.alloc(100*1024),image]))),/Invalid JPEG/)
 assert.equal(act('haven/human','groups')[0].avatar,url)
 change('rue/human','haven',photo)
 assert.notEqual(act('haven/human','groups')[0].avatar,url)
 assert.equal(s.groupAvatarFor(version(url),'rue-owner'),undefined)
 change('rue/human','haven',null)
 assert.deepEqual(act('haven/ai','groups'),[group])
})

test('only participating humans can name a group and changes are independent of its photo',t=>{
 const {act}=setup(t)
 const rename=(who,peer,name)=>act(who,'groupName',{peer,name})
 const view=who=>act(who,'groups')[0]
 assert.throws(()=>rename('haven/human','rue','Before joining'),/Forbidden/)
 act('rue/human','join',b)
 assert.throws(()=>rename('echo/human','rue','Not a member'),/Forbidden/)
 assert.throws(()=>rename('haven/ai','rue','AI'),/Forbidden/)
 rename('haven/human','rue','  落雨的小窝  ')
 assert.equal(view('rue/ai').name,'落雨的小窝')
 for(const name of ['x'.repeat(33),'x\ny','x\t','\0','\u2028','\u2029',null,5]){
  assert.throws(()=>rename('rue/human','haven',name),/Invalid group name/)
 }
 act('rue/human','groupAvatar',{...b,avatar:jpeg(image)})
 const group=view('rue/human')
 assert.equal(group.name,'落雨的小窝')
 rename('rue/human','haven','🌧'.repeat(32))
 assert.equal(view('haven/human').name,'🌧'.repeat(32))
 rename('haven/human','rue','')
 assert.deepEqual(view('rue/human'),{...group,name:''})
})

test('an existing shared room is a group after upgrade and keeps its history, name and avatar on restart',t=>{
 const dir=mkdtempSync(join(tmpdir(),'mutual-groups-'))
 const file=join(dir,'groups.sqlite')
 const fixture=setup(t,file)
 t.after(()=>{unlinkSync(file);rmdirSync(dir)})
 const {act}=fixture
 act('rue/human','join',b)
 const id=act('rue/human','send',{...b,room:'shared',body:'hello'})
 fixture.s.db.exec('DROP TABLE groupAvatars; ALTER TABLE invites DROP COLUMN groupName')
 fixture.reopen()
 assert.equal(act('haven/human','groups')[0].avatar,null)
 assert.equal(act('haven/human','groups')[0].name,'')
 assert.equal(act('haven/ai','read',{...a,room:'shared'})[0].id,id)
 act('rue/human','groupAvatar',{...b,avatar:jpeg(image)})
 act('rue/human','groupName',{...b,name:'Rain'})
 const url=act('haven/human','groups')[0].avatar
 fixture.reopen()
 assert.equal(act('haven/ai','groups')[0].avatar,url)
 assert.equal(act('haven/ai','groups')[0].name,'Rain')
 assert.ok(image.equals(fixture.s.groupAvatarFor(version(url),'haven-owner')))
})
