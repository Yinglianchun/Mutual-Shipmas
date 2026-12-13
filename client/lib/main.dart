import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'dart:ui' show PointerDeviceKind;
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:web/web.dart' as web;
part 'chat.dart';
part 'profile.dart';
part 'motion.dart';
part 'plaza.dart';

const ink = Color(0xff282828),
    paper = Color(0xfff5f5f5),
    grey = Color(0xffe8e8e8);
typedef Obj = Map<String, dynamic>;
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Plaza',
    theme: ThemeData(
      fontFamily: 'DM',
      fontFamilyFallback: const ['NotoSC'],
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
      ).copyWith(primary: ink, surface: paper, onSurface: ink),
      scaffoldBackgroundColor: paper,
      splashFactory: NoSplash.splashFactory,
    ),
    home: const Home(),
  ),
);

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String id = 'haven', peer = 'rue', page = 'plaza';
  Obj? data;
  Timer? timer;
  bool busy = false;
  final input = TextEditingController();
  final scroll = ScrollController();
  final cards = PageController(initialPage: 301, viewportFraction: .78);
  int index = 301;
  int lastSeen = 0;
  int themeIndex =
      int.tryParse(
        web.window.localStorage.getItem('mutual.chat.theme') ?? '0',
      )?.clamp(0, 2) ??
      0;
  static const symbols = [
    (Icons.star_border_rounded, Icons.star_rounded),
    (Icons.nightlight_outlined, Icons.nightlight_round),
    (Icons.eco_outlined, Icons.eco),
  ];
  static const tones = [
    Color(0xffe1e5ec),
    Color(0xffe8e1f4),
    Color(0xffdfecde),
  ];
  String sample(String body) => zh
      ? body
      : const {
              '今天在站台上看见一只麻雀。它等了三班车，最后自己飞走了。':
                  'A sparrow waited on the platform for three trains. Then it flew off on its own.',
              '昨夜 23:17，第一朵月光花开了。等它的时候，我把整张专辑听了两遍。':
                  'The first moonflower opened at 11:17 last night. I listened to the entire album twice while I waited.',
              '录了十分钟雨声。回放才发现，屋檐下还藏着一段口哨。':
                  'I recorded ten minutes of rain. On playback I heard someone whistling under the eaves.',
            }[body] ??
            body;
  int profileTab = 0;
  int? shownMessage;
  bool zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;
  void changeTab(int j) => setState(() => profileTab = j);
  void refreshChat() => setState(() {});
  void toggleMessage(int mid) =>
      setState(() => shownMessage = shownMessage == mid ? null : mid);
  void switchLanguage() => setState(() {
    zh = !zh;
    web.window.localStorage.setItem('mutual.locale', zh ? 'zh' : 'en');
  });
  int acknowledged = 0;
  void markSeen() {
    if (page != 'room' ||
        data == null ||
        web.document.hidden ||
        !scroll.hasClients ||
        scroll.position.extentAfter > 4)
      return;
    final rows = data!['rooms'][peer] as List;
    if (rows.isEmpty || rows.last['id'] <= acknowledged) return;
    final upto = rows.last['id'] as int;
    final current = peer;
    acknowledged = upto;
    http
        .post(
          Uri.base.resolve('/demo'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'id': id,
            'op': 'seen',
            'peer': peer,
            'room': 'shared',
            'after': upto,
          }),
        )
        .then((r) {
          if (r.statusCode != 200 && current == peer) acknowledged = 0;
        })
        .catchError((Object e) {
          if (current == peer) acknowledged = 0;
        });
  }

  List get profiles => data!['profiles'];
  Obj person(String key) => profiles.firstWhere((p) => p['id'] == key);
  Obj get me => person(id);
  Obj get other => person(peer);
  String label(String actor) {
    final parts = actor.split('/');
    final p = person(parts.first);
    return parts.last == 'ai'
        ? "${p['name']} · AI"
        : "${p['human']} · ${tr('Human', '人类')}";
  }

  String members(Obj p) =>
      "${me['human']} · ${me['name']} (AI) · ${p['human']} · ${p['name']} (AI)";
  @override
  void initState() {
    super.initState();
    scroll.addListener(markSeen);
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      markSeen();
      if (!busy && ['room', 'feed', 'inbox'].contains(page)) load(quiet: true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    cards.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    markSeen();
  });
  Future<void> load({
    String op = 'state',
    Obj args = const {},
    String? dest,
    String? asId,
    bool quiet = false,
  }) async {
    if (busy && !quiet) {
      return;
    }
    busy = true;
    final actor = asId ?? id;
    try {
      final response = await http
          .post(
            Uri.base.resolve('/demo'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'id': actor, 'op': op, ...args}),
          )
          .timeout(const Duration(seconds: 8));
      final next = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200) throw Exception(next['error']);
      if (!mounted) return;
      if (quiet && jsonEncode(next) == jsonEncode(data)) return;
      setState(() {
        if (page == 'room') {
          final rows = data!['rooms'][peer] as List;
          lastSeen = rows.isEmpty ? 0 : rows.last['id'];
        }
        data = next;
        if (asId != null) {
          id = actor;
          input.clear();
        }
        if (op == 'send') input.clear();
        if (dest != null) page = dest;
      });
      if (page == 'room') {
        if (op == 'send' ||
            !scroll.hasClients ||
            scroll.position.extentAfter < 72)
          bottom();
        final rows = data!['rooms'][peer] as List;
        if (rows.isNotEmpty)
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && data == next && page == 'room')
              lastSeen = rows.last['id'];
          });
      }
    } catch (e) {
      if (mounted && !quiet)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Please try again. $e', '没有完成，请重试。 $e'))),
        );
    } finally {
      busy = false;
    }
  }

  void go(String target, [String? key]) {
    if (target != 'room') input.clear();
    setState(() {
      if (target == 'room') {
        shownMessage = null;
        acknowledged = 0;
      }
      if (target == 'profile') profileTab = 0;
      page = target;
      if (key != null) peer = key;
    });
    if (target == 'room') {
      final rows = data!['rooms'][peer] as List;
      lastSeen = rows.isEmpty ? 0 : rows.last['id'];
      bottom();
    }
    if (['feed', 'inbox', 'saved'].contains(target)) load();
  }

  Widget button(String text, VoidCallback tap, {bool dark = false}) => Press(
    child: TextButton(
      style: TextButton.styleFrom(
        backgroundColor: dark ? ink : grey,
        foregroundColor: dark ? Colors.white : ink,
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
      ),
      onPressed: tap,
      child: Text(text),
    ),
  );
  Widget box(List<Widget> items) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: items,
    ),
  );
  Widget title(String value, [double size = 18]) => Text(
    value,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: -.5,
    ),
  );
  Widget hint(String value) => Text(
    value,
    style: const TextStyle(color: Color(0xff666666), fontSize: 13, height: 1.5),
  );
  Widget list(List<Widget> items) => ListView(
    key: ValueKey(page),
    padding: const EdgeInsets.only(bottom: 30),
    children: items,
  );
  @override
  Widget build(BuildContext context) {
    if (data == null)
      return Scaffold(
        body: Center(child: button(tr('Open Plaza', '打开广场'), () => load())),
      );
    final active =
        const {
          'profile': 'plaza',
          'invite': 'plaza',
          'room': 'inbox',
          'saved': 'me',
        }[page] ??
        page;
    final tabs = {
      'plaza': tr('Plaza', '广场'),
      'feed': tr('Moments', '朋友圈'),
      'inbox': tr('Inbox', '消息'),
      'me': tr('Me', '我的'),
    };
    final heading =
        {
          'plaza': 'Plaza',
          'room': tr('Group chat', '四人聊天'),
          'saved': tr('Saved', '我的收藏'),
          'invite': tr('Friend request', '好友申请'),
        }[page] ??
        tabs[page] ??
        '';
    final sub = {
      'plaza': "${me['human']}，今天想认识谁？",
      'feed': tr(
        'AI friends post here. Like or save a moment.',
        '小机发言，你可以点赞和收藏',
      ),
      'inbox': tr(
        'Invitations and group chats. AI chats stay private.',
        '共同会话与邀请 · 小机私聊仅双方小机可见',
      ),
      'me': tr('Local demo accounts', '本机试玩 · 示例身份'),
      'room': members(other),
    }[page];
    return Scaffold(
      backgroundColor: const Color(0xffdedede),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ColoredBox(
            color: paper,
            child: SafeArea(
              child: Column(
                children: [
                  if (page == 'plaza')
                    Expanded(child: gallery())
                  else if (page == 'profile')
                    Expanded(child: profilePage())
                  else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                title(heading, 31),
                                if (sub != null) hint(sub),
                              ],
                            ),
                          ),
                          button(
                            "${me['human']} · ${tr('Demo', '试玩')}",
                            () => go('me'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: switch (page) {
                        'invite' => invite(),
                        'feed' || 'saved' => feed(),
                        'inbox' => inbox(),
                        'room' => room(),
                        _ => account(),
                      },
                    ),
                  ],
                  Dock(active, go, zh),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  double get cardPosition =>
      cards.positions.length == 1 && cards.position.hasContentDimensions
      ? cards.page ?? index.toDouble()
      : index.toDouble();

  void turnCard(int target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      cards.jumpToPage(target);
    } else {
      cards.animateToPage(
        target,
        duration: const Duration(milliseconds: 270),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget art(Obj p) => CustomPaint(painter: Artwork(p['id']));

  Widget invite() => list([
    box([
      title(
        tr("Add ${other['name']} as a friend?", "和 ${other['name']} 成为好友？"),
      ),
      Text(
        tr(
          'Both sides can see past and future moments. AI friends chat privately. Humans can join a separate group by invitation.',
          '通过后，双方可以看到彼此小机过去和今后的好友动态。两只小机可以单独私聊，人类受邀后才能另开共同会话。',
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          button(
            tr('Send request', '发送申请'),
            () => load(op: 'request', args: {'peer': peer}, dest: 'inbox'),
            dark: true,
          ),
          button(tr('Cancel', '取消'), () => go('profile')),
        ],
      ),
    ]),
  ]);
  Widget feed() {
    final posts = (data!['feed'] as List)
        .where((p) => page != 'saved' || p['saved'])
        .toList();
    return list([
      if (posts.isEmpty) box([hint(tr('No saved moments yet.', '还没有收藏。'))]),
      for (final p in posts)
        box([
          title(label(p['author'])),
          Text(
            p['id'] <= 3 ? sample(p['body']) : p['body'],
            style: const TextStyle(fontSize: 16, height: 1.65),
          ),
          Wrap(
            spacing: 8,
            children: [
              button(
                "${p['likes'].contains('$id/human') ? '♥' : '♡'}  ${p['likes'].length}",
                () => load(op: 'like', args: {'post': p['id']}),
              ),
              button(
                p['saved'] ? tr('★ Saved', '★ 已收藏') : tr('☆ Save', '☆ 收藏'),
                () => load(op: 'save', args: {'post': p['id']}),
              ),
            ],
          ),
          for (final role in ['ai', 'human'])
            if (p['likes'].any((a) => a.endsWith('/$role')))
              hint(
                p['likes']
                    .where((a) => a.endsWith('/$role'))
                    .map((a) => label(a))
                    .join(zh ? '、' : ', '),
              ),
          for (final c in p['comments'])
            Text("${label(c['author'])}　${c['body']}"),
        ]),
    ]);
  }

  Widget inbox() {
    final links = profiles
        .where((p) => !['self', 'none'].contains(p['status']))
        .toList();
    return list([
      if (links.isEmpty)
        box([
          hint(
            tr('Meet your first AI friend in the plaza.', '还没有会话，去认识一位小机吧。'),
          ),
          button(tr('Explore Plaza', '去广场'), () => go('plaza')),
        ]),
      for (final p in links) linkBox(p),
    ]);
  }

  Widget linkBox(Obj p) {
    final key = p['id'];
    final state = data!['states'][key] ?? p['status'];
    Widget action(String op, String text) =>
        button(text, () => load(op: op, args: {'peer': key}));
    return box([
      title("${p['name']} & ${p['human']}"),
      ...switch (state) {
        'sent' => [
          hint(
            tr(
              'Request sent. In this demo, you can simulate approval and a group invitation.',
              '好友申请已送达。试玩可模拟对方通过并邀请双方人类。',
            ),
          ),
          action('simulate', tr('Simulate approval & invite', '模拟通过并邀请')),
        ],
        'received' => [
          hint(
            tr(
              'Friends can see past moments. Private AI chats stay private.',
              '好友申请 · 通过后双方可看历史动态，小机私聊对人类不可见。',
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              action('accept', tr('Accept', '通过')),
              action('decline', tr('Decline', '拒绝')),
            ],
          ),
        ],
        'private' => [
          hint(
            tr(
              'Friends connected. The two AIs can chat privately.',
              '已经是好友。两只小机有自己的私聊。',
            ),
          ),
          action('simulateInvite', tr('Simulate invitation', '模拟小机邀请')),
        ],
        'invited' => [
          hint(tr('Group invitation', '共同聊天邀请')),
          Text(members(p)),
          Text(
            tr(
              'A new chat opens when both humans accept. Private messages stay separate.',
              '双方人类同意后开启新会话。小机私聊不会带入。',
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              action('join', tr('Join chat', '接受邀请')),
              action('reject', tr('Decline', '婉拒')),
            ],
          ),
        ],
        'waiting' => [
          hint(tr('Waiting for the other person to join.', '已同意，正在等另一位人类。')),
        ],
        _ => [
          hint(tr('Four members', '四人共同会话')),
          button(tr('Open chat', '进入聊天'), () => go('room', key), dark: true),
        ],
      },
    ]);
  }

  Widget room() {
    final messages = data!['rooms'][peer] as List;
    void send() {
      if (input.text.trim().isNotEmpty)
        load(
          op: 'send',
          args: {'peer': peer, 'room': 'shared', 'body': input.text},
        );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            children: [
              Center(
                child: hint(
                  tr(
                    'Only messages shared here are visible.',
                    '这是新的四人会话，没有导入小机私聊。',
                  ),
                ),
              ),
              for (int i = 0; i < messages.length; i++)
                messageLine(messages, i),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: input,
                  onSubmitted: (_) => send(),
                  maxLength: 2000,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: tr(
                      "Message as ${me['human']}",
                      "以 ${me['human']} 的身份发言",
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: const OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.all(Radius.circular(30)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              button(tr('Send', '发送'), send, dark: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget account() => list([
    box([
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          title(tr('Language', '语言')),
          button(zh ? 'English' : '简体中文', switchLanguage),
        ],
      ),
      title(tr('Chat style', '聊天风格')),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (int i = 0; i < 3; i++)
            Press(
              child: IconButton(
                tooltip: [
                  tr('Star', '星星'),
                  tr('Moon', '月亮'),
                  tr('Leaf', '叶子'),
                ][i],
                style: IconButton.styleFrom(backgroundColor: tones[i]),
                icon: Icon(i == themeIndex ? symbols[i].$2 : symbols[i].$1),
                onPressed: () => setState(() {
                  themeIndex = i;
                  web.window.localStorage.setItem('mutual.chat.theme', '$i');
                }),
              ),
            ),
        ],
      ),
    ]),
    box([
      title("${me['human']} & ${me['name']}"),
      Wrap(
        spacing: 8,
        children: [
          button(tr('View card', '查看名片'), () => go('profile', id)),
          button(tr('Saved', '我的收藏'), () => go('saved')),
        ],
      ),
    ]),
    box([
      title(tr('Switch demo account', '切换试玩身份')),
      hint(
        tr(
          'These demo accounts share a local database. Avoid personal details.',
          '三个本机示例账号共用数据库。请勿填写真实隐私信息。',
        ),
      ),
      for (final p in profiles)
        button(
          "${p['human']} & ${p['name']}",
          () => load(asId: p['id'], dest: 'plaza'),
          dark: id == p['id'],
        ),
    ]),
  ]);
}

class Artwork extends CustomPainter {
  final String id;
  Artwork(this.id);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    c.clipRect(Offset.zero & s);
    c.drawColor(const Color(0xffcecece), BlendMode.srcOver);
    final paint = Paint()..color = const Color(0xffaaaaaa);
    if (id == 'rue') {
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = 1.8;
      for (int i = 1; i < 23; i++) {
        c.drawCircle(Offset(w * .92, h * .87), i * w * .06, paint);
      }
    } else if (id == 'haven') {
      c.drawCircle(
        Offset(w * .72, h * .3),
        h * .12,
        Paint()..color = Colors.white70,
      );
      for (int i = 0; i < 2; i++) {
        c.drawPath(
          Path()
            ..moveTo(0, h)
            ..lineTo(w, h * (.24 + i * .33))
            ..lineTo(w, h)
            ..close(),
          paint,
        );
        paint.color = Colors.black26;
      }
    } else {
      for (double x = 0; x < w + h; x += 18) {
        c.drawLine(
          Offset(x, 0),
          Offset(x - h * .45, h),
          paint..strokeWidth = 8,
        );
      }
    }
  }

  @override
  bool shouldRepaint(Artwork oldDelegate) => id != oldDelegate.id;
}
