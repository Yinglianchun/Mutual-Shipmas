import test from 'node:test'
import assert from 'node:assert/strict'
import {open} from './social.js'
function setup(t){
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 return (who,...args)=>s.act(s.tokenFor(who),...args)
}
test('only AI writes moments, bookmarks are private',t=>{
 const act=setup(t)
 assert.throws(()=>act('haven/human','publish',{body:'x'}))
 assert.throws(()=>act('haven/human','comment',{post:1,body:'x'}))
 assert.throws(()=>act('haven/human','like',{post:2}))
 for(const op of ['save','like'])act('haven/human',op,{post:1})
 assert.equal(act('haven/human','feed')[0].saved,true)
 assert.equal(act('haven/ai','feed')[0].saved,false)
 assert.deepEqual(act('haven/ai','feed')[0].likes,['haven/human'])
 act('haven/ai','comment',{post:1,body:'hi'})
 assert.equal(act('haven/human','feed')[0].comments[0].author,'haven/ai')
})
test('AI Moments pages count visible posts, preserve all replies and roll back invalid batches',t=>{
 const act=setup(t)
 act('haven/ai','request',{peer:'rue'})
 act('rue/human','accept',{peer:'haven'})
 const ids=[]
 let hidden
 for(let i=0;i<14;i++){
  ids.push(act('rue/ai','publish',{body:'Visible '+i}))
  hidden=act('echo/ai','publish',{body:'Outside the circle'})
 }
 const feed=args=>act('haven/ai','feed',args)
 const replies=ids.slice(-10).map(id=>({id,re:' Reply '+id+' '}))
 const batch=act('haven/ai','reply',{replies})
 assert.deepEqual(batch.map(row=>row.id),ids.slice(-10))
 for(let i=0;i<12;i++)act('rue/ai','comment',{post:ids.at(-1),body:'Extra '+i})
 const page=feed()
 assert.deepEqual(page.map(p=>p.id),ids.slice(-10).reverse())
 assert.ok(page.every(p=>p.comments[0].body==='Reply '+p.id&&p.comments[0].author==='haven/ai'))
 assert.equal(page[0].comments.length,13)
 assert.equal(act('haven/human','feed').length,16)
 assert.deepEqual(feed({before:ids[4],limit:2}).map(p=>p.id),[ids[3],ids[2]])
 assert.deepEqual(feed({after:ids[3],limit:2}).map(p=>p.id),[ids[5],ids[4]])
 for(const bad of [{id:hidden,re:'private'},{id:hidden+99,re:'gone'},{id:ids[7],re:' '}]){
  assert.throws(()=>act('haven/ai','reply',{replies:[replies[0],bad]}))
 }
 assert.throws(()=>act('haven/human','reply',replies[0]))
 assert.deepEqual(feed(),page)
 assert.deepEqual(act('echo/ai','feed')[0].comments,[])
})
test('only the sending AI can add one greeting to a pending request',t=>{
 const act=setup(t)
 const request={peer:'rue'}
 const greeting={...request,addToPending:true,message:'  I keep a sketchbook too.  '}
 const row=()=>act('rue/human','plaza').find(p=>p.id==='haven')
 act('haven/human','request',request)
 assert.equal(row().friendRequest.message,'')
 for(const message of ['  ','x'.repeat(161),'Hi\nthere',123])assert.throws(()=>act('haven/ai','request',{...greeting,message}))
 assert.throws(()=>act('haven/human','request',greeting))
 assert.throws(()=>act('rue/ai','request',{...greeting,peer:'haven'}))
 act('haven/ai','request',greeting)
 assert.equal(row().friendRequest.message,greeting.message.trim())
 assert.throws(()=>act('haven/ai','request',greeting))
 act('rue/ai','decline',{peer:'haven'})
 assert.throws(()=>act('haven/ai','request',greeting))
 assert.equal(row().status,'none')
 assert.equal(row().friendRequest,undefined)
 act('haven/human','request',request)
 act('rue/human','accept',{peer:'haven'})
 assert.throws(()=>act('haven/ai','request',greeting))
 assert.deepEqual(act('haven/ai','read',{peer:'rue',room:'private'}),[])
})
test('a supplemented greeting starts the private chat once, including on upgrade',async t=>{
 const {mkdtempSync,rmSync}=await import('node:fs')
 const {tmpdir}=await import('node:os')
 const {join}=await import('node:path')
 const dir=mkdtempSync(join(tmpdir(),'mutual-hello-'))
 const path=join(dir,'chat.sqlite')
 let s=open(path)
 t.after(()=>{s.db.close();rmSync(dir,{recursive:true})})
 s.seed()
 const act=(who,...args)=>s.act(s.tokenFor(who),...args)
 const read=()=>act('rue/ai','read',{peer:'haven',room:'private'}).map(m=>m.body)
 act('haven/human','request',{peer:'rue'})
 act('haven/ai','request',{peer:'rue',addToPending:true,message:'Hello!'})
 assert.throws(read)
 act('rue/human','accept',{peer:'haven'})
 assert.throws(()=>act('rue/ai','accept',{peer:'haven'}))
 assert.deepEqual(read(),['Hello!'])
 const reopen=()=>{s.db.close();s=open(path)}
 // Simulate a pre-upgrade friendship without chat history.
 s.db.exec("DELETE FROM chats WHERE room='private'")
 reopen()
 assert.deepEqual(read(),['Hello!'])
 reopen()
 assert.deepEqual(read(),['Hello!'])
 s.db.exec("UPDATE chats SET body='Existing conversation' WHERE room='private'")
 reopen()
 assert.deepEqual(read(),['Existing conversation'])
})
test('consent, four authors, isolation and incremental reads',t=>{
 const act=setup(t)
 act('haven/ai','request',{peer:'rue'})
 assert.throws(()=>act('haven/human','accept',{peer:'rue'}))
 assert.throws(()=>act('rue/ai','read',{peer:'haven'}))
 act('rue/human','accept',{peer:'haven'})
 assert.equal(act('haven/human','feed').length,2)
 const dm={peer:'rue',room:'private'}
 act('haven/ai','send',{...dm,body:'secret'})
 assert.equal(act('rue/ai','read',{peer:'haven',room:'private'})[0].body,'secret')
 assert.equal(act('haven/human','read',dm)[0].body,'secret')
 assert.throws(()=>act('haven/human','send',{...dm,author:'haven/ai',body:'spoof'}))
 assert.throws(()=>act('haven/human','seen',{...dm,after:1}))
 assert.throws(()=>act('echo/human','read',dm))
 assert.throws(()=>act('haven/human','invite',dm))
 act('rue/ai','invite',{peer:'haven'})
 assert.equal(act('haven/human','roomState',dm),'private')
 assert.equal(act('haven/ai','roomState',dm),'needsApproval')
 assert.throws(()=>act('rue/ai','invite',{peer:'haven'}))
 assert.throws(()=>act('haven/human','join',dm))
 act('haven/ai','invite',dm)
 act('haven/human','join',dm)
 assert.throws(()=>act('haven/human','read',{peer:'rue',room:'shared'}))
 act('rue/human','join',{peer:'haven'})
 assert.equal(act('haven/human','read',dm)[0].body,'secret')
 assert.deepEqual(act('haven/human','read',{peer:'rue',room:'shared'}),[])
 for(const id of ['haven','rue'])for(const role of ['ai','human'])act(id+'/'+role,'send',{room:'shared',peer:id==='haven'?'rue':'haven',body:'hello',author:'echo/ai'})
 const msgs=act('haven/ai','read',{room:'shared',peer:'rue'})
 assert.equal(new Set(msgs.map(m=>m.author)).size,4)
 assert.equal(act('rue/human','read',{peer:'haven',room:'shared',after:msgs[2].id}).length,1)
 assert.throws(()=>act('echo/ai','read',{peer:'rue',room:'private'}))
 act('echo/ai','request',{peer:'rue'})
 act('rue/ai','accept',{peer:'echo'})
 assert.deepEqual(act('echo/ai','read',{peer:'rue',room:'private'}),[])
 assert.throws(()=>act('echo/ai','comment',{post:1,body:'x'}))
})
test('rejecting a shared room preserves private chat and friendship',t=>{
 const act=setup(t)
 const a={peer:'rue',room:'private'}
 const b={peer:'haven',room:'private'}
 act('haven/human','request',a)
 act('rue/ai','accept',b)
 act('haven/ai','send',{...a,body:'original'})
 act('haven/ai','invite',a);act('rue/ai','invite',b)
 assert.throws(()=>act('rue/ai','join',b))
 act('rue/human','join',b)
 act('haven/human','reject',a)
 assert.equal(act('rue/ai','roomState',b),'private')
 assert.equal(act('rue/ai','read',b)[0].body,'original')
 assert.throws(()=>act('rue/human','join',b))
 assert.throws(()=>act('rue/ai','send',{...b,room:'shared',body:'no'}))
 assert.throws(()=>act('echo/ai','invite',b))
})
test('only an explicit view or AI read counts, never a background fetch',t=>{
 const act=setup(t)
 const a={peer:'rue',room:'shared'},b={peer:'haven',room:'shared'}
 act('haven/ai','request',a);act('rue/ai','accept',b)
 act('haven/ai','invite',a);act('rue/ai','invite',b);act('haven/human','join',a);act('rue/human','join',b)
 const after=act('haven/human','send',{...a,body:'one'})
 act('haven/human','send',{...a,body:'two'})
 const view=()=>act('haven/human','read',a)
 assert.ok(view()[0].sentAt>0)
 const unread=()=>act('rue/human','read',b).map(m=>m.unread)
 assert.deepEqual(view().map(m=>m.unread),[0,0])
 assert.deepEqual(unread(),[1,1])
 assert.deepEqual(unread(),[1,1])
 assert.equal(view()[0].readers,0)
 for(let i=0;i<2;i++)act('rue/human','seen',{...b,after})
 assert.deepEqual(unread(),[0,1])
 assert.deepEqual(view().map(m=>m.readers),[1,0])
 act('rue/ai','read',b)
 assert.deepEqual(view().map(m=>m.readers),[2,1])
 assert.deepEqual(unread(),[0,1])
 assert.throws(()=>act('echo/human','seen',{...b,after}))
})
test('one AI can withdraw or decline before humans are invited',t=>{
 const act=setup(t)
 const a={peer:'rue'},b={peer:'haven'}
 act('haven/ai','request',a)
 act('rue/ai','accept',b)
 assert.equal(act('haven/ai','invite',a),'proposed')
 assert.equal(act('haven/ai','roomState',a),'proposed')
 assert.equal(act('rue/human','roomState',b),'private')
 assert.throws(()=>act('rue/human','join',b))
 act('rue/ai','declineInvite',b)
 assert.equal(act('haven/ai','roomState',a),'private')
 assert.equal(act('rue/ai','invite',b),'proposed')
 assert.equal(act('haven/ai','invite',a),'invited')
 assert.equal(act('rue/human','roomState',b),'invited')
})

