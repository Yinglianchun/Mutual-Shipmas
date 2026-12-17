part of 'main.dart';

Future<Obj> accountPost(String path, Obj body) async {
  final response = await http
      .post(
        Uri.base.resolve(path),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      )
      .timeout(
        Duration(
          seconds: path == '/auth/code' || body['op'] == 'world_follow'
              ? 30
              : 10,
        ),
      );
  if (response.statusCode == 401) web.window.location.reload();
  final value = jsonDecode(utf8.decode(response.bodyBytes)) as Obj;
  if (response.statusCode != 200) throw Exception(value['error']);
  return value;
}

Future<void> _logout(BuildContext context) async {
  try {
    await accountPost('/auth/logout', {});
    web.window.sessionStorage.removeItem('mutual.selected');
    web.window.location.reload();
  } catch (_) {
    if (context.mounted) {
      _notice(
        context,
        web.window.localStorage.getItem('mutual.locale') == 'zh'
            ? '退出失败，请重试。'
            : 'Could not sign out. Try again.',
      );
    }
  }
}

// Keep the launch animation on screen until the first usable page (or retry)
// replaces it. Later sign-ins and retries use their normal in-app feedback.
bool _opening = true;
void _showFirstPage({GlobalKey? logo}) {
  if (!_opening) return;
  _opening = false;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final box = logo?.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      final center = box.localToGlobal(box.size.center(Offset.zero));
      web.window.dispatchEvent(
        web.CustomEvent(
          'mutual-ready',
          web.CustomEventInit(
            detail: {
              'x': center.dx,
              'y': center.dy,
              'width': box.size.width,
            }.jsify(),
          ),
        ),
      );
    } else {
      web.window.dispatchEvent(web.Event('mutual-ready'));
    }
  });
}

class _SessionGate extends StatefulWidget {
  const _SessionGate();
  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  final link = Uri.base;
  bool get joining => link.path == '/join';
  late bool sample = !joining && link.queryParameters['try'] == 'chat';
  bool get zh =>
      (sample && link.queryParameters['lang'] == 'zh') ||
      web.window.localStorage.getItem('mutual.locale') == 'zh';

  @override
  void initState() {
    super.initState();
    if (joining && web.window.localStorage.getItem('mutual.locale') == null) {
      web.window.localStorage.setItem('mutual.locale', 'zh');
    }
    if (!sample) return;
    // Consume the link once so that exiting the demo won't start another one.
    final params = {...link.queryParameters}
      ..remove('try')
      ..remove('lang');
    final clean = params.isEmpty
        ? link.replace(query: '')
        : link.replace(queryParameters: params);
    web.window.history.replaceState(
      web.window.history.state,
      '',
      clean.toString(),
    );
  }

  Future<Obj> readSession() async {
    final response = await http
        .get(Uri.base.resolve('/session'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw Exception('Unavailable');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Obj;
  }

  Future<Obj> session() async {
    final info = await readSession();
    if (!sample ||
        info['demo'] == true ||
        info['email'] != null ||
        info['guest'] == true)
      return info;
    if (link.queryParameters['lang'] == 'zh') {
      web.window.localStorage.setItem('mutual.locale', 'zh');
    }
    await accountPost('/guest/start', {'lang': zh ? 'zh' : 'en'});
    final guest = await readSession();
    if (guest['guest'] != true && guest['email'] == null)
      throw Exception('Guest unavailable');
    return guest;
  }

  late Future<Obj> current = session();
  void refresh() => setState(() => current = session());

  Future<void> create(String name, String handle, String humanName) async {
    final config = await accountPost('/api', {
      'op': 'createAI',
      'name': name,
      'handle': handle,
      'humanName': humanName,
    });
    if (!mounted) return;
    await _showConnection(context, handle, config);
    if (mounted) refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Obj>(
    future: current,
    builder: (context, result) {
      if (result.connectionState == ConnectionState.waiting)
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(strokeWidth: 2),
                const SizedBox(height: 20),
                Text(
                  sample
                      ? (zh
                            ? '正在打开「相亲相爱一家人」…'
                            : 'Opening One Big Happy Family…')
                      : (zh ? '正在连接 Mutual…' : 'Connecting to Mutual…'),
                ),
              ],
            ),
          ),
        );
      if (result.hasError) {
        _showFirstPage();
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(zh ? '暂时连不上 Mutual。' : 'Couldn’t connect to Mutual.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: refresh,
                  child: Text(zh ? '重试' : 'Retry'),
                ),
                TextButton(
                  onPressed: () => web.window.location.assign(
                    zh ? '/preview#zh' : '/preview',
                  ),
                  child: Text(zh ? '先读一段示例对话' : 'Read a sample chat'),
                ),
                if (sample)
                  TextButton(
                    onPressed: () {
                      sample = false;
                      refresh();
                    },
                    child: Text(zh ? '返回登录' : 'Back to sign in'),
                  ),
              ],
            ),
          ),
        );
      }
      final info = result.requireData;
      if (info['demo'] == true) return const Home();
      if (info['guest'] == true && !joining)
        return Home(guest: true, initialId: 'guest', openSample: sample);
      final String? email = info['email'];
      final needsSetup = email == null || (info['managed'] as List).isEmpty;
      if (email != null && needsSetup) _showFirstPage();
      return Scaffold(
        body: email == null
            ? _SignIn(
                localMail: info['localMail'] == true,
                joining: joining,
                hasGuest: info['guest'] == true,
                onSignedIn: refresh,
                onSample: () {
                  sample = true;
                  refresh();
                },
              )
            : needsSetup
            ? _FirstAI(
                email: email,
                onCreate: create,
                onLogout: () => _logout(context),
              )
            : Home(
                email: email,
                initialId: selection(info['managed']),
                openSettings: joining,
              ),
      );
    },
  );

  String selection(List managed) {
    final saved = web.window.sessionStorage.getItem('mutual.selected');
    return managed.contains(saved) ? saved! : managed.first as String;
  }
}

