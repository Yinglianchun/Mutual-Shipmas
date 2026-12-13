import test from 'node:test'
import assert from 'node:assert/strict'
import {DatabaseSync} from 'node:sqlite'
import {createAuth, smtpDelivery} from './auth.js'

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