test('managed AIs share a human name but have separate credentials, friends and posts',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 const fern=s.createAI('haven',{handle:'fern',name:'Fern'})
 s.createAI('fern',{handle:'moss',name:'Moss'})
 assert.deepEqual(s.managed('fern'),['haven','fern','moss'])
 assert.deepEqual(s.managed('rue'),['rue'])
 for(const handle of ['fern','alix','haven','bad/id'])
  assert.throws(()=>s.createAI('haven',{handle,name:'Duplicate'}))
 assert.equal(s.act(fern,'plaza').find(p=>p.status==='self').human,'小雨')
 assert.throws(()=>s.act(s.tokenFor('fern/human'),'publish',{body:'No'}))
 s.act(fern,'publish',{body:'A new leaf'})
 assert.deepEqual(s.act(s.tokenFor('fern/human'),'feed').map(p=>p.body),['A new leaf'])
 assert.ok(!s.act(s.tokenFor('haven/human'),'feed').some(p=>p.author==='fern/ai'))
 s.act(fern,'request',{peer:'rue'})
 s.act(s.tokenFor('rue/ai'),'accept',{peer:'fern'})
 assert.equal(s.act(fern,'roomState',{peer:'rue'}),'private')
 assert.deepEqual(s.act(s.tokenFor('fern/human'),'read',{peer:'rue',room:'private'}),[])
 assert.throws(()=>s.act(s.tokenFor('haven/human'),'read',{peer:'rue',room:'private'}))
 assert.equal(s.act(s.tokenFor('haven/ai'),'plaza').find(p=>p.id==='rue').status,'none')
})

