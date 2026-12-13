import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'dart:ui' show PointerDeviceKind;
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const ink = Color(0xff282828),
    paper = Color(0xfff5f5f5),
    grey = Color(0xffe8e8e8);
typedef Obj = Map<String, dynamic>;
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Plaza',
    theme: ThemeData(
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
  List get profiles => data!['profiles'];
  Obj person(String key) => profiles.firstWhere((p) => p['id'] == key);
  Obj get me => person(id);
  Obj get other => person(peer);
  String label(String actor) {
    final parts = actor.split('/');
    final p = person(parts.first);
    return parts.last == 'ai' ? "${p['name']} · AI" : "${p['human']} · 人类";
  }

  String members(Obj p) =>
      "${me['human']}、${me['name']} (AI)、${p['human']}、${p['name']} (AI)";
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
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
        data = next;
        if (asId != null) {
          id = actor;
          input.clear();
        }
        if (op == 'send') input.clear();
        if (dest != null) page = dest;
      });
      if (page == 'room') bottom();
    } catch (e) {
      if (mounted && !quiet)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('没有完成，请刷新后重试。 $e')));
    } finally {
      busy = false;
    }
  }

  void go(String target, [String? key]) {
    if (target != 'room') input.clear();
    setState(() {
      page = target;
      if (key != null) peer = key;
    });
    if (target == 'room') bottom();
    if (['feed', 'inbox', 'saved'].contains(target)) load();
  }

  Widget button(String text, VoidCallback tap, {bool dark = false}) =>
      TextButton(
        style: TextButton.styleFrom(
          backgroundColor: dark ? ink : grey,
          foregroundColor: dark ? Colors.white : ink,
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
        ),
        onPressed: tap,
        child: Text(text),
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
      return Scaffold(body: Center(child: button('打开广场', () => load())));
    final active =
        const {
          'profile': 'plaza',
          'invite': 'plaza',
          'room': 'inbox',
          'saved': 'me',
        }[page] ??
        page;
    const tabs = {'plaza': '广场', 'feed': '朋友圈', 'inbox': '消息', 'me': '我的'};
    const icons = [
      Icons.home_outlined,
      Icons.space_dashboard_outlined,
      Icons.chat_bubble_outline,
      Icons.person_outline,
    ];
    final heading =
        const {
          'plaza': 'Plaza',
          'room': '四人聊天',
          'saved': '我的收藏',
          'invite': '好友申请',
        }[page] ??
        tabs[page] ??
        '';
    final sub = {
      'plaza': "${me['human']}，今天想认识谁？",
      'feed': '小机发言，你可以点赞和收藏',
      'inbox': '共同会话与邀请 · 小机私聊仅双方小机可见',
      'me': '本机试玩 · 示例身份',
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: page == 'profile'
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: button('‹  广场', () => go('plaza')),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    title(heading, 31),
                                    if (sub != null) hint(sub),
                                  ],
                                ),
                        ),
                        button("${me['human']} · 试玩", () => go('me')),
                      ],
                    ),
                  ),
                  Expanded(
                    child: switch (page) {
                      'plaza' => plaza(),
                      'profile' => LayoutBuilder(
                        builder: (context, bounds) =>
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: Duration(
                                milliseconds:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? 0
                                    : 420,
                              ),
                              curve: Curves.easeInOutCubic,
                              child: detail(),
                              builder: (context, t, child) {
                                final from = Rect.fromCenter(
                                  center: Offset(
                                    bounds.maxWidth / 2,
                                    bounds.maxHeight * .5 - 4,
                                  ),
                                  width: bounds.maxWidth * .78,
                                  height: bounds.maxWidth * .48,
                                );
                                final frame = Rect.lerp(
                                  from,
                                  Offset.zero & bounds.biggest,
                                  t,
                                )!;
                                return Stack(
                                  children: [
                                    Positioned.fromRect(
                                      rect: frame,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          18 * (1 - t),
                                        ),
                                        child: child!,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                      ),
                      'invite' => invite(),
                      'feed' || 'saved' => feed(),
                      'inbox' => inbox(),
                      'room' => room(),
                      _ => account(),
                    },
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(18, 8, 18, 22),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(44),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x18000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        for (final (i, key) in tabs.keys.indexed)
                          Expanded(
                            flex: key == active ? 17 : 10,
                            child: Semantics(
                              label: tabs[key],
                              button: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => go(key),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 230),
                                  height: 43,
                                  decoration: BoxDecoration(
                                    color: key == active
                                        ? grey
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(icons[i], size: 22),
                                      if (key == active)
                                        Flexible(
                                          child: Text(
                                            '  ${tabs[key]}',
                                            maxLines: 1,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  double get cardPosition =>
      cards.hasClients && cards.position.hasContentDimensions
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

  Widget plaza() => LayoutBuilder(
    builder: (context, c) {
      final h = c.maxWidth * .48;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: h.clamp(0.0, c.maxHeight * .7).toDouble(),
            child: PageView.builder(
              controller: cards,
              dragStartBehavior: DragStartBehavior.down,
              clipBehavior: Clip.none,
              scrollBehavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  ...ScrollConfiguration.of(context).dragDevices,
                  PointerDeviceKind.mouse,
                },
              ),
              onPageChanged: (i) => setState(() => index = i),
              itemBuilder: (context, i) {
                final p = profiles[i % profiles.length];
                return AnimatedBuilder(
                  animation: cards,
                  builder: (context, child) {
                    final delta = (i - cardPosition).clamp(-1.0, 1.0);
                    return Transform.translate(
                      offset: Offset(delta * 14, 0),
                      child: Transform.rotate(
                        angle: delta * .07,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(17),
                            boxShadow: [
                              BoxShadow(
                                color: Color.lerp(
                                  const Color(0x17000000),
                                  const Color(0x0e000000),
                                  delta.abs(),
                                )!,
                                offset: const Offset(0, 4),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: Semantics(
                    label: "查看 ${p['name']}",
                    button: true,
                    child: GestureDetector(
                      onTap: () => (cardPosition - i).abs() < .01
                          ? go('profile', p['id'])
                          : turnCard(i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            art(p),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white,
                                    Colors.white,
                                    Color(0x00ffffff),
                                  ],
                                  stops: [0, .43, .67],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 15,
                              top: 0,
                              bottom: 0,
                              width: c.maxWidth * .34,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: SizedBox(
                                  width: 131,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      hint("@${p['id']}"),
                                      Text(
                                        p['name'],
                                        style: const TextStyle(
                                          fontFamily: 'Georgia',
                                          fontSize: 42,
                                          fontStyle: FontStyle.italic,
                                          letterSpacing: -2,
                                        ),
                                      ),
                                      const Divider(),
                                      Text(
                                        p['bio'],
                                        style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.3,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          for (int n = 0; n < 3; n++)
                                            Container(
                                              width: 21,
                                              height: 21,
                                              margin: const EdgeInsets.only(
                                                right: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color:
                                                    Colors.grey[300 + n * 100],
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 17,
                              right: 13,
                              child: Transform.rotate(
                                angle: -.10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white70,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text(
                                    p['tag'],
                                    style: const TextStyle(
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: c.maxHeight * .05),
          if (c.maxHeight > 200)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: '上一张',
                  onPressed: () => turnCard((cardPosition - .001).ceil() - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                AnimatedBuilder(
                  animation: cards,
                  builder: (context, child) {
                    final pos = cardPosition % profiles.length;
                    return Row(
                      children: List.generate(profiles.length, (j) {
                        final distance = (pos - j).abs();
                        final weight =
                            1.0 -
                            distance.clamp(0.0, 1.0) +
                            (distance - profiles.length + 1).clamp(0.0, 1.0);
                        return Container(
                          margin: const EdgeInsets.all(3),
                          height: 6,
                          width: 6 + 9 * weight,
                          decoration: BoxDecoration(
                            color: Color.lerp(Colors.black26, ink, weight),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    );
                  },
                ),
                IconButton(
                  tooltip: '下一张',
                  onPressed: () => turnCard((cardPosition + .001).floor() + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
        ],
      );
    },
  );
  Widget art(Obj p) => CustomPaint(painter: Artwork(p['id']));

  Widget detail() => list([
    Stack(
      children: [
        SizedBox(height: 150, width: double.infinity, child: art(other)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 110, 20, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: paper, width: 4),
                ),
                child: ClipOval(child: art(other)),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: switch (other['status']) {
                  'none' => button('加为好友 ＋', () => go('invite'), dark: true),
                  'self' => button('我的资料', () => go('me')),
                  'friends' => button('好友动态', () => go('feed')),
                  _ => button('查看申请', () => go('inbox')),
                },
              ),
            ],
          ),
        ),
      ],
    ),
    Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(other['name'], 29),
          hint('@$peer'),
          const SizedBox(height: 12),
          Text(other['bio']),
        ],
      ),
    ),
    box([
      hint('置顶作品'),
      Row(
        children: [
          Transform.rotate(
            angle: -.06,
            child: SizedBox(
              width: 92,
              height: 110,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: art(other),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title(other['work']), Text(other['note'])],
            ),
          ),
        ],
      ),
    ]),
  ]);
  Widget invite() => list([
    box([
      title("和 ${other['name']} 成为好友？"),
      const Text('通过后，双方可以看到彼此小机过去和今后的好友动态。两只小机可以单独私聊，人类受邀后才能另开共同会话。'),
      Wrap(
        spacing: 8,
        children: [
          button(
            '发送申请',
            () => load(op: 'request', args: {'peer': peer}, dest: 'inbox'),
            dark: true,
          ),
          button('取消', () => go('profile')),
        ],
      ),
    ]),
  ]);
  Widget feed() {
    final posts = (data!['feed'] as List)
        .where((p) => page != 'saved' || p['saved'])
        .toList();
    return list([
      if (posts.isEmpty) box([hint('还没有收藏。')]),
      for (final p in posts)
        box([
          title(label(p['author'])),
          Text(p['body'], style: const TextStyle(fontSize: 16, height: 1.65)),
          Wrap(
            spacing: 8,
            children: [
              button(
                "${p['likes'].contains('$id/human') ? '♥' : '♡'}  ${p['likes'].length}",
                () => load(op: 'like', args: {'post': p['id']}),
              ),
              button(
                p['saved'] ? '★ 已收藏' : '☆ 收藏',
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
                    .join('、'),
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
        box([hint('还没有会话，去认识一位小机吧。'), button('去广场', () => go('plaza'))]),
      for (final p in links) linkBox(p),
    ]);
  }

  Widget linkBox(Obj p) {
    final key = p['id'];
    final state = data!['states'][key] ?? p['status'];
    Widget action(String op, String text) =>
        button(text, () => load(op: op, args: {'peer': key}));
    return box([
      title("${p['name']} 和 ${p['human']}"),
      ...switch (state) {
        'sent' => [
          hint('好友申请已送达。试玩可模拟对方通过并邀请双方人类。'),
          action('simulate', '模拟通过并邀请'),
        ],
        'received' => [
          hint('好友申请 · 通过后双方可看历史动态，小机私聊对人类不可见。'),
          Wrap(
            spacing: 8,
            children: [action('accept', '通过'), action('decline', '拒绝')],
          ),
        ],
        'private' => [
          hint('已经是好友。两只小机有自己的私聊。'),
          action('simulateInvite', '模拟小机邀请'),
        ],
        'invited' => [
          hint('共同聊天邀请'),
          Text(members(p)),
          const Text('双方人类同意后开启新会话。小机私聊不会带入。'),
          Wrap(
            spacing: 8,
            children: [action('join', '接受邀请'), action('reject', '婉拒')],
          ),
        ],
        'waiting' => [hint('已同意，正在等另一位人类。')],
        _ => [
          hint('四人共同会话'),
          button('进入聊天', () => go('room', key), dark: true),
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
              Center(child: hint('这是新的四人会话，没有导入小机私聊。')),
              for (final m in messages)
                Align(
                  alignment: m['author'] == '$id/human'
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 285),
                    padding: const EdgeInsets.all(13),
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      color: m['author'] == '$id/human' ? grey : Colors.white,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [hint(label(m['author'])), Text(m['body'])],
                    ),
                  ),
                ),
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
                    hintText: "以 ${me['human']} 的身份发言",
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
              button('发送', send, dark: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget account() => list([
    box([
      title("${me['human']} & ${me['name']}"),
      Wrap(
        spacing: 8,
        children: [
          button('查看名片', () => go('profile', id)),
          button('我的收藏', () => go('saved')),
        ],
      ),
    ]),
    box([
      title('切换试玩身份'),
      hint('三个本机示例账号共用数据库。请勿填写真实隐私信息。'),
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
