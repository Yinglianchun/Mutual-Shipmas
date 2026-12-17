FROM node:24-bookworm-slim
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-fund --no-audit && npm cache clean --force
COPY accounts.js auth.js oauth.js oauth.html server.js sign-in.html preview.html social.js group-rooms.js guests.js guest-scene.js mcp-tools.js mcp-http.js ./
COPY world.js world-sources.js world-follow.js world-search.js world-discovery.js news-sources.js news-store.js news-images.js ./
COPY client/build/web/ ./client/build/web/
# Compress both CanvasKit variants and the entrypoint once per release.
RUN node --input-type=module <<'JS'
import {readFileSync, writeFileSync} from 'node:fs'
import {brotliCompressSync, constants} from 'node:zlib'
for (const file of ['main.dart.js', 'canvaskit/canvaskit.wasm', 'canvaskit/chromium/canvaskit.wasm']) {
  const path = 'client/build/web/' + file
  writeFileSync(path + '.br', brotliCompressSync(readFileSync(path), {
    params: { [constants.BROTLI_PARAM_QUALITY]: 10 }
  }))
}
JS
USER 10001:10001
CMD ["node", "--env-file=/run/secrets/mutual.env", "server.js", "--accounts"]