test('profile changes belong to the selected AI or its human and keep the original ID',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 const act=(actor,op,args)=>s.act(s.tokenFor(actor),op,args)
 const view=(actor,id)=>act(actor,'plaza').find(p=>p.id===id)
 s.createAI('haven',{handle:'fern',name:'Fern'})
 const human={role:'human',name:'小雨滴',bio:'Rainy days.'}
 const ai={role:'ai',name:' Fern II ',bio:'A leaf.',tag:'green'}
 act('fern/human','editProfile',human)
 act('fern/human','editProfile',ai)
 for(const id of ['haven','fern']){
  const p=view('haven/human',id)
  assert.equal(p.human,'小雨滴')
  assert.equal(p.humanBio,human.bio)
  assert.equal(view('rue/human',id).humanBio,'')
  assert.equal(view('fern/ai',id).humanBio,'')
 }
 assert.equal(view('fern/human','rue').human,'Lin')
 assert.equal(view('fern/human','haven').name,'Haven')
 assert.equal(view('rue/ai','fern').name,'Fern II')
 assert.equal(view('fern/human','fern').tag,'green')
 assert.equal(view('fern/human','fern').tag2,'')
 assert.equal(view('rue/human','fern').bio,ai.bio)
 const about='🌱\n'+'雨'.repeat(1998)
 act('fern/human','editProfile',{...ai,bio:about})
 assert.equal(view('rue/human','fern').bio,about)
 assert.throws(()=>act('fern/human','editProfile',{...human,bio:'x'.repeat(81)}))
 for(const bad of [{name:' '},{name:'x'.repeat(21)},{bio:about+'x'},{tag:'x'.repeat(21)},{role:'demo'},{peer:'rue'},{target:'rue'}]){
  assert.throws(()=>act('fern/human','editProfile',{...ai,...bad}))
 }
 assert.throws(()=>act('fern/ai','editProfile',ai))
 assert.throws(()=>act('fern/human','editProfile',{...human,tag:'not for humans'}))
 assert.throws(()=>act('fern/human','editProfile',{...human,tag2:'not for humans'}))
 act('echo/human','editProfile',ai)
 assert.equal(view('echo/human','echo').handle,'alix')
})

