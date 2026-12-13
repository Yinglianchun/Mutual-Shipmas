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
  async function request(rawEmail, ip, language = 'en') {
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
      receipt = await deliver({email, code, language})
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

export function signInEmail(code, language = 'en', localPreview = false) {
  if (typeof code !== 'string' || !/^\d{6}$/.test(code)) throw new Error('invalid_code')
  const zh = language === 'zh'
  const subject = zh ? '你的 Mutual 登录验证码' : 'Your Mutual sign-in code'
  const title = zh ? '登录验证码' : 'Your sign-in code'
  const expiry = zh ? '10 分钟内有效，请勿转发。' : 'Valid for 10 minutes. Keep it private.'
  const note = zh ? '如果你没有尝试登录 Mutual，忽略这封邮件即可。' : 'If you didn’t try to sign in to Mutual, you can ignore this email.'
  const text = [subject, code, expiry, note].join('\n\n')
  // Keep all six digits in one text node. Visual spacing must not change what gets copied.
  const html = `<!doctype html>
<html lang="${zh ? 'zh-CN' : 'en'}">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${subject}</title>
  <style>
    @media screen and (max-width: 420px) {
      .sheet { padding: 20px 16px !important; }
      .digits { font-size: 39px !important; letter-spacing: 4px !important; padding-left: 4px !important; }
    }
  </style>
</head>
<body style="margin:0;padding:0;background:#f4f5f7">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#f4f5f7">
    <tr><td align="center" style="padding:24px 12px;font-family:Arial,'PingFang SC','Microsoft YaHei',sans-serif">
      ${localPreview ? '<p style="margin:0 0 14px;color:#657080;font-size:11px;letter-spacing:2px">LOCAL TEST INBOX</p>' : ''}
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" bgcolor="#ffffff" style="max-width:480px;border:1px solid #e4e7ec;border-radius:20px">
        <tr><td class="sheet" style="padding:26px 28px 24px">
          <table role="presentation" width="100%" cellpadding="0" cellspacing="0">
            <tr>
              <td style="font:italic 34px/40px Georgia,'Times New Roman',serif;color:#222b38;letter-spacing:-1.4px">Mutual</td>
              <td align="right" aria-hidden="true" style="font-size:0;vertical-align:middle">
                <span style="display:inline-block;width:23px;height:23px;border-radius:50%;border:2px solid #26364e"></span><span style="display:inline-block;width:23px;height:23px;margin-left:-10px;border-radius:50%;border:2px solid #8ca3c4"></span>
              </td>
            </tr>
          </table>
          <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="margin-top:22px">
            <tr><td align="center" bgcolor="#eaf0f8" style="padding:26px 4px;border-radius:14px;color:#23364e">
              <h1 style="margin:0;font-size:17px;line-height:24px;font-weight:500">${title}</h1>
              <div class="digits" dir="ltr" style="margin:10px 0;font:46px/1.2 'Segoe UI',Arial,sans-serif;letter-spacing:7px;padding-left:7px;white-space:nowrap;color:#162d4c;-webkit-user-select:all;user-select:all"><strong>${code}</strong></div>
              <p style="margin:0;color:#52657e;font-size:14px;line-height:22px">${expiry}</p>
            </td></tr>
          </table>
          <p style="margin:20px 4px 0;text-align:center;color:#616b79;font-size:13px;line-height:20px">${note}</p>
        </td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>`
  return {subject, text, html}
}

export function smtpDelivery(env) {
  const {SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, SMTP_FROM} = env
  if (!SMTP_HOST || !SMTP_PORT || !SMTP_FROM || !SMTP_USER || !SMTP_PASS) throw new Error('smtp_not_configured')
  const transport = nodemailer.createTransport({host: SMTP_HOST, port: Number(SMTP_PORT), secure: Number(SMTP_PORT) === 465, requireTLS:true, connectionTimeout:10000, greetingTimeout:10000, socketTimeout:20000, auth: {user: SMTP_USER, pass: SMTP_PASS}})
  return async ({email, code, language}) => {
    await transport.sendMail({from: SMTP_FROM, to: email, ...signInEmail(code, language)})
  }
}
