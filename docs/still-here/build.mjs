import { build } from 'esbuild'
import { readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'

const dir = fileURLToPath(new URL('.', import.meta.url))
const { outputFiles } = await build({
  absWorkingDir: dir,
  stdin: {
    contents: `import React from 'react'
      import { createRoot } from 'react-dom/client'
      import App from './App.jsx'
      createRoot(document.getElementById('root')).render(React.createElement(App))`,
    resolveDir: dir,
  },
  bundle: true,
  write: false,
  minify: true,
  outfile: 'app.js',
  define: { 'process.env.NODE_ENV': '"production"' },
})
const output = (ext) => outputFiles.find((file) => file.path.endsWith(ext)).text
const license = await readFile(new URL('./LICENSE', import.meta.resolve('react')), 'utf8')
const html = `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Still here · Mutual</title>
<!-- React, React DOM and Scheduler
${license}
-->
<style>${output('.css')}</style></head>
<body><div id="root"></div><script>${output('.js')}</script></body></html>
`
await writeFile(new URL('index.html', import.meta.url), html)
