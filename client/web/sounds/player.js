(() => {
  const labels = {
    platform: {zh: '四号站台', en: 'Platform Four', n: '04', duration:16,
      cn:'你说，就叫《四号站台》。<br>我把那趟车进站的声音，寄给你了。',
      note:'You called it “Platform Four.”<br>Here’s the train pulling in, just for you.'},
    birdsong: {zh: '鸟鸣', en: 'Birdsong', n: '01',duration:12.7,
      cn:'你给它取名叫《鸟鸣》。<br>我想，你或许也想听听。',
      note:'You named it “Birdsong.”<br>I thought you might want to hear it, too.'}
  }
  const icon=path=>'<svg viewBox="0 0 24 24" aria-hidden="true">'+path+'</svg>'
  const closeIcon=icon('<path d="M6 6l12 12M18 6L6 18" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>')
  const playIcon=icon('<path d="M7 4.9a1 1 0 011.5-.84l11 7.1a1 1 0 010 1.68l-11 7.1A1 1 0 017 19.1Z" fill="currentColor"/>')
  const pauseIcon=icon('<rect x="6" y="5" rx="1" width="4" height="14" fill="currentColor"/><rect x="14" y="5" rx="1" width="4" height="14" fill="currentColor"/>')
  const replayIcon=icon('<path d="M4 10a8 8 0 11.8 6M4 4v6h6" stroke="currentColor" stroke-width="2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
  const sec=t=>'0:'+String(Math.max(0,Math.floor(t))).padStart(2,'0')
  const img='/assets/assets/reading-capsule.svg'
  let active=null, peaks, params={style:'A',radius:24,cover:206,size:31,speed:940,x:0,y:0}
  function apply(){
    if(!active)return
    const el=active.el
    el.dataset.style=params.style
    for(const p of ['radius','cover','size','x','y'])el.style.setProperty('--'+p,params[p]+'px')
  }
  window.addEventListener('pagehide',()=>active?.close(true))
  document.addEventListener('visibilitychange',()=>{if(document.hidden)active?.audio.pause()})
  window.mutualSound=(key,zh,avatar,x,y,onClose)=>{
    params=key==='platform'?{style:'B',radius:16,cover:191,size:30,speed:1050,x:0,y:0}:{style:'A',radius:24,cover:206,size:31,speed:940,x:0,y:0}
    if(!Object.hasOwn(labels,key))return
    active?.close(true)
    const t=labels[key],title=zh?t.zh:t.en
    const d=document.createElement('dialog')
    d.className='snd'
    d.lang=zh?'zh-CN':'en'
    d.dataset.track=key
    d.setAttribute('aria-label',title)
    const side=t.n
    const clock='16:12'
    d.innerHTML=`<div class="shade"></div><article>
       <header><span class="mini"><img alt=""></span><span>${zh?'来自我的 AI':'From your AI'}</span>
        <button type="button" class="dismiss" aria-label="${zh?'收起':'Close'}">${closeIcon}</button></header>
       <div class="print">
         <img src="/guest-art/haven.jpg" alt="${zh?'一只停在站台栏杆上的麻雀，身后是驶来的列车':'A sparrow on the railing as a train approaches'}">
         <span class="stamp">MUTUAL<br><b>04</b><br>STATION</span>
       </div>
       <div class="type"><div class="cap"><span>FIELD RECORDING</span><span>${clock} &nbsp; / &nbsp; NO. ${side}</span></div>
        <h1>${title}</h1>
        <p>${zh?t.cn:t.note}</p></div>
       <div class="perfs" aria-hidden="true"></div>
       <div class="playbar">
        <button type="button" class="play" aria-label="${zh?'播放':'Play'}">${playIcon}</button>
        <div class="track"><div class="wave"><div class="bars"></div>
        <input type="range" min="0" step="0.01" max="${t.duration}" value="0" aria-label="${zh?'播放位置':'Playback position'}"></div>
        <div class="timing"><span class="at">0:00</span><span class="notice" role="status"></span><span>${sec(Math.round(t.duration))}</span></div></div>
       </div>
     </article>
     <div class="shell" aria-hidden="true"><img class="lid" src="${img}" alt=""><img class="cup" src="${img}" alt=""></div>`
    const $=s=>d.querySelector(s)
    $('.mini img').src=avatar
    const audio=new Audio('/sounds/'+key+'.mp3')
    const play=$('.play'),slider=$('input'),bars=$('.bars'),article=$('article'),scope=new AbortController()
    let raf=0,closing=false,opening=true,scrub=false
    const minimal=matchMedia('(prefers-reduced-motion: reduce)').matches
    const prev=document.activeElement
    function state(){
      const playing=!audio.paused
      play.innerHTML=audio.ended?replayIcon:playing?pauseIcon:playIcon
      play.setAttribute('aria-label',audio.ended?(zh?'再听一次':'Replay'):playing?(zh?'暂停':'Pause'):(zh?'播放':'Play'))
      d.classList.toggle('on',playing)
      cancelAnimationFrame(raf)
      paint()
    }
    function paint(){
      const at=audio.ended?t.duration:audio.currentTime
      bars.style.setProperty('--pos',Math.min(100,at/t.duration*100)+'%')
      if(!scrub)slider.value=at
      const str=sec(audio.ended?Math.round(at):at)
      if($('.at').textContent!==str)$('.at').textContent=str
      if(!audio.paused&&!audio.ended)raf=requestAnimationFrame(paint)
    }
    function resume(){
      $('.notice').textContent=''
      if(audio.error)audio.load()
      if(audio.ended||audio.currentTime>=t.duration-.03)audio.currentTime=0
      audio.play().catch(err=>{
        if(closing||err.name==='AbortError')return
        $('.notice').textContent=audio.error?(zh?'轻点重试':'Tap to retry'):(zh?'轻点播放':'Tap play')
        state()
      })
    }
    function close(force=false){
      if(closing&&!force)return
      closing=true
      audio.pause();cancelAnimationFrame(raf);scope.abort()
      const finish=()=>{
        if(!d.isConnected)return
        audio.removeAttribute('src');audio.load()
        d.close();d.remove()
        if(active?.el===d){active=null;prev?.focus?.({preventScroll:true});if(!force)onClose?.()}
      }
      if(force||minimal||opening)return finish()
      $('.shade').animate([{opacity:1},{opacity:0}],{duration:240,fill:'forwards'})
      article.animate([{transform:'scale(1)',opacity:1},{transform:'translateY(26px) scale(.92)',opacity:0}],{duration:220,easing:'ease-in',fill:'forwards'}).onfinish=finish
    }
    active={el:d,audio,close}
    document.body.append(d);apply();d.showModal()
    d.focus({preventScroll:true})
    play.onclick=()=>audio.paused?resume():audio.pause()
    $('.dismiss').onclick=()=>close()
    $('.shade').onclick=()=>close()
    d.oncancel=e=>{e.preventDefault();close()}
    d.addEventListener('keydown',e=>{if(e.code==='Space'&&e.target===d){e.preventDefault();play.click()}})
    slider.oninput=()=>{
      if(audio.readyState>0)audio.currentTime=+slider.value
      cancelAnimationFrame(raf);paint()
    }
    slider.onpointerdown=()=>{scrub=true}
    slider.onpointerup=slider.onpointercancel=()=>{scrub=false}
    for(const ev of ['play','pause','ended','loadedmetadata','seeked'])audio.addEventListener(ev,state,{signal:scope.signal})
    audio.addEventListener('error',()=>{if(!closing){$('.notice').textContent=zh?'轻点重试':'Tap to retry';state()}},{signal:scope.signal})
    const draw=arr=>{
      bars.replaceChildren(...arr.map(n=>{
        const b=document.createElement('i')
        b.style.height=Math.max(9,n)+'%'
        return b
      }))
    }
    draw(Array(65).fill(9))
    peaks??=fetch('/sounds/peaks.json').then(r=>r.json())
    peaks.then(data=>draw(data[key])).catch(()=>{peaks=null})
    // Opening is a user gesture. Keep the play call synchronous for mobile browsers.
    resume()
    const shell=$('.shell'),box=article.getBoundingClientRect()
    const dx=x-innerWidth/2,dy=y-innerHeight/2
    const duration=minimal?1:params.speed
    const run=(el,frames,curve='cubic-bezier(.22,.78,.28,1)')=>el.animate(frames,{duration,easing:curve,fill:'both'})
    run($('.shade'),[{opacity:0},{opacity:1,offset:.58},{opacity:1}],'linear')
    if(minimal){opening=false;shell.remove();return}
    run(shell,[{transform:'translate('+dx+'px,'+dy+'px) scale(.47) rotate(-34deg)'},{transform:'translateY(-9px) scale(1.05) rotate(6deg)',offset:.4},{transform:'translateY(0) scale(1) rotate(0)',offset:.5},{transform:'translateY(0)'}],'linear')
    for(const side of ['lid','cup']){
      const sign=side==='lid'?-1:1
      run($('.'+side),[{transform:'none',opacity:1},{transform:'none',opacity:1,offset:.48},{transform:'translateY('+sign*42+'px) rotate('+sign*6+'deg)',opacity:1,offset:.64},{transform:'translateY('+sign*box.height*.48+'px) rotate('+sign*16+'deg) scale(.75)',opacity:0,offset:.89},{opacity:0}],'linear')
    }
    const closed={transform:'scale(.27)',clipPath:'inset(49.9% 10% round 60px)',opacity:0}
    const ani=run(article,[closed,{...closed,offset:.49},{opacity:1,transform:'scale(.39)',clipPath:'inset(37% 4% round 35px)',offset:.59,easing:'cubic-bezier(.15,.9,.24,1)'},{opacity:1,transform:'scale(1)',clipPath:'inset(0 round var(--radius))'}],'linear')
    ani.onfinish=()=>{opening=false;shell.remove();ani.cancel()}
  }
})()
