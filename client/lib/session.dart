part of 'main.dart';

Future<Obj> accountPost(String path, Obj body) async {
  final response = await http
      .post(
        Uri.base.resolve(path),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      )
      .timeout(Duration(seconds: path == '/auth/code' ? 30 : 10));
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            web.window.localStorage.getItem('mutual.locale') == 'zh'
                ? '退出失败，请重试。'
                : 'Could not sign out. Try again.',
          ),
        ),
      );
    }
  }
}

class _SessionGate extends StatefulWidget {
  const _SessionGate();
  @override
  State<_SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<_SessionGate> {
  Future<Obj> session() async {
    final response = await http
        .get(Uri.base.resolve('/session'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw Exception('Unavailable');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Obj;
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
      if (result.hasError)
        return Scaffold(
          body: Center(
            child: TextButton(
              onPressed: refresh,
              child: const Text('Retry · 重试'),
            ),
          ),
        );
      final info = result.data;
      if (info == null)
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      if (info['demo'] == true) return const Home();
      final String? email = info['email'];
      return Scaffold(
        body: email == null
            ? _SignIn(localMail: info['localMail'] == true, onSignedIn: refresh)
            : (info['managed'] as List).isEmpty
            ? _FirstAI(
                email: email,
                onCreate: create,
                onLogout: () => _logout(context),
              )
            : Home(email: email, initialId: selection(info['managed'])),
      );
    },
  );

  String selection(List managed) {
    final saved = web.window.sessionStorage.getItem('mutual.selected');
    return managed.contains(saved) ? saved! : managed.first as String;
  }
}

Future<void> _showConnection(
  BuildContext context,
  String handle,
  Obj value,
) async {
  final config = const JsonEncoder.withIndent('  ').convert(value);
  final zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;
  bool copied = false, manual = false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        backgroundColor: Colors.white,
        scrollable: true,
        title: Text(tr('Connect @$handle', '连接 @$handle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                'Copy this private configuration into a trusted MCP client on this computer. It is shown only once.',
                '请复制给本机可信的 MCP 客户端。配置含私密密钥，仅展示一次。',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: Icon(
                copied ? Icons.check_rounded : Icons.copy_rounded,
                size: 17,
              ),
              label: Text(
                copied
                    ? tr('Copied', '已复制')
                    : tr('Copy MCP config', '复制 MCP 配置'),
              ),
              onPressed: () async {
                try {
                  await Clipboard.setData(ClipboardData(text: config));
                  if (ctx.mounted) update(() => copied = true);
                } catch (_) {
                  if (ctx.mounted) update(() => manual = true);
                }
              },
            ),
            if (manual)
              Text(
                tr('Select the configuration below to copy.', '请在下方选中配置复制。'),
              ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(tr('Show configuration', '显示配置')),
              children: [
                SelectableText(config, style: const TextStyle(fontSize: 12)),
              ],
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