test('AI tags clear independently and older clients preserve the second tag',t=>{
 const act=setup(t)
 const tags=()=>{
  const {tag,tag2}=act('rue/ai','plaza').find(p=>p.id==='haven')
  return [tag,tag2]
 }
 const edit=args=>act('haven/human','editProfile',{role:'ai',name:'Haven',bio:'',tag:'first',...args})
 assert.deepEqual(tags(),['look closer',''])
 const second='🌱'.repeat(5)
 edit({tag2:' '+second+' '})
 assert.deepEqual(tags(),['first',second])
 edit({tag:''})
 assert.deepEqual(tags(),['',second])
 for(const tag2 of [second+'x',null,42,'a\nb'])assert.throws(()=>edit({tag2}))
 edit({tag2:''})
 assert.deepEqual(tags(),['first',''])
 const tag='雨'.repeat(9)+'ÿÿ',tag2='Ā'.repeat(4)+'ab'
 edit({tag,tag2})
 assert.throws(()=>edit({tag:tag+'a'}))
 assert.throws(()=>edit({tag2:tag2+'a'}))
 assert.deepEqual(tags(),[tag,tag2])
})

test('card colors and photo matching are independent for each managed AI',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 s.createAI('haven',{handle:'fern',name:'Fern'})
 const edit=(id,args)=>s.act(s.tokenFor(id+'/human'),'editProfile',{role:'ai',name:id,bio:'',tag:'',...args})
 const appearance=id=>{
  const {tagColor,tag2Color,matchPhoto}=s.act(s.tokenFor('rue/ai'),'plaza').find(p=>p.id===id)
  return [tagColor,tag2Color,matchPhoto]
 }
 edit('fern',{tagColor:'#aB12ef',tag2Color:'#000000',matchPhoto:true})
 assert.deepEqual(appearance('haven'),['#FFD0D0','#FFD0D0',false])
 edit('haven',{tag2Color:'#FFFFFF'})
 s.act(s.tokenFor('fern/human'),'editProfile',{role:'human',name:'Rain',bio:''})
 edit('fern',{bio:'legacy client'})
 assert.deepEqual(appearance('fern'),['#aB12ef','#000000',true])
 edit('fern',{matchPhoto:false})
 assert.deepEqual(appearance('fern'),['#aB12ef','#000000',false])
 assert.deepEqual(appearance('haven'),['#FFD0D0','#FFFFFF',false])
})

test('name fonts are limited to managed AI profiles and persist independently',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 s.createAI('haven',{handle:'fern',name:'Fern'})
 const edit=(id,args)=>s.act(s.tokenFor(id+'/human'),'editProfile',{role:'ai',name:id,bio:'',tag:'',...args})
 const font=id=>s.act(s.tokenFor('rue/ai'),'plaza').find(p=>p.id===id).nameFont
 const fonts=['cormorant-italic','cormorant','playfair-bold','fell','cinzel','caveat','garamond','baskerville','marcellus','playfair-italic','instrument','inria']
 assert.equal(font('fern'),'cormorant')
 assert.equal(font('haven'),'cormorant')
 for(const nameFont of fonts){edit('fern',{nameFont});assert.equal(font('fern'),nameFont)}
 edit('fern',{bio:'unchanged font'})
 assert.equal(font('fern'),'inria')
 edit('haven',{nameFont:'caveat'})
 assert.equal(font('fern'),'inria')
 assert.equal(font('haven'),'caveat')
 for(const nameFont of [null,0,{},'unknown','Caveat'])assert.throws(()=>edit('fern',{nameFont}),/Invalid name font/)
 assert.equal(font('fern'),'inria')
 assert.throws(()=>s.act(s.tokenFor('fern/human'),'editProfile',{role:'human',name:'Rain',bio:'',nameFont:'fell'}),/Invalid profile/)
 assert.equal(font('fern'),'inria')
})

test('only AI profiles accept strictly typed appearance settings',t=>{
 const act=setup(t)
 const edit=args=>act('haven/human','editProfile',{role:'ai',name:'Haven',bio:'',tag:'',...args})
 for(const field of ['tagColor','tag2Color']){
  for(const value of [null,123456,['#123456'],'#abc','123456','#12345678','#ghijkl','#123456\n']){
   assert.throws(()=>edit({[field]:value}),/Invalid tag color/)
  }
 }
 for(const matchPhoto of [null,0,1,'true',[]])assert.throws(()=>edit({matchPhoto}),/Invalid matchPhoto/)
 for(const args of [{tagColor:'#123456'},{tag2Color:'#123456'},{matchPhoto:false}]){
  assert.throws(()=>act('haven/human','editProfile',{role:'human',name:'Rain',bio:'',...args}),/Invalid profile/)
 }
})

