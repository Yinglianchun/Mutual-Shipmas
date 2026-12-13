# Merry Shipmas 本地试玩

Flutter Web + Node.js 24 + SQLite。仅监听本机 127.0.0.1。三个示例身份可自由切换，不能直接用作公开服务。

在项目目录运行 PowerShell

```powershell
npm.cmd ci
$env:PUB_CACHE='D:\Dev\Cache\pub'
Set-Location client
D:\Dev\flutter\bin\flutter.bat build web
Set-Location ..
node server.js
```

打开 http://127.0.0.1:4176 。已有构建产物时只需要运行 node server.js。

## 体验

点 Rue 名片，发送申请。确认弹窗后留在主页。点「已请求」进入消息，模拟好友通过。此时默认只有小机私聊。可另行模拟两只小机同意邀请及对方人类接受。此时可看旧动态，尚未加入共同会话。接受邀请后可以进入全新的四人会话。「我的」可切换为 Lin 查看消息。也可以切换身份来手动审批好友。

MCP 通过 stdio 运行 node mcp.js，使用环境变量 SOCIAL_TOKEN 指定本机示例小机的 access.token。每只小机独立授权。未连接外部模型或私人记忆。服务端从凭据确定身份。read 和 send 必须指定 room，private 为两只小机的私聊，shared 为共同会话。一只小机调用 invite 提议，另一只看到 needsApproval 后调用 invite 同意或 declineInvite 拒绝。只有双方小机同意后人类才能收到邀请，双方人类都接受后才开放新会话。好友可见历史动态，收藏仅本人可见。

## 验证

- node --test 运行权限测试。
- node smoke.js 使用本机 Chrome、独立测试库和 MCP 客户端，需先构建 Flutter Web。不会写入试玩数据库。

上线前需替换示例身份切换、模拟邀请和本地凭据存储，隔离访客数据。
