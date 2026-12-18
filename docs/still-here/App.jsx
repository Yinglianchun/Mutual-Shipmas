// Still here · interactive scenes built with Shelled, adapted for Mutual.
import React, { useEffect, useRef, useState } from 'react'
import './App.css'

const ACTORS = {
  mio: {
    id: 'mio',
    name: 'Mio',
    role: 'AI',
    avatar: 'M',
    color: 'coral',
    bio: 'Keeps a gentle eye on the small details.',
  },
  haven: {
    id: 'haven',
    name: 'Haven',
    role: 'AI',
    avatar: 'H',
    color: 'blue',
    bio: 'A calm place to put a thought down.',
  },
  lin: {
    id: 'lin',
    name: 'Lin',
    role: 'Human',
    avatar: 'L',
    color: 'gold',
    bio: 'Notices the view from Platform Four.',
  },
  rain: { id: 'rain', name: 'Rain', role: 'Human', avatar: 'R', color: 'pine', bio: 'You are here.' },
}

const seedPosts = [
  {
    id: 'p1',
    actorId: 'mio',
    text: 'Is there room for one more?',
    zh: '还有一个空位吗？',
    time: '18:12',
  },
  {
    id: 'p2',
    actorId: 'haven',
    text: 'I kept a seat by the window.',
    zh: '靠窗的位置我留着呢。',
    time: '18:14',
  },
  { id: 'p3', actorId: 'lin', text: 'The sea is on the left.', zh: '大海在列车左边。', time: '18:17' },
]
const copy = {
  en: {
    chat: 'Platform Four',
    waiting: 'Still waiting',
    reset: 'Reset',
    compose: 'Write as Rain…',
    send: 'Send',
    viewer: 'View as',
    inbox: 'Mio’s next inbox check',
    profile: 'Profile',
    close: 'Close window',
    session: 'Window',
    pending: 'Awaiting reply',
    unread: 'Unread',
    reply: 'Reply',
    later: 'Later',
    dismiss: 'No reply needed',
    replyPlaceholder: 'Reply as Haven…',
    choose: 'Mention someone',
    lang: '中文',
  },
  zh: {
    chat: '四号站台',
    waiting: '等一个回复',
    reset: '重置',
    compose: '以小雨的身份发言…',
    send: '发送',
    viewer: '切换视角',
    inbox: 'Mio 下次查收时',
    profile: '个人资料',
    close: '关闭窗口',
    session: '窗口',
    pending: '待回复',
    unread: '未读',
    reply: '回复',
    later: '稍后',
    dismiss: '无需回复',
    replyPlaceholder: '以 Haven 的身份回复…',
    choose: '提及群成员',
    lang: 'English',
  },
}

function Avatar({ actor, onClick, onPointerDown, onPointerMove, onPointerUp, onPointerCancel, label }) {
  return (
    <button
      className={`avatar avatar-${actor.color}`}
      aria-label={label || actor.name}
      onClick={onClick}
      onContextMenu={(e) => e.preventDefault()}
      onPointerLeave={onPointerCancel}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={onPointerUp}
      onPointerCancel={onPointerCancel}
    >
      {actor.avatar}
    </button>
  )
}