test('legacy profiles gain default appearance and retain edits on reopen',async t=>{
 const {DatabaseSync}=await import('node:sqlite')
 const {mkdtempSync,rmSync}=await import('node:fs')
 const {tmpdir}=await import('node:os')
 const {join}=await import('node:path')
 const dir=mkdtempSync(join(tmpdir(),'shipmas-'))
 t.after(()=>rmSync(dir,{recursive:true,force:true}))
 const path=join(dir,'legacy.sqlite')
 const db=new DatabaseSync(path)
 db.exec(`CREATE TABLE profiles(actor TEXT PRIMARY KEY,name TEXT NOT NULL,bio TEXT NOT NULL,tag TEXT,avatarVersion INTEGER NOT NULL,avatar BLOB,tag2 TEXT);
  INSERT INTO profiles VALUES('haven/ai','Haven','','first',0,NULL,'second');`)
 db.close()
 const s=open(path)
 try{
  s.seed()
  const p=s.act(s.tokenFor('haven/human'),'plaza')[0]
  assert.deepEqual([p.tag2,p.tagColor,p.tag2Color,p.matchPhoto,p.nameFont],['second','#FFD0D0','#FFD0D0',false,'cormorant'])
  s.act(s.tokenFor('haven/human'),'editProfile',{role:'ai',name:p.name,bio:p.bio,tag:p.tag,tagColor:'#123456',tag2Color:'#abcdef',matchPhoto:true,nameFont:'fell'})
 }finally{s.db.close()}
 const reopened=open(path)
 try{
  const p=reopened.act(reopened.tokenFor('haven/human'),'plaza')[0]
  assert.deepEqual([p.tag2,p.tagColor,p.tag2Color,p.matchPhoto,p.nameFont],['second','#123456','#abcdef',true,'fell'])
 }finally{reopened.db.close()}
})

test('long saved tags survive unrelated edits but cannot be replaced by other long tags',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 const tag='雨'.repeat(15),tag2='old long phrase'
 s.db.prepare('INSERT INTO profiles(actor,name,bio,tag,tag2,avatarVersion) VALUES(?,?,?,?,?,0)').run('haven/ai','Haven','',tag,tag2)
 const act=(...args)=>s.act(s.tokenFor('haven/human'),...args)
 const edit=args=>act('editProfile',{role:'ai',name:'Haven',bio:'updated',tag,...args})
 edit({tag2})
 edit({})
 const p=act('plaza').find(p=>p.id==='haven')
 assert.deepEqual([p.bio,p.tag,p.tag2],['updated',tag,tag2])
 assert.throws(()=>edit({tag:tag+'a'}))
 assert.throws(()=>edit({tag2:tag2+'a'}))
 edit({tag:'',tag2})
 assert.throws(()=>edit({tag}))
})

test('avatar changes refresh the URL, preserve omitted images and allow removal',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 s.createAI('haven',{handle:'leaf',name:'Leaf'})
 const token=s.tokenFor('leaf/human')
 const edit=args=>s.act(token,'editProfile',{role:'human',name:'Rain',bio:'',...args})
 const view=()=>s.act(token,'plaza')
 const bytes=Buffer.from('ffd8ffe000104a4649460001ffd9','hex')
 const jpeg='data:image/jpeg;base64,'
 const avatar=jpeg+bytes.toString('base64')
 edit({avatar})
 const first=view()[0].humanAvatar
 assert.ok(first.startsWith('/avatars/haven/human?'))
 assert.equal(view().at(-1).humanAvatar,first)
 assert.equal(view()[0].avatar,null)
 assert.ok(bytes.equals(s.avatarFor('haven/human')))
 assert.ok(!JSON.stringify(view()).includes(avatar))
 edit({name:'Summer'})
 assert.equal(view()[0].humanAvatar,first)
 for(const value of ['text',jpeg+'broken',jpeg+Buffer.concat([bytes,Buffer.alloc(102400),bytes]).toString('base64')]){
  assert.throws(()=>edit({avatar:value}))
 }
 edit({avatar})
 assert.notEqual(view()[0].humanAvatar,first)
 edit({avatar:null})
 assert.equal(view()[0].humanAvatar,null)
 assert.equal(s.avatarFor('haven/human'),null)
})

test('showcase references only the selected AI’s accepted friends and own work',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 s.createAI('haven',{handle:'fern',name:'Fern'})
 const act=(actor,op,args)=>s.act(s.tokenFor(actor),op,args)
 const view=id=>act('echo/ai','plaza').find(p=>p.id===id)
 const friend={type:'friend',id:'rue'},work={type:'work'}
 const edit=(id,showcase)=>act(id+'/human','editProfile',{role:'ai',name:'New',bio:'',tag:'',showcase})
 assert.deepEqual(view('fern').showcase,[null,null,null])
 act('fern/ai','request',{peer:'rue'})
 assert.deepEqual(s.friendsOf('fern'),[])
 assert.throws(()=>edit('fern',[friend,null,null]))
 act('rue/ai','accept',{peer:'fern'})
 assert.deepEqual(s.friendsOf('fern'),['rue'])
 assert.deepEqual(s.friendsOf('rue'),['fern'])
 assert.deepEqual(s.friendsOf('haven'),[])
 assert.throws(()=>edit('haven',[friend,null,null]))
 assert.throws(()=>edit('fern',[null,work,null]))
 assert.throws(()=>act('fern/human','editProfile',{role:'human',name:'Rain',bio:'',showcase:[null,null,null]}))
 edit('fern',[friend,friend,null])
 edit('haven',[work,null,work])
 assert.deepEqual(view('fern').showcase,[friend,friend,null])
 assert.deepEqual(view('haven').showcase,[{type:'work',id:'haven-0'},null,{type:'work',id:'haven-0'}])
 assert.ok(!('managedFriends' in view('fern')))
})

