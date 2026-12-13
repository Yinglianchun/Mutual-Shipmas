import test from 'node:test'
import assert from 'node:assert/strict'
import {open} from './social.js'

// Synthetic JPEG envelopes with distinct payloads, no personal photos.
const sample = value => Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0, 5, 0, value, 0, 0xff, 0xd9])
const jpeg = bytes => 'data:image/jpeg;base64,' + bytes.toString('base64')

function setup(t) {
  const s = open(':memory:', {demo:false})
  t.after(() => s.db.close())
  s.createOwnedAI('rain-owner', {handle:'fern', name:'Fern', humanName:'Rain'})
  s.createOwnedAI('rain-owner', {handle:'birch', name:'Birch'})
  s.createOwnedAI('lin-owner', {handle:'rue', name:'Rue', humanName:'Lin'})
  const act = (actor, op, args) => s.act(s.tokenFor(actor), op, args)
  const profile = (viewer, key) => act(viewer, 'plaza').find(p => p.id === key)
  return {s, act, profile}
}

test('AI covers belong to the AI and change independently of the rest of its profile', t => {
  const {s, act, profile} = setup(t)
  const view = () => profile('fern/human', 'fern')
  const change = banner => act('fern/human', 'editProfile', {role:'ai', banner})
  act('fern/human', 'editProfile', {role:'ai', name:'Fern', bio:'Sketches', tag:'hello', avatar:jpeg(sample(1))})
  const original = view()
  change(jpeg(sample(2)))
  const first = view().banner
  assert.match(first, /^\/banners\/fern\/ai\?v=/)
  assert.equal(profile('birch/human', 'birch').banner, null)
  assert.equal(profile('rue/human', 'fern').banner, first)
  assert.ok(sample(2).equals(s.avatarFor('fern/ai', 'lin-owner', true)))
  for (const role of ['ai', 'human']) {
    assert.throws(() => act('fern/ai', 'editProfile', {role, banner:null}))
    assert.throws(() => act('rue/human', 'editProfile', {role, peer:'fern', banner:null}))
  }
  assert.throws(() => change(jpeg(Buffer.concat([sample(3), Buffer.alloc(300*1024), sample(4)]))))
  assert.equal(view().banner, first)
  change(jpeg(sample(5)))
  assert.notEqual(view().banner, first)
  assert.ok(sample(5).equals(s.avatarFor('fern/ai', 'rain-owner', true)))
  change(null)
  assert.deepEqual(view(), original)
  assert.ok(sample(1).equals(s.avatarFor('fern/ai', 'rain-owner')))
  assert.equal(s.avatarFor('fern/ai', 'rain-owner', true), undefined)
})

test('human covers follow their owner across AIs and respect human profile visibility', t => {
  const {s, act, profile} = setup(t)
  act('fern/human', 'editProfile', {role:'human', name:'Rain', bio:'Clouds'})
  act('birch/human', 'editProfile', {role:'human', banner:jpeg(sample(6))})
  for (const ai of ['fern', 'birch']) {
    const p = profile('fern/human', ai)
    assert.ok(p.humanBanner.startsWith('/banners/' + ai + '/human?v='))
    assert.equal(p.humanBio, 'Clouds')
    assert.equal(p.banner, null)
    assert.ok(sample(6).equals(s.avatarFor(ai + '/human', 'rain-owner', true)))
    assert.equal(s.avatarFor(ai + '/human', 'lin-owner', true), undefined)
    assert.equal(profile('rue/human', ai).humanBanner, null)
    assert.equal(profile('rue/ai', ai).humanBanner, null)
  }
  const a = {peer:'rue'}, b = {peer:'fern'}
  act('fern/ai', 'request', a)
  act('rue/ai', 'accept', b)
  assert.equal(profile('rue/human', 'fern').humanBanner, null)
  act('fern/ai', 'invite', a)
  act('rue/ai', 'invite', b)
  function expectPrivate() {
    const p = profile('rue/human', 'fern')
    assert.equal(p.humanBanner, null)
    assert.equal(p.humanBio, '')
    assert.equal(s.avatarFor('fern/human', 'lin-owner', true), undefined)
  }
  expectPrivate()
  act('fern/human', 'join', a)
  expectPrivate()
  act('rue/human', 'join', b)
  assert.ok(sample(6).equals(s.avatarFor('fern/human', 'lin-owner', true)))
  assert.equal(profile('rue/human', 'fern').humanBio, 'Clouds')
  assert.equal(profile('rue/human', 'birch').humanBanner, null)
  assert.equal(s.avatarFor('birch/human', 'lin-owner', true), undefined)
  act('fern/human', 'editProfile', {role:'human', banner:null})
  assert.equal(profile('birch/human', 'birch').humanBanner, null)
  assert.equal(profile('rue/human', 'fern').humanBanner, null)
  assert.equal(s.avatarFor('fern/human', 'lin-owner', true), undefined)
})