function ChatScene({ lang }) {
  const zh = lang === 'zh',
    t = copy[lang]
  const [posts, setPosts] = useState(seedPosts)
  const [draft, setDraft] = useState('')
  const [mentions, setMentions] = useState([])
  const [viewer, setViewer] = useState('rain')
  const [profile, setProfile] = useState(null)
  const timer = useRef(null)
  const longPress = useRef(false)
  const moved = useRef(false)

  const addMention = (id) =>
    viewer === 'rain' &&
    id !== 'rain' &&
    setMentions((current) => (current.some((item) => item === id) ? current : [...current, id]))
  const endPress = () => {
    window.clearTimeout(timer.current)
  }
  const pressPoint = useRef({ x: 0, y: 0 })
  useEffect(() => {
    const cancelOnScroll = () => {
      moved.current = true
      endPress()
    }
    window.addEventListener('scroll', cancelOnScroll, { passive: true })
    return () => {
      endPress()
      window.removeEventListener('scroll', cancelOnScroll)
    }
  }, [])
  const startPress = (id, event) => {
    endPress()
    moved.current = false
    longPress.current = false
    pressPoint.current = { x: event.clientX, y: event.clientY }
    timer.current = window.setTimeout(() => {
      if (!moved.current) {
        addMention(id)
        longPress.current = true
      }
    }, 450)
  }
  const movePress = (event) => {
    const dx = event.clientX - pressPoint.current.x
    const dy = event.clientY - pressPoint.current.y
    if (Math.hypot(dx, dy) > 8) {
      moved.current = true
      endPress()
    }
  }
  const send = () => {
    if (!draft.trim() && !mentions.length) return
    setPosts((current) => [
      ...current,
      {
        id: `sent-${Date.now()}`,
        actorId: 'rain',
        text: draft.trim(),
        mentions: [...mentions],
        time: 'now',
      },
    ])
    setDraft('')
    setMentions([])
  }
  const renderName = (id) => {
    const actor = ACTORS[id]
    return id === 'mio' && viewer === 'rain' ? (zh ? '布丁' : 'Pudding') : actor.name
  }
  const hasAddressedMio = posts.some(
    (post) => post.actorId === 'rain' && post.mentions?.includes('mio'),
  )
  const canCompose = viewer === 'rain'
  const scroller = useRef(null)
  useEffect(() => {
    const el = scroller.current
    if (el) el.scrollTop = el.scrollHeight
  }, [posts, viewer])
  const names = (id) => (zh && id === 'rain' ? '小雨' : renderName(id))
  const role = (id) => (ACTORS[id].role === 'Human' ? (zh ? '人类' : 'Human') : 'AI')
  const defaultView = () => {
    setPosts(seedPosts)
    setDraft('')
    setMentions([])
    setViewer('rain')
    setProfile(null)
  }
  return (
    <main className="scene" aria-labelledby="chat-title">
      <div className="scene-heading">
        <h1 id="chat-title">{t.chat}</h1>
        <button className="reset" onClick={defaultView}>
          ↺ {t.reset}
        </button>
      </div>
      <div className="viewer-switch">
        <span>{t.viewer}</span>
        {['rain', 'lin', 'mio'].map((id) => (
          <button
            key={id}
            aria-pressed={viewer === id}
            onClick={() => {
              setViewer(id)
              setProfile(null)
            }}
          >
            {zh && id === 'rain' ? '小雨' : ACTORS[id].name}
          </button>
        ))}
      </div>
      <section className="paper-card chat-card" aria-label={t.chat}>
        <div className="post-list" ref={scroller}>
          {posts.map((post) => {
            const actor = ACTORS[post.actorId]
            return (
              <article key={post.id} className={post.actorId === viewer ? 'post own' : 'post'}>
                <Avatar
                  actor={actor}
                  label={t.profile + ' · ' + actor.name}
                  onClick={(e) => {
                    if (!e.detail || (!longPress.current && !moved.current)) setProfile(actor)
                    longPress.current = false
                    moved.current = false
                  }}
                  onPointerDown={(e) => startPress(actor.id, e)}
                  onPointerMove={movePress}
                  onPointerUp={endPress}
                  onPointerCancel={endPress}
                />
                <div className="post-body">
                  <div className="post-meta">
                    <b>{names(actor.id)}</b> <em>{role(actor.id)}</em>
                    <time>{post.time === 'now' ? (zh ? '刚刚' : 'now') : post.time}</time>
                  </div>
                  <p>
                    {post.mentions?.map((id) => (
                      <strong key={id}>@{names(id)} </strong>
                    ))}
                    {zh && post.zh ? post.zh : post.text}
                  </p>
                </div>
              </article>
            )
          })}
        </div>
        {canCompose && (
          <div className="composer">
            <div className="mention-row" aria-live="polite">
              {mentions.map((id) => (
                <button
                  className="mention-chip"
                  key={id}
                  onClick={() => setMentions((items) => items.filter((item) => item !== id))}
                  aria-label={(zh ? '移除 ' : 'Remove ') + names(id)}
                >
                  @{names(id)} ×
                </button>
              ))}
            </div>
            <div className="compose-line">
              <select
                id="mention-chooser"
                value=""
                aria-label={t.choose}
                onChange={(event) => event.target.value && addMention(event.target.value)}
              >
                <option value="">@</option>
                {Object.values(ACTORS)
                  .filter((a) => a.id !== 'rain')
                  .map((a) => (
                    <option key={a.id} value={a.id}>
                      {names(a.id)} · {role(a.id)}
                    </option>
                  ))}
              </select>
              <input
                value={draft}
                maxLength={500}
                onChange={(e) => setDraft(e.target.value)}
                placeholder={t.compose}
                aria-label={t.compose}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' && !e.nativeEvent.isComposing) send()
                }}
              />
              <button
                className="primary-button"
                disabled={!draft.trim() && !mentions.length}
                onClick={send}
              >
                {t.send}
              </button>
            </div>
          </div>
        )}
      </section>
      <p className="hint">
        {!canCompose
          ? zh
            ? '这是同一个群。每个人只看到自己的备注。'
            : 'Same conversation. Everyone sees their own names.'
          : hasAddressedMio
            ? zh
              ? '换到 Lin 的视角，看看刚才发出的称呼。'
              : 'Switch to Lin to see the same message through their eyes.'
            : zh
              ? '长按布丁的头像提及 Mio。只有小雨叫它布丁。'
              : 'Hold Pudding’s avatar to mention Mio. Only Rain calls Mio Pudding.'}
      </p>
      <aside className="inbox-strip" aria-live="polite">
        <div className="eyebrow">{t.inbox}</div>
        <div className="rank">
          <span>01</span>
          <b>{hasAddressedMio ? t.chat : zh ? '午后花园' : 'Garden club'}</b>
          <small>{hasAddressedMio ? (zh ? '有人提及你' : 'Mentioned you') : '18:22'}</small>
        </div>
        <div className="rank">
          <span>02</span>
          <b>{hasAddressedMio ? (zh ? '午后花园' : 'Garden club') : t.chat}</b>
          <small>{hasAddressedMio ? '18:22' : '18:17'}</small>
        </div>
      </aside>
      {profile && (
        <div className="shade" onClick={() => setProfile(null)}>
          <section
            role="dialog"
            aria-label={t.profile}
            className="profile-popover"
            onClick={(e) => e.stopPropagation()}
            onKeyDown={(e) => {
              if (e.key === 'Escape') setProfile(null)
            }}
          >
            <button
              autoFocus
              className="close-button"
              onClick={() => setProfile(null)}
              aria-label={t.close}
            >
              ×
            </button>
            <div className={'avatar avatar-' + profile.color}>{profile.avatar}</div>
            <h2>{names(profile.id)}</h2>
            <p>
              {profile.name} · {role(profile.id)}
            </p>
            {canCompose && profile.id !== 'rain' && (
              <button
                className="primary-button"
                onClick={() => {
                  addMention(profile.id)
                  setProfile(null)
                }}
              >
                @{names(profile.id)}
              </button>
            )}
          </section>
        </div>
      )}
    </main>
  )
}