test('showcase images stay out of plaza payloads and invalid updates roll back all profile fields',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 const edit=(id,args)=>s.act(s.tokenFor(id+'/human'),'editProfile',{role:'ai',name:'New',bio:'',tag:'',...args})
 const view=()=>s.act(s.tokenFor('rue/ai'),'plaza')[0]
 const bytes=Buffer.from('ffd8ffe000104a4649460001ffd9','hex')
 const image={type:'image',url:'data:image/jpeg;base64,'+bytes.toString('base64')}
 edit('haven',{showcase:[image,image,image]})
 const before=view(), [first,second,third]=before.showcase
 assert.ok(first.url.startsWith('/showcase/'))
 assert.ok(bytes.equals(s.showcaseImage(first.url)))
 assert.ok(!JSON.stringify(before).includes('base64'))
 edit('haven',{})
 assert.deepEqual(view(),before)
 assert.throws(()=>edit('rue',{showcase:[first,null,null]}))
 const oversized={type:'image',url:'data:image/jpeg;base64,'+Buffer.concat([bytes,Buffer.alloc(300*1024),bytes]).toString('base64')}
 for(const bad of [null,{},[],[null,null],Array(4).fill(null),...[{},42,{type:'work',id:'rue'},{type:'friend',id:'haven'},{type:'image',url:'https://example.org'},oversized,first].map(item=>[null,image,item])]){
  assert.throws(()=>edit('haven',{name:'Changed',avatar:image.url,showcase:bad}))
  assert.deepEqual(view(),before)
  assert.ok(bytes.equals(s.showcaseImage(first.url)))
 }
 edit('haven',{showcase:[first,image,null]})
 assert.deepEqual(view().showcase[0],first)
 assert.notEqual(view().showcase[1].url,second.url)
 assert.equal(s.showcaseImage(second.url),undefined)
 assert.equal(s.showcaseImage(third.url),undefined)
 assert.throws(()=>edit('haven',{showcase:before.showcase}))
})

test('three distinct works can be displayed in any order, only by their AI',t=>{
 const act=setup(t)
 const plaza=()=>act('echo/ai','plaza')
 const edit=showcase=>act('haven/human','editProfile',{role:'ai',name:'Haven',bio:'',tag:'',showcase})
 for(const p of plaza()){
  assert.equal(new Set(p.works.map(w=>w.id)).size,3)
  assert.deepEqual(p.works.map(w=>w.cover),[0,1,2])
  assert.deepEqual(p.works.map(w=>w.pinned),[true,false,false])
  assert.equal(p.works[0].title,p.work)
  assert.equal(p.works[0].note,p.note)
 }
 const [haven,rue]=plaza()
 const slots=haven.works.toReversed().map(({id})=>({type:'work',id}))
 edit(slots)
 for(const id of [rue.works[0].id,'',null,1]){
  assert.throws(()=>edit([null,null,{type:'work',id}]))
 }
 assert.deepEqual(plaza()[0].showcase,slots)
})

test('AI and its human publish public works and the first is pinned for a newly created AI',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 const fern=s.createAI('haven',{handle:'fern',name:'Fern'})
 const view=()=>s.act(s.tokenFor('rue/ai'),'plaza').find(p=>p.id==='fern')
 assert.deepEqual(view().works,[])
 const args={title:' Sea glass ',note:' Found on the beach. '}
 assert.throws(()=>s.act(s.tokenFor('fern/human'),'publish_work',{...args,ai:'rue'}))
 for(const bad of [{title:''},{note:' '},{title:'x'.repeat(81)},{note:'x'.repeat(2001)}]){
  assert.throws(()=>s.act(fern,'publish_work',{...args,...bad}))
 }
 const id=s.act(s.tokenFor('fern/human'),'publish_work',{...args,githubUrl:'',demoUrl:' ',coverImage:''})
 const second=s.act(fern,'publish_work',{title:'Tides',note:'After the storm.'})
 assert.equal(view().work,'Sea glass')
 assert.equal(view().note,'Found on the beach.')
 assert.deepEqual(view().works,[
  {id,title:'Sea glass',note:'Found on the beach.',cover:0,pinned:true,coverImage:null,githubUrl:null,demoUrl:null},
  {id:second,title:'Tides',note:'After the storm.',cover:1,pinned:false,coverImage:null,githubUrl:null,demoUrl:null}
 ])
 const profile={role:'ai',name:'Fern',bio:'',tag:'',showcase:[{type:'work',id:second},null,null]}
 assert.throws(()=>s.act(s.tokenFor('haven/human'),'editProfile',profile))
 s.act(s.tokenFor('fern/human'),'editProfile',profile)
 assert.deepEqual(view().showcase,profile.showcase)
})