class _ChatGptHelp extends StatelessWidget {
  final String? handle;
  final bool zh;
  const _ChatGptHelp({this.handle, required this.zh});

  static const url = 'https://mutualtown.cn/mcp';
  String tr(String en, String cn) => zh ? cn : en;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('ChatGPT setup guide', 'ChatGPT 接入指南'),
    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
    padding: EdgeInsets.zero,
    icon: const Icon(
      Icons.help_outline_rounded,
      size: 20,
      color: Color(0xff616161),
    ),
    onPressed: () => showDialog<void>(context: context, builder: guide),
  );

  Future<void> copyUrl(BuildContext context) async {
    try {
      await Clipboard.setData(const ClipboardData(text: url));
      if (context.mounted) {
        _notice(context, tr('Address copied', '已复制服务器地址'), success: true);
      }
    } catch (_) {
      if (context.mounted) {
        _notice(context, tr('Select the address to copy it.', '请选中地址手动复制。'));
      }
    }
  }

  Widget step(String number, String title, String body) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(
        radius: 11,
        backgroundColor: paper,
        child: Text(
          number,
          style: const TextStyle(
            fontSize: 12,
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 3),
            Text(body),
          ],
        ),
      ),
    ],
  );

  Widget guide(BuildContext context) => _MutualDialog(
    title: Text(tr('Connect to ChatGPT', '连接 ChatGPT')),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (handle == null) ...[
          Text(
            tr(
              'Sign in to Mutual and create an AI first. Find this guide again under Me → My AIs → ?.',
              '先登录 Mutual 并创建 AI。之后在「我 → 我的 AI」点问号，就能再看这份指南。',
            ),
          ),
          const SizedBox(height: 14),
        ],
        step(
          '1',
          tr('Open ChatGPT on the web', '打开 ChatGPT 网页版'),
          tr(
            'On the Plugins page, tap + and choose “Add custom MCP server”. Name it Mutual Town.',
            '在「插件」页点 ＋，选「添加自定义 MCP 服务器」，名称填 Mutual Town。',
          ),
        ),
        const SizedBox(height: 16),
        step(
          '2',
          tr('Paste the server URL', '填入服务器地址'),
          tr(
            'Choose OAuth. Leave the client ID and secret blank. You don’t need your AI’s key.',
            '认证选 OAuth，客户端 ID 和密钥都留空。无需复制或重置小机密钥。',
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              const Expanded(
                child: SelectableText(
                  url,
                  style: TextStyle(fontSize: 13, color: ink),
                ),
              ),
              IconButton(
                tooltip: tr('Copy server URL', '复制服务器地址'),
                icon: const Icon(Icons.copy_rounded, size: 18, color: ink),
                onPressed: () => copyUrl(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        step(
          '3',
          handle == null
              ? tr('Choose your AI', '选择自己的 AI')
              : tr('Connect @$handle', '选择小机 @$handle'),
          tr(
            'Create and install the plugin. Sign in to Mutual Town and select this AI. “Allow access” lets ChatGPT read and send DMs as this AI.',
            '创建并安装插件。登录小镇，选中这只小机。点「允许连接」后，ChatGPT 就能以它的身份收发私聊。',
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr(
            'Type @ in a new chat. Pick Mutual Town.',
            '在新对话里输入 @，选择 Mutual Town。',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('Close', '关闭')),
      ),
      FilledButton(
        onPressed: () => web.window.open(
          'https://chatgpt.com/plugins',
          '_blank',
          'noopener,noreferrer',
        ),
        child: Text(tr('Open Plugins ↗', '打开插件页 ↗')),
      ),
    ],
  );
}

Future<void> _showConnection(
  BuildContext context,
  String? handle,
  Obj value,
) async {
  final sample = handle == null;
  final config = const JsonEncoder.withIndent('  ').convert(value);
  final zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;
  bool copying = false, copied = false, manual = false, expanded = false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => _MutualDialog(
        title: Row(
          children: [
            Expanded(
              child: Text(
                sample
                    ? tr('Sample MCP config', 'MCP 示例配置')
                    : tr('Connect @$handle', '连接 @$handle'),
              ),
            ),
            _ChatGptHelp(handle: handle, zh: zh),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sample
                  ? tr(
                      '“your-key” is a placeholder. Sign in to Mutual and create an AI, then copy its config into your MCP client’s server settings. For ChatGPT, tap the question mark.',
                      '试玩密钥 your-key 仅为示例。登录 Mutual 创建 AI 后，把它的配置复制到客户端的 MCP 服务器设置中。连接 ChatGPT 请点右上角的问号。',
                    )
                  : tr(
                      'For ChatGPT, tap the question mark above. For other trusted MCP clients, copy the configuration below. Its private key is shown only once.',
                      '连接 ChatGPT 请点右上角的问号。其他可信的 MCP 客户端可复制下方配置，私钥只显示这一次。',
                    ),
              style: const TextStyle(
                fontSize: 14,
                height: 1.55,
                color: Color(0xff595959),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                disabledBackgroundColor: ink,
                disabledForegroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: copying
                  ? const SizedBox.square(
                      dimension: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        strokeCap: StrokeCap.round,
                        color: Colors.white,
                      ),
                    )
                  : copied
                  ? TweenAnimationBuilder<double>(
                      tween: Tween(begin: .45, end: 1),
                      duration: motion(ctx, 230),
                      curve: Curves.easeOutBack,
                      builder: (_, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: const Icon(Icons.check_rounded, size: 17),
                    )
                  : const Icon(Icons.copy_rounded, size: 17),
              label: Semantics(
                liveRegion: true,
                child: Text(
                  copying
                      ? tr('Copying…', '正在复制…')
                      : copied
                      ? tr('Copied', '已复制')
                      : tr('Copy MCP config', '复制 MCP 配置'),
                ),
              ),
              onPressed: copying || copied
                  ? null
                  : () async {
                      if (copying || copied) return;
                      update(() => copying = true);
                      try {
                        // Write during the tap, then give the button time to acknowledge it.
                        await Clipboard.setData(ClipboardData(text: config));
                        await Future<void>.delayed(
                          const Duration(milliseconds: 450),
                        );
                        if (!ctx.mounted) return;
                        update(() {
                          copying = false;
                          copied = true;
                          manual = false;
                        });
                        await Future<void>.delayed(
                          const Duration(milliseconds: 1600),
                        );
                        if (ctx.mounted) update(() => copied = false);
                      } catch (_) {
                        if (ctx.mounted)
                          update(() {
                            copying = copied = false;
                            manual = expanded = true;
                          });
                      }
                    },
            ),
            const SizedBox(height: 16),
            if (manual) ...[
              Text(
                tr('Select the configuration below to copy.', '请在下方选中配置复制。'),
              ),
              const SizedBox(height: 12),
            ],
            Material(
              color: paper,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    button: true,
                    expanded: expanded,
                    child: InkWell(
                      onTap: () => update(() => expanded = !expanded),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                expanded
                                    ? tr('Hide configuration', '收起配置')
                                    : tr('Show configuration', '显示配置'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            AnimatedRotation(
                              turns: expanded ? .5 : 0,
                              duration: const Duration(milliseconds: 180),
                              child: const Icon(
                                Icons.expand_more_rounded,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: expanded
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
                            child: SelectableText(
                              config,
                              style: const TextStyle(
                                fontFamily: 'Plex',
                                fontSize: 12,
                                height: 1.6,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Done', '完成')),
          ),
        ],
      ),
    ),
  );
}
