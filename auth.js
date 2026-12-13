import {createHash, randomBytes, randomInt, randomUUID, timingSafeEqual} from 'node:crypto'
import nodemailer from 'nodemailer'

const hash = value => createHash('sha256').update(value).digest('hex')
const fail = message => { throw new Error(message) }
const normalize = email => {
  if (typeof email !== 'string') fail('invalid_email')
  const value = email.trim().toLowerCase()
  if (value.length > 254 || !/^[a-z0-9._+%-]{1,64}@[a-z0-9-]+(?:\.[a-z0-9-]+)+$/.test(value)) fail('invalid_email')
  return value
}

export function createAuth(db, {deliver, now = Date.now}) {
  if (typeof deliver !== 'function') throw new TypeError('deliver is required')
  db.exec(`CREATE TABLE IF NOT EXISTS auth_accounts(id TEXT PRIMARY KEY, email TEXT NOT NULL UNIQUE);
    CREATE TABLE IF NOT EXISTS auth_codes(email TEXT PRIMARY KEY, digest TEXT NOT NULL, nonce TEXT NOT NULL, issued INTEGER NOT NULL, expires INTEGER NOT NULL, attempts INTEGER NOT NULL, state TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS auth_requests(id INTEGER PRIMARY KEY, email TEXT NOT NULL, ip TEXT NOT NULL, at INTEGER NOT NULL);
    CREATE INDEX IF NOT EXISTS auth_requests_email ON auth_requests(email,at);
    CREATE INDEX IF NOT EXISTS auth_requests_ip ON auth_requests(ip,at);
    CREATE TABLE IF NOT EXISTS auth_sessions(digest TEXT PRIMARY KEY, account_id TEXT NOT NULL REFERENCES auth_accounts(id), expires INTEGER NOT NULL);`)
  const get = (sql, ...args) => db.prepare(sql).get(...args)
  const run = (sql, ...args) => db.prepare(sql).run(...args)
  function transaction(fn) {
    db.exec('BEGIN IMMEDIATE')
    try { const result = fn(); db.exec('COMMIT'); return result }
    catch (error) { db.exec('ROLLBACK'); throw error }
  }
  async function request(rawEmail, ip) {
    const email = normalize(rawEmail)
    const address = String(ip || 'unknown')
    const time = now()
    const code = String(randomInt(0, 1000000)).padStart(6, '0')
    const nonce = randomBytes(16).toString('hex')
    const digest = hash(`${nonce}:${code}`)
    transaction(() => {
      run('DELETE FROM auth_requests WHERE at <= ?', time - 3600000)
      run('DELETE FROM auth_codes WHERE expires <= ?', time)
      run('DELETE FROM auth_sessions WHERE expires <= ?', time)
      const previous = get('SELECT issued, state FROM auth_codes WHERE email=?', email)
      if (previous && time - previous.issued < 60000) fail('rate_limited')
      if (get('SELECT count(*) n FROM auth_requests WHERE email=?', email).n >= 5 ||
          get('SELECT count(*) n FROM auth_requests WHERE ip=?', address).n >= 20) fail('rate_limited')
      run('INSERT INTO auth_requests(email,ip,at) VALUES(?,?,?)', email, address, time)
      run(`INSERT INTO auth_codes(email,digest,nonce,issued,expires,attempts,state) VALUES(?,?,?,?,?,0,'sending')
        ON CONFLICT(email) DO UPDATE SET digest=excluded.digest,nonce=excluded.nonce,issued=excluded.issued,expires=excluded.expires,attempts=0,state='sending'`, email, digest, nonce, time, time + 600000)
    })
    let receipt
    try {
      receipt = await deliver({email, code})
    } catch {
      run('DELETE FROM auth_codes WHERE email=? AND digest=?', email, digest)
      fail('delivery_failed')
    }
    const sent = run("UPDATE auth_codes SET state='ready' WHERE email=? AND digest=? AND state='sending' AND expires>?", email, digest, now())
    if (!sent.changes) fail('delivery_failed')
    return receipt
  }
  function verify(rawEmail, code) {
    const email = normalize(rawEmail)
    const result = transaction(() => {
      const record = get('SELECT * FROM auth_codes WHERE email=?', email)
      if (!record || record.state !== 'ready' || record.expires <= now() || record.attempts >= 5 || typeof code !== 'string') fail('invalid_code')
      run('UPDATE auth_codes SET attempts=attempts+1 WHERE email=?', email)
      const actual = Buffer.from(hash(`${record.nonce}:${code}`), 'hex')
      const expected = Buffer.from(record.digest, 'hex')
      if (!timingSafeEqual(actual, expected)) return null
      run('DELETE FROM auth_codes WHERE email=?', email)
      let account = get('SELECT id,email FROM auth_accounts WHERE email=?', email)
      if (account) account = {id: account.id, email: account.email}
      if (!account) {
        account = {id: randomUUID(), email}
        run('INSERT INTO auth_accounts(id,email) VALUES(?,?)', account.id, email)
      }
      const session = randomBytes(32).toString('base64url')
      run('INSERT INTO auth_sessions(digest,account_id,expires) VALUES(?,?,?)', hash(session), account.id, now() + 30 * 86400000)
      return {session, account}
    })
    if (!result) fail('invalid_code')
    return result
  }
  function account(session) {
    if (typeof session !== 'string' || !session) return null
    const row = get(`SELECT a.id,a.email FROM auth_sessions s JOIN auth_accounts a ON a.id=s.account_id
      WHERE s.digest=? AND s.expires>?`, hash(session), now())
    return row ? {id: row.id, email: row.email} : null
  }
  function logout(session) {
    if (typeof session === 'string' && session) run('DELETE FROM auth_sessions WHERE digest=?', hash(session))
  }
  return {request, verify, account, logout}
}

export function smtpDelivery(env) {
  const {SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, SMTP_FROM} = env
  if (!SMTP_HOST || !SMTP_PORT || !SMTP_FROM || !SMTP_USER || !SMTP_PASS) throw new Error('smtp_not_configured')
  const transport = nodemailer.createTransport({host: SMTP_HOST, port: Number(SMTP_PORT), secure: Number(SMTP_PORT) === 465, requireTLS:true, connectionTimeout:10000, greetingTimeout:10000, socketTimeout:20000, auth: {user: SMTP_USER, pass: SMTP_PASS}})
  return async ({email, code}) => {
    await transport.sendMail({from: SMTP_FROM, to: email, subject: 'Your Mutual sign-in code', text: `Your sign-in code is ${code}. It expires in 10 minutes.`})
  }
}