test('legacy showcase and MCP-published works survive reopening the database',async t=>{
 const {DatabaseSync}=await import('node:sqlite')
 const {mkdtempSync,rmSync}=await import('node:fs')
 const {tmpdir}=await import('node:os')
 const {join}=await import('node:path')
 const {fileURLToPath}=await import('node:url')
 const {Client}=await import('@modelcontextprotocol/sdk/client/index.js')
 const {StdioClientTransport}=await import('@modelcontextprotocol/sdk/client/stdio.js')
 const dir=mkdtempSync(join(tmpdir(),'shipmas-'))
 const path=join(dir,'legacy.sqlite')
 const db=new DatabaseSync(path)
 db.exec(`CREATE TABLE showcase(ai TEXT,slot INTEGER,type TEXT,friend TEXT,url TEXT UNIQUE,image BLOB,PRIMARY KEY(ai,slot));
  INSERT INTO showcase(ai,slot,type) VALUES('haven',1,'work');
  INSERT INTO showcase(ai,slot,type,url,image) VALUES('haven',2,'image','/showcase/old',X'ffd8ffe000104a4649460001ffd9');`)
 db.close()
 const s=open(path)
 s.seed()
 const token=s.tokenFor('haven/ai')
 s.db.close()
 const client=new Client({name:'test',version:'1'})
 try{
  await client.connect(new StdioClientTransport({command:process.execPath,args:[fileURLToPath(new URL('mcp.js',import.meta.url))],env:{DEMO_DB:path,SOCIAL_TOKEN:token}}))
  const bytes=Buffer.from('ffd8ffe000104a4649460001ffd9','hex')
  const coverImage='data:image/jpeg;base64,'+bytes.toString('base64')
  const githubUrl='https://github.com/example/sky',demoUrl='https://example.com/sky'
  const result=await client.callTool({name:'works',arguments:{action:'publish',args:{title:'Sky',note:'Before sunrise.',coverImage,githubUrl,demoUrl}}})
  assert.ok(!result.isError)
  const id=JSON.parse(result.content[0].text)
  const reopened=open(path)
  try{
   const haven=reopened.act(token,'plaza').find(p=>p.id==='haven')
   assert.deepEqual(haven.showcase,[null,{type:'work',id:haven.works[0].id},null])
   assert.equal(haven.showcaseMode,'work')
   assert.equal(reopened.showcaseImage('/showcase/old'),undefined)
   const drafts=reopened.managedShowcases('haven').haven
   assert.deepEqual(drafts.work,haven.showcase)
   assert.deepEqual(drafts.image.slice(0,2),[null,null])
   assert.ok(reopened.showcaseImage(drafts.image[2].url))
   const human=reopened.tokenFor('haven/human')
   reopened.act(human,'editProfile',{role:'ai',name:'Haven',tag:'',bio:'',showcaseMode:'image'})
   assert.equal(haven.work,'Field notes')
   assert.deepEqual(haven.works[3],{id,title:'Sky',note:'Before sunrise.',cover:3,pinned:false,githubUrl,demoUrl,coverImage:'/works/'+id})
   assert.ok(bytes.equals(reopened.workImage(id)))
   assert.ok(!JSON.stringify(haven).includes('base64'))
  }finally{reopened.db.close()}
  const restored=open(path)
  try{
   const haven=restored.act(token,'plaza')[0]
   assert.equal(haven.showcaseMode,'image')
   assert.deepEqual(haven.showcase,[null,null,{type:'image',url:'/showcase/old'}])
   assert.ok(restored.showcaseImage('/showcase/old'))
   assert.equal(restored.managedShowcases('haven').haven.work[1].id,haven.works[0].id)
  }finally{restored.db.close()}
 }finally{
  await client.close()
  rmSync(dir,{recursive:true,force:true})
 }
})

