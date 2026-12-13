import test from 'node:test'
import assert from 'node:assert/strict'
import {DatabaseSync} from 'node:sqlite'
import {createAuth, smtpDelivery, signInEmail} from './auth.js'

function setup(t, delivery) {
  const db = new DatabaseSync(':memory:')
  t.after(() => db.close())
  let clock = 1000000
  const sent = []
  const auth = createAuth(db, {now: () => clock, deliver: delivery || (async mail => { sent.push(mail) })})
  return {db, auth, sent, advance: ms => { clock += ms }}
}

test('register, reuse account, expire and revoke session without storing secrets', async t => {
  const {db, auth, sent, advance} = setup(t)
  await auth.request(' A@Example.com ', 'ip1')
  const code = sent[0].code
  const row = db.prepare('SELECT * FROM auth_codes').get()
  assert.equal(JSON.stringify(row).includes(code), false)
  const first = auth.verify('a@example.com', code)
  assert.equal(first.account.email, 'a@example.com')
  assert.deepEqual(auth.account(first.session), first.account)
  assert.equal(JSON.stringify(db.prepare('SELECT * FROM auth_sessions').get()).includes(first.session), false)
  assert.throws(() => auth.verify('a@example.com', code), {message: 'invalid_code'})
  advance(60000)
  await auth.request('a@example.com', 'ip1')
  const second = auth.verify('a@example.com', sent[1].code)
  assert.equal(first.account.id, second.account.id)
  auth.logout(first.session)
  assert.equal(auth.account(first.session), null)
  advance(30 * 86400000)
  assert.equal(auth.account(second.session), null)
})

test('resend window, expiration, attempts and request limits', async t => {
  const {auth, sent, advance} = setup(t)
  await assert.rejects(auth.request('bad', 'ip'), {message: 'invalid_email'})
  await auth.request('a@example.com', 'ip')
  await assert.rejects(auth.request('a@example.com', 'ip'), {message: 'rate_limited'})
  const wrong = sent[0].code === '999999' ? '000000' : '999999'
  for (let i = 0; i < 5; i++) assert.throws(() => auth.verify('a@example.com', wrong), {message: 'invalid_code'})
  assert.throws(() => auth.verify('a@example.com', sent[0].code), {message: 'invalid_code'})
  advance(60000)
  await auth.request('a@example.com', 'ip')
  advance(600000)
  assert.throws(() => auth.verify('a@example.com', sent[1].code), {message: 'invalid_code'})
  for (let i = 0; i < 3; i++) { await auth.request(`b${i}@example.com`, 'ip') }
  for (let i = 0; i < 3; i++) { advance(60000); await auth.request('a@example.com', 'ip') }
  advance(60000)
  await assert.rejects(auth.request('a@example.com', 'ip'), {message: 'rate_limited'})
})

test('delivery failure removes code and sending code cannot be verified', async t => {
  let release
  const pending = new Promise(resolve => { release = resolve })
  let fail = false
  const {auth, advance} = setup(t, async () => { await pending; if (fail) throw Error('mail') })
  const sending = auth.request('a@example.com', 'ip')
  assert.throws(() => auth.verify('a@example.com', '123456'), {message: 'invalid_code'})
  fail = true
  release()
  await assert.rejects(sending, {message: 'delivery_failed'})
  advance(60000)
  assert.throws(() => auth.verify('a@example.com', '123456'), {message: 'invalid_code'})
})

test('SMTP requires explicit configuration', () => {
  assert.throws(() => smtpDelivery({}), {message: 'smtp_not_configured'})
})

test('a slow earlier delivery cannot replace the newer code', async t => {
  const {promise,resolve} = Promise.withResolvers()
  let sent = []
  const {auth, advance} = setup(t, async mail => {
    sent.push(mail)
    if (sent.length === 1) await promise
  })
  const email='a@example.com'
  const first = auth.request(email,'ip')
  advance(60001)
  await auth.request(email,'ip')
  resolve()
  await assert.rejects(first, {message:'delivery_failed'})
  assert.equal(auth.verify(email,sent[1].code).account.email,email)
})

test('sign-in email includes an intact six-digit code and expiry in both formats', () => {
  const code = '004207'
  const {subject, text, html} = signInEmail(code)
  assert.equal(typeof subject, 'string')
  assert.equal(subject.includes(code), false)
  for (const body of [text, html]) {
    assert.equal(typeof body, 'string')
    assert.equal(body.split(code).length, 2)
    assert.match(body, /10\s*(?:minutes?|mins?)/i)
  }
  assert.doesNotMatch(html, /<script\b|\bon\w+\s*=|\b(?:src|href)\s*=\s*["']?https?:|@import|url\s*\(/i)
})

test('the selected language follows the sign-in request into the email', async t => {
  const {auth, sent} = setup(t)
  await auth.request('reader@example.test', 'ip', 'zh')
  const {code, language} = sent[0]
  const {subject, text, html} = signInEmail(code, language)
  assert.match(subject, /登录验证码/)
  assert.match(text, /10 分钟/)
  assert.ok(html.includes(`<strong>${code}</strong>`))
  assert.doesNotMatch(html, /LOCAL TEST INBOX/)
})

test('sign-in email rejects codes that are not exactly six digits', () => {
  for (const code of ['12345', '1234567', '12 456', '１２３４５６', 'abcdef', '', 123456, null]) {
    assert.throws(() => signInEmail(code))
  }
})

test('one click and code share expiry, resend and attempt limits', async t => {
  const {auth, sent, db, advance} = setup(t)
  const key = 'k'.repeat(43)
  const email = 'sign-in@example.test'
  const request = () => auth.request(email, 'ip', 'en', key)
  const invalid = token => assert.throws(() => auth.verifyLink(token, key), {message:'invalid_code'})
  await request()
  const record = JSON.stringify(db.prepare('SELECT * FROM auth_codes').get())
  assert.ok(!record.includes(key) && !record.includes(sent[0].token))
  advance(60000)
  await request()
  invalid(sent[0].token)
  advance(600000)
  invalid(sent[1].token)
  await request()
  for (let i=0;i<5;i++) assert.throws(() => auth.verify(email, 'wrong'), {message:'invalid_code'})
  invalid(sent[2].token)
})

test('the two email parts contain the same first-party link with no email or code in the URL', () => {
  const origin = 'https://mutual.rain4haven99.cyou'
  const token = 'a'.repeat(43)
  for (const language of ['zh','en']) {
    const {html, text} = signInEmail('004207', language, {origin, token})
    const link = origin + '/sign-in#' + language + '.' + token
    assert.ok(text.includes(link))
    assert.ok(html.includes('href="' + link + '"'))
    assert.doesNotMatch(html, /<script\b|\bon\w+\s*=|\bsrc\s*=/i)
  }
})