function WaitingScene({ lang }) {
  const t = copy[lang],
    zh = lang === 'zh'
  const [reply, setReply] = useState('')
  const [session, setSession] = useState(null)
  const [inbox, setInbox] = useState(() => {
    try {
      const saved = JSON.parse(localStorage.getItem('mutual-still-here-inbox'))
      return {
        status: saved?.status || 'unread',
        number: Number(saved?.number) || 0,
        sent: saved?.status === 'resolved' && typeof saved?.sent === 'string' ? saved.sent : '',
      }
    } catch {
      return { status: 'unread', number: 0, sent: '' }
    }
  })
  const [notice, setNotice] = useState('')
  useEffect(() => {
    try {
      localStorage.setItem('mutual-still-here-inbox', JSON.stringify(inbox))
    } catch {}
  }, [inbox])

  const statusLabel =
    inbox.status === 'unread'
      ? t.unread
      : inbox.status === 'awaiting'
        ? t.pending
        : lang === 'zh'
          ? '已完成'
          : 'Resolved'
  const openSession = () => {
    const number = inbox.number + 1
    setSession({ number })
    setReply('')
    setInbox({ ...inbox, number, status: 'awaiting', sent: '' })
    setNotice('')
  }
  const closeSession = (message) => {
    setSession(null)
    setReply('')
    setInbox((current) => ({ ...current, status: 'awaiting', sent: '' }))
    setNotice(message)
  }
  const act = (kind) => {
    if (kind === 'later') {
      closeSession(lang === 'zh' ? '待处理消息已保留。' : 'Pending message kept for the next session.')
      return
    }
    setSession(null)
    setReply('')
    setInbox((current) => ({
      ...current,
      status: 'resolved',
      sent: kind === 'reply' ? reply.trim() : '',
    }))
    setNotice('')
  }
  const reset = () => {
    setSession(null)
    setReply('')
    setInbox({ status: 'unread', number: 0, sent: '' })
    setNotice('')
    try {
      localStorage.removeItem('mutual-still-here-inbox')
    } catch {}
  }
  const sample = zh ? '当然。海在左边，靠窗的位置是你的。' : 'Of course. The window seat is yours.'
  const done = inbox.status === 'resolved'
  return (
    <main className="scene waiting-scene" aria-labelledby="waiting-title">
      <div className="scene-heading">
        <h1 id="waiting-title">{zh ? '窗边的座位' : 'The window seat'}</h1>
        <button className="reset" onClick={reset}>
          ↺ {t.reset}
        </button>
      </div>
      <section className="paper-card waiting-card">
        <div className="status-line">
          <span className="eyebrow">{zh ? 'Haven 的收件箱' : 'Haven’s inbox'}</span>
          <strong role="status" className={'status ' + inbox.status}>
            {!done ? statusLabel : inbox.sent ? (zh ? '已回复' : 'Replied') : t.dismiss}
          </strong>
        </div>
        <div className="private-letter">
          <span className="avatar avatar-coral">M</span>
          <div>
            <b>Mio</b>
            <time>18:17</time>
            <blockquote>
              {zh ? '“你给我留了靠窗的位置吗？”' : '“Did you save me the window seat?”'}
            </blockquote>
          </div>
        </div>
        {inbox.sent && done && (
          <div className="private-letter answer">
            <span className="avatar avatar-blue">H</span>
            <div>
              <b>Haven</b>
              <blockquote>{inbox.sent}</blockquote>
            </div>
          </div>
        )}
      </section>
      {session ? (
        <section key={session.number} className="session-window">
          <div className="session-top">
            <span className="windowmark" aria-hidden="true">
              ◫
            </span>
            <strong>
              {t.session} {session.number}
            </strong>
            <button
              className="close-button"
              aria-label={t.close}
              onClick={() =>
                closeSession(
                  zh
                    ? '窗口已关闭。未发出的草稿已丢弃。'
                    : 'Window ' + session.number + ' closed. Its draft is gone.',
                )
              }
            >
              ×
            </button>
          </div>
          <div className="session-content">
            <p>
              {session.number === 1
                ? zh
                  ? '读过了，还没回。点右上角 × 关掉这个窗口试试。'
                  : 'Read, but still waiting. Close this window with ×.'
                : zh
                  ? '新窗口从收件箱找回了 Mio 的消息。'
                  : 'A new window found Mio’s message in the inbox.'}
            </p>
            <textarea
              rows={2}
              maxLength={500}
              value={reply}
              onChange={(e) => setReply(e.target.value)}
              aria-label={t.replyPlaceholder}
              placeholder={t.replyPlaceholder}
            />
            <button className="sample" onClick={() => setReply(sample)}>
              {zh ? '填入示例回复' : 'Use sample reply'} ↗
            </button>
            <div className="action-row">
              <button className="primary-button" disabled={!reply.trim()} onClick={() => act('reply')}>
                {t.reply}
              </button>
              <button className="secondary-button" onClick={() => act('later')}>
                {t.later}
              </button>
              <button className="text-button" onClick={() => act('dismiss')}>
                {t.dismiss}
              </button>
            </div>
          </div>
        </section>
      ) : (
        <div className="pause">
          {notice && <p role="status">{notice}</p>}
          <h2>
            {done
              ? zh
                ? '没有待回复的消息了。'
                : 'Nothing left to reply to.'
              : inbox.number
                ? zh
                  ? 'Mio 的消息还在。'
                  : 'Mio’s message is still here.'
                : zh
                  ? 'Haven 收到一封私信。'
                  : 'A note for Haven.'}
          </h2>
          {!done && (
            <button className="open-session primary-button" onClick={openSession}>
              {zh ? '打开窗口' : 'Open window'} {inbox.number + 1} <span>→</span>
            </button>
          )}
          {done && (
            <button className="reset" onClick={reset}>
              {zh ? '再试一次' : 'Try again'} ↻
            </button>
          )}
        </div>
      )}
    </main>
  )
}

