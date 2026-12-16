// Run with node town-check.js. No database, sign-in or app server is needed.
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { createServer } from 'node:http'
import { chromium } from 'playwright-core'

const types = {
  html: 'text/html',
  js: 'text/javascript',
  jpg: 'image/jpeg',
  bin: 'application/octet-stream',
}
const host = createServer(async (req, res) => {
  const path = new URL(req.url, 'http://127.0.0.1').pathname
  if (path === '/') {
    res.setHeader('Content-Type', 'text/html')
    return res.end(`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
      <link rel="icon" href="data:,"><style>iframe{position:fixed;inset:0;width:100%;height:100%;border:none}</style>
      <iframe></iframe><script>
        const frame=document.querySelector('iframe')
        window.signals=[]
        addEventListener('message',event=>{
          if (event.origin===location.origin && event.source===frame.contentWindow) signals.push(event.data)
        })
        frame.src='/town/index.html'+location.search
      </script>`)
  }
  const match = /^\/town\/[\w-]+\.(js|jpg|bin|html)$/.exec(path)
  if (match) {
    const file = await readFile(new URL('client/web' + path, import.meta.url)).catch(() => null)
    if (file) {
      res.writeHead(200, { 'Content-Type': types[match[1]], 'X-Frame-Options': 'SAMEORIGIN' })
      return res.end(file)
    }
  }
  res.writeHead(404)
  res.end()
})

const ready = 'mutual-town:ready',
  draw = 'mutual-town:draw'
async function check(browser, mode) {
  const touch = mode === 'touch'
  const reduced = mode === 'reduced'
  const page = await browser.newPage({
    viewport: { width: 390, height: 844 },
    hasTouch: touch,
    isMobile: touch,
    reducedMotion: reduced ? 'reduce' : 'no-preference',
  })
  const errors = []
  page.on('pageerror', (error) => errors.push(error.message))
  const origin = 'http://127.0.0.1:' + host.address().port
  page.on('request', (r) => {
    if (!r.url().startsWith(origin + '/') || r.method() !== 'GET') errors.push(r.url())
  })
  try {
    await page.goto(origin + '/?lang=' + (touch ? 'zh' : 'en'))
    await page.waitForFunction(() => signals.length)
    const events = () => page.evaluate(() => signals)
    assert.deepEqual(await events(), [ready])
    const frame = page.frames()[1]
    const prompt = frame.locator('#action')
    if (!reduced) assert.equal(await prompt.isVisible(), false, 'Wait for the camera to reach the handle')
    await prompt.waitFor({ state:'visible' })
    assert.equal(await prompt.innerText(), 'Turn right, then let go')
    assert.equal(await frame.locator('h1').innerText(), 'Candy Town')
    assert.equal(await frame.locator('html').getAttribute('lang'), 'en')
    if (touch) {
      const walk = frame.locator('#walk')
      await walk.tap()
      const pad = frame.locator('#move-pad')
      await pad.waitFor({ state: 'visible' })
      const [up, left, down, right] = await Promise.all(
        ['Forward', 'Turn left', 'Back', 'Turn right'].map(name =>
          pad.getByRole('button', { name, exact: true }).boundingBox()),
      )
      assert.equal(up.x, down.x)
      assert.ok(up.y + up.height <= down.y)
      assert.equal(left.y, down.y)
      assert.equal(right.y, down.y)
      assert.ok(left.x + left.width <= down.x && down.x + down.width <= right.x)
      await walk.tap()
      assert.ok(await pad.isHidden())
    }
    if (reduced) {
      await prompt.click()
    } else {
      const session = touch && (await page.context().newCDPSession(page))
      // The handle is centred at (195,483) in the 390x844 portrait start view.
      async function pointer(phase, delta = 0) {
        const x = 195 + delta,
          y = 483
        if (touch)
          return session.send('Input.dispatchTouchEvent', {
            type: 'touch' + phase,
            touchPoints: phase === 'End' ? [] : [{ x, y }],
          })
        if (phase === 'End') return page.mouse.up()
        await page.mouse.move(x, y)
        if (phase === 'Start') await page.mouse.down()
      }
      await pointer('Start')
      await pointer('Move', 12)
      await pointer('End')
      await page.waitForTimeout(330)
      assert.ok(await prompt.isVisible(), 'A partial turn should spring back')
      await pointer('Start')
      await pointer('Move', 70)
      await frame.getByText('Let go!', { exact: true }).waitFor()
      await page.waitForTimeout(300)
      assert.deepEqual(await events(), [ready])
      await pointer('End')
      await page.keyboard.press('e')
    }
    await page.waitForFunction(() => signals.length >= 2)
    await page.keyboard.press('Enter')
    await frame.locator('#quick').click()
    await frame.locator('#back').click()
    await page.waitForTimeout(200)
    assert.deepEqual(await events(), [ready, draw])
    assert.deepEqual(await frame.evaluate(() => [localStorage.length, sessionStorage.length]), [0, 0])
    assert.deepEqual(errors, [])
    console.log('Candy Town OK', mode)
  } finally {
    await page.close()
  }
}

async function checkWhileLoading(browser, action) {
  const page = await browser.newPage({ viewport: { width: 320, height: 568 } })
  try {
    // Hold the 3D module back to prove both actions are independent of WebGL.
    let release
    const paused = new Promise((resolve) => (release = resolve))
    await page.route('**/town/three.js', async (route) => {
      await paused
      await route.continue().catch(() => {})
    })
    try {
      await page.goto('http://127.0.0.1:' + host.address().port + '/?lang=zh', { waitUntil: 'commit' })
      const frame = page.frameLocator('iframe')
      const button = frame.getByRole('button', {
        name: action === 'quick' ? 'Quick draw' : 'Back',
        exact: true,
      })
      await button.click()
      await button.click()
      await page.waitForFunction(() => signals.length)
      assert.deepEqual(await page.evaluate(() => signals), [action === 'quick' ? draw : 'mutual-town:back'])
      console.log('Candy Town OK during loading', action)
    } finally {
      release()
    }
  } finally {
    await page.close()
  }
}
await new Promise((resolve) => host.listen(4252, '127.0.0.1', resolve))
try {
  const browser = await chromium.launch({ channel: 'chrome', args: ['--enable-unsafe-swiftshader'] })
  try {
    for (const action of ['quick', 'back']) await checkWhileLoading(browser, action)
    for (const mode of ['mouse', 'touch', 'reduced']) await check(browser, mode)
  } finally {
    await browser.close()
  }
} finally {
  host.close()
}
