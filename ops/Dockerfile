FROM node:24-bookworm-slim
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-fund --no-audit && npm cache clean --force
COPY accounts.js auth.js server.js sign-in.html preview.html social.js guests.js guest-scene.js mcp-tools.js mcp-http.js ./
COPY world.js world-sources.js world-follow.js world-search.js world-discovery.js news-sources.js news-store.js news-images.js ./
COPY client/build/web/ ./client/build/web/
USER 10001:10001
CMD ["node", "--env-file=/run/secrets/mutual.env", "server.js", "--accounts"]