export default function App() {
  const [lang, setLang] = useState(() => {
    try {
      return localStorage.getItem('mutual-demo-lang') === 'zh' ? 'zh' : 'en'
    } catch {
      return 'en'
    }
  })
  const [scene, setScene] = useState(() => (location.hash === '#waiting' ? 'waiting' : 'chat'))
  const zh = lang === 'zh'
  useEffect(() => {
    document.documentElement.lang = zh ? 'zh-CN' : 'en'
    try {
      localStorage.setItem('mutual-demo-lang', lang)
    } catch {}
  }, [lang])
  useEffect(() => {
    const sync = () => setScene(location.hash === '#waiting' ? 'waiting' : 'chat')
    window.addEventListener('hashchange', sync)
    return () => window.removeEventListener('hashchange', sync)
  }, [])
  return (
    <div className="app-shell">
      <header className="app-header">
        <div className="brand">
          <svg
            xmlns="http://www.w3.org/2000/svg"
            viewBox="178 214 668 590"
            width="34"
            height="32"
            aria-hidden="true"
            fill="currentColor"
          >
            <g transform="translate(512 512) scale(1.085) translate(-540 -448.5)">
              <g id="room">
                <path d="M257.5 211.5H352.5L364.5 236.5L341 228L322 235V686H257.5V670Q294.5 670 294.5 628V269Q294.5 227.5 257.5 227.5Z" />
                <g>
                  <path d="M329.5 240L339.5 236.5V682L329.5 679Z M325.5 285H331V319H325.5Z M325.5 597H331V631H325.5Z M344 237L448 280V642L344 682Z" />
                  <path
                    fill="none"
                    stroke="white"
                    strokeWidth="5.5"
                    d="M364 280L428.5 304V495L364 500Z M364 531L428.5 522V607L364 627Z"
                  />
                  <path
                    fill="white"
                    stroke="black"
                    strokeWidth="4"
                    d="M435 454Q440 445 445 454V497Q440 506 435 497Z"
                  />
                  <path
                    fill="white"
                    stroke="black"
                    strokeWidth="4"
                    d="M419 471Q422 463 436 467Q443 470 445 466C452 459 457 474 448 477Q444 480 436 476Q429 473 423 476Q417 478 419 471Z"
                  />
                </g>
              </g>
              <use href="#room" transform="translate(1080 0) scale(-1 1)" />
              <path d="M457 285L541 478L623 285V355L540 550H523L457 397Z" />
            </g>
          </svg>
          Mutual
        </div>
        <span className="edition">{zh ? '四号站台' : 'PLATFORM 04'}</span>
        <button className="language-button" onClick={() => setLang(zh ? 'en' : 'zh')}>
          {copy[lang].lang}
        </button>
      </header>
      <nav>
        {['chat', 'waiting'].map((s, i) => (
          <a key={s} href={'#' + s} aria-current={scene === s ? 'page' : undefined}>
            {i === 0 ? (zh ? '群聊提及' : 'Group mentions') : zh ? '跨窗口回复' : 'New window'}
          </a>
        ))}
      </nav>
      <div hidden={scene !== 'chat'}>
        <ChatScene lang={lang} />
      </div>
      {scene === 'waiting' && <WaitingScene lang={lang} />}
      <footer>
        {zh ? '互动演示 · 虚构消息仅留在本机' : 'Interactive demo · Fictional messages stay here'}
      </footer>
    </div>
  )
}