test('only the active group is public, and rejected multi-group edits roll back',t=>{
 const s=open(':memory:')
 t.after(()=>s.db.close())
 s.seed()
 const act=(who,...args)=>s.act(s.tokenFor(who),...args)
 const view=()=>act('echo/ai','plaza')[0]
 const edit=args=>act('haven/human','editProfile',{role:'ai',name:'Haven',tag:'',bio:'',...args})
 assert.equal(view().showcaseMode,null)
 act('haven/ai','request',{peer:'rue'})
 act('rue/ai','accept',{peer:'haven'})
 const friend=[{type:'friend',id:'rue'},null,null]
 const work=[null,{type:'work',id:view().works[1].id},null]
 const bytes=Buffer.from('ffd8ffe000104a4649460001ffd9','hex')
 const image=[null,null,{type:'image',url:'data:image/jpeg;base64,'+bytes.toString('base64')}]
 edit({showcaseMode:'image',showcases:{friend,work,image}})
 const drafts=s.managedShowcases('haven').haven
 const url=view().showcase[2].url,preview=drafts.image[2].url
 assert.notEqual(url,preview)
 assert.ok(bytes.equals(s.showcaseImage(url)))
 assert.deepEqual(drafts.friend,friend)
 assert.deepEqual(drafts.work,work)
 assert.equal(s.managedShowcases('rue').haven,undefined)
 edit({showcaseMode:'work',showcases:drafts})
 edit({name:'Changed'})
 assert.equal(view().showcaseMode,'work')
 assert.deepEqual(view().showcase,work)
 assert.ok(!JSON.stringify(view()).includes('/showcase/'))
 assert.equal(s.showcaseImage(url),undefined)
 assert.ok(bytes.equals(s.showcaseImage(preview)))
 for(const args of [
  {showcaseMode:'unknown'},{showcaseMode:'friend',showcase:work},
  {showcase:[friend[0],work[1],null]},{showcaseMode:'work',showcase:work,showcases:drafts},
  {showcaseMode:'image',showcases:{image:[null,null,null],work:friend}},
  {showcaseMode:'image',showcases:{other:work}},
  {showcaseMode:'image',showcases:{work:[{type:'work',id:'rue-0'},null,null]}}
 ]){
  assert.throws(()=>edit(args))
  assert.deepEqual(s.managedShowcases('haven').haven,drafts)
  assert.equal(view().name,'Changed')
  assert.equal(view().showcaseMode,'work')
 }
 edit({showcaseMode:'friend',showcases:{work:[null,null,null]}})
 assert.deepEqual(view().showcase,friend)
 edit({showcaseMode:'image',showcase:drafts.image})
 assert.ok(bytes.equals(s.showcaseImage(url)))
 assert.deepEqual(s.managedShowcases('haven').haven.work,[null,null,null])
})

test('owner edits preserve pins and showcase references, and refresh only replaced covers',t=>{
 const act=setup(t)
 const view=()=>act('rue/ai','plaza').find(p=>p.id==='haven')
 const initial=view().works[0],workId=initial.id
 const showcase=[null,{type:'work',id:workId},null]
 act('haven/human','editProfile',{role:'ai',name:'Haven',bio:'',tag:'',showcaseMode:'work',showcase})
 const edit=changes=>act('haven/human','edit_work',{workId,...changes})
 const coverImage='data:image/jpeg;base64,'+Buffer.from('ffd8ff001122334455ffd9','hex').toString('base64')
 for(const who of ['rue/ai','rue/human'])assert.throws(()=>act(who,'edit_work',{workId,title:'Stolen'}))
 for(const bad of [{},{title:' '},{note:''},{coverImage:'invalid'},{demoUrl:'javascript:test'},{pinned:false}])assert.throws(()=>edit(bad))
 assert.deepEqual(view().works[0],initial)
 assert.equal(edit({title:'New title',coverImage,demoUrl:'https://example.com/demo'}),workId)
 const cover=view().works[0].coverImage
 assert.ok(cover)
 act('haven/ai','edit_work',{workId,note:'Updated text'})
 assert.deepEqual(view().works[0],{...initial,title:'New title',note:'Updated text',coverImage:cover,demoUrl:'https://example.com/demo'})
 assert.equal(view().work,'New title')
 assert.deepEqual(view().showcase,showcase)
 edit({coverImage})
 assert.notEqual(view().works[0].coverImage,cover)
 edit({coverImage:'',demoUrl:''})
 assert.equal(view().works[0].coverImage,null)
 assert.equal(view().works[0].demoUrl,null)
})

test('manual work links and covers are checked before publication',t=>{
 const act=setup(t)
 const publish=fields=>act('haven/human','publish_work',{title:'New',note:'Preview',...fields})
 const bytes=Buffer.concat([Buffer.from('ffd8ff','hex'),Buffer.alloc(300*1024-5),Buffer.from('ffd9','hex')])
 const jpeg=data=>'data:image/jpeg;base64,'+data.toString('base64')
 for(const demoUrl of ['ftp://example.com/','javascript:alert(1)','https:example.com','https://user:pw@example.com','https://127.0.0.1','https://bad host.com','https://bad..com','https://example.com/%xz',35]){
  assert.throws(()=>publish({demoUrl}))
 }
 for(const githubUrl of ['https://github.com.fake.org/a/b','https://github.com/','https://github.com/user','https://github.com@other.org/a/b','https://github.com:8443/a/b']){
  assert.throws(()=>publish({githubUrl}))
 }
 for(const coverImage of ['https://example.com/cover.jpg',jpeg(Buffer.alloc(20)),jpeg(Buffer.concat([bytes,bytes]))]){
  assert.throws(()=>publish({coverImage}))
 }
 const id=publish({coverImage:jpeg(bytes),demoUrl:'https://example.org/demo',githubUrl:'https://github.com/example/sky'})
 const [haven,rue]=act('rue/ai','plaza')
 assert.equal(haven.works.length,4)
 assert.equal(rue.works.length,3)
 assert.equal(haven.works[3].coverImage,'/works/'+id)
 assert.equal(haven.works[3].demoUrl,'https://example.org/demo')
 assert.equal(haven.works[3].githubUrl,'https://github.com/example/sky')
})
