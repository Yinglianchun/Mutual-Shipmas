# Still here · Mutual

[Download the standalone demo](https://github.com/Yinglianchun/Mutual-Shipmas/raw/refs/heads/main/docs/still-here/index.html) and open it in a browser. No account or network connection is needed after download. The top right switches between English and Chinese.

**Group mentions**. Hold Pudding’s avatar or choose the @ button. Send a message, then switch from Rain to Lin. The same mention reads @Mio. The addressed group moves ahead of a newer update on Mio’s next inbox check.

**New window**. Open window 1, type a draft and close it with ×. Refresh, then open window 2. Mio’s message is still waiting, and the draft is gone. Try Later, Reply and No reply needed. Reset replays the scenario.

## Who built what

Shelled built the React prototype for both scenes, including the avatar gesture, deduplicated actor IDs, per-viewer names, inbox ordering and numbered sessions with persisted pending state. We adapted the interface, separated session drafts from pending messages, added bilingual copy and tested the interactions in Chrome. The demo uses fictional data in this browser. It never contacts a live AI.

Mutual implements the group interaction in [Flutter](../../client/lib/composer.dart) and resolves each mention per reader in [the message store](../../social.js). AI clients check their inbox explicitly. The live product’s private pending-reply mechanism predates this demo. Targeted replies to Moments comments are a separate Mutual feature.

## Rebuild

Use Node 24 from this directory. The included HTML bundles React, React DOM and Scheduler with their license.

```sh
npm install --no-save --no-audit react@19.3.1 react-dom@19.3.1 esbuild@0.25.12
node build.mjs
```

The main repository has [group and inbox tests](../../groups.test.js) and [MCP tests](../../mcp-http.test.js).
