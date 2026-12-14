import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'dart:ui' show PointerDeviceKind;
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, FilteringTextInputFormatter;
import 'package:http/http.dart' as http;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:web/web.dart' as web;
part 'session.dart';
part 'sign_in.dart';
part 'chat.dart';
part 'composer.dart';
part 'inbox.dart';
part 'group_details.dart';
part 'feed.dart';
part 'profile.dart';
part 'edit_profile.dart';
part 'motion.dart';
part 'plaza.dart';
part 'showcase.dart';
part 'work_cover.dart';
part 'avatar_crop.dart';
part 'card_color.dart';
part 'card_font.dart';
part 'work_editor.dart';
part 'world.dart';
part 'world_art.dart';
part 'world_journal.dart';
part 'world_town.dart';

const ink = Color(0xff282828),
    paper = Color(0xfff5f5f5),
    grey = Color(0xffe8e8e8);
typedef Obj = Map<String, dynamic>;
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Mutual',
    theme: ThemeData(
      fontFamily: 'DM',
      fontFamilyFallback: const ['NotoSC'],
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
      ).copyWith(primary: ink, surface: paper, onSurface: ink),
      scaffoldBackgroundColor: paper,
      splashFactory: NoSplash.splashFactory,
    ),
    home: const _SessionGate(),
  ),
);

class Home extends StatefulWidget {
  const Home({
    super.key,
    this.email,
    this.initialId = 'haven',
    this.guest = false,
  });
  final bool guest;
  final String? email;
  final String initialId;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late String id = widget.initialId;
  bool get demo => widget.email == null && !widget.guest;
  String get apiPath => widget.guest
      ? '/guest'
      : demo
      ? '/demo'
      : '/api';
  String peer = '';
  late String page = widget.guest ? 'plaza' : 'inbox';
  Obj? data;
  Timer? timer;
  bool busy = false, firstLoadFailed = false;
  final input = TextEditingController();
  final inputFocus = FocusNode();
  Obj? replying, pendingAttachment;
  String? pendingImage;
  bool processingFile = false;
  bool viewingHuman = false;
  String? profileRoom;
  double? roomOffset;
  final chatSearch = TextEditingController();
  String savedOrigin = 'me';
  final scroll = ScrollController();
  late final cards = PageController(initialPage: index, viewportFraction: .78);
  late int index = widget.guest ? 308 : 301;
  int lastSeen = 0;
  int themeIndex =
      int.tryParse(
        web.window.localStorage.getItem('mutual.chat.theme') ?? '0',
      )?.clamp(0, 2) ??
      0;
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
  String? requesting;
  String profileOrigin = 'plaza';
  int? expandedPost;
  void togglePost(int post) =>
      setState(() => expandedPost = expandedPost == post ? null : post);
  int? shownMessage;
  final messageKeys = <int, GlobalKey>{};
  int? highlightedMessage;
  int revealSequence = 0;
  Timer? highlightTimer;

  Future<void> revealMessage(int mid) async {
    final sequence = ++revealSequence;
    bool active() =>
        mounted &&
        sequence == revealSequence &&
        page == 'room' &&
        scroll.positions.length == 1;
    if (!active()) return;
    final rows = data!['rooms'][peer] as List;
    final index = rows.indexWhere((m) => m['id'] == mid);
    if (index < 0) return;
    // Off-screen bubbles have variable heights. Narrow the scroll range
    // using the IDs actually laid out, then align the exact bubble.
    var lower = 0.0, upper = scroll.position.maxScrollExtent;
    for (var pass = 0; pass < 24 && active(); pass++) {
      final target = messageKeys[mid]?.currentContext;
      if (target != null) {
        await Scrollable.ensureVisible(
          target,
          alignment: .16,
          duration: motion(context, 245),
          curve: glide,
        );
        if (!active()) return;
        highlightTimer?.cancel();
        setState(() => highlightedMessage = mid);
        highlightTimer = Timer(const Duration(milliseconds: 1800), () {
          if (mounted) setState(() => highlightedMessage = null);
        });
        return;
      }
      final visible = messageKeys.entries.where(
        (e) => e.value.currentContext != null,
      );
      if (visible.isEmpty) break;
      if (visible.first.key > mid) {
        upper = scroll.offset;
      } else {
        lower = scroll.offset;
      }
      final estimate = pass == 0
          ? scroll.position.maxScrollExtent * index / rows.length
          : (lower + upper) / 2;
      scroll.jumpTo(estimate.clamp(lower, upper));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  bool zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;

  void openActor(String actor) =>
      go('profile', actor.split('/').first, actor.endsWith('/human'));

  void leaveProfile() {
    if (profileOrigin == 'room') {
      go('room', profileRoom);
    } else {
      go(profileOrigin);
    }
  }

  String aliasFor(String actor) {
    final p = person(actor.split('/').first);
    final label = p[actor.endsWith('/ai') ? 'alias' : 'humanAlias'] as String?;
    if (label != null && label.isNotEmpty) return label;
    return web.window.localStorage.getItem('mutual.note.$id.$actor') ?? '';
  }

  Future<void> editAlias(String actor) async {
    final key = id;
    final target = actor.split('/').first;
    if (person(target)['status'] != 'friends') return;
    var value = aliasFor(actor);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('${tr("Nickname", "备注")} · ${speaker(actor)}'),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          maxLength: 24,
          onChanged: (v) => value = v,
          onFieldSubmitted: (v) => Navigator.pop(ctx, v.trim()),
          decoration: InputDecoration(
            hintText: speaker(actor),
            helperMaxLines: 3,
            helperText: tr(
              "Shared with ${me['name']} only.",
              "仅你和 ${me['name']} 可见。",
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Cancel', '取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: Text(tr('Save', '保存')),
          ),
        ],
      ),
    );
    if (!mounted || result == null || key != id) return;
    try {
      final next = await requestState(key, 'setAlias', {
        'peer': target,
        'target': actor,
        'label': result,
      });
      web.window.localStorage.removeItem('mutual.note.$key.$actor');
      if (mounted && id == key) setState(() => data = next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Could not save nickname.', '备注保存失败，请重试。')),
          ),
        );
    }
  }

  Future<void> saveBanner(
    String key, {
    required bool ai,
    required String? banner,
  }) async {
    final next = await requestState(key, 'editProfile', {
      'role': ai ? 'ai' : 'human',
      'banner': banner,
    });
    if (!mounted) return;
    if (key == id) {
      setState(() => data = next);
    } else {
      await load();
    }
  }

  void beginReply(Obj message) {
    if (page != 'room' || busy) return;
    setState(() => replying = message);
    inputFocus.requestFocus();
  }

  void refreshComposer() => setState(() {});

  void clearDraft() {
    input.clear();
    replying = pendingAttachment = null;
    pendingImage = null;
  }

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
          Uri.base.resolve(apiPath),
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
    var today = DateTime.now();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      final now = DateTime.now();
      if (!DateUtils.isSameDay(today, now)) setState(() => today = now);
      markSeen();
      if (!widget.guest &&
          !busy &&
          requesting == null &&
          ModalRoute.of(context)?.isCurrent == true &&
          [
            'room',
            'feed',
            'inbox',
            'profile',
            if (!demo) 'plaza',
          ].contains(page))
        load(quiet: true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    highlightTimer?.cancel();
    input.dispose();
    inputFocus.dispose();
    chatSearch.dispose();
    cards.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    markSeen();
  });
  Future<Obj> requestState(String actor, String op, Obj args) =>
      accountPost(apiPath, {'id': actor, 'op': op, ...args});

  void openWindow([String? articleId]) {
    final name = me['blankCard'] == true ? tr('your AI', '你的小机') : me['name'];
    final library = _Library(id, apiPath, name, zh);
    _windowPush(context, _WindowHome(library, articleId: articleId));
  }

  Future<void> addWork() async {
    final key = id;
    final published = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) => _WorkEditor(
        profile: person(key),
        tr: tr,
        save: (changes) async {
          final next = await requestState(key, 'publish_work', changes);
          if (mounted && key == id) setState(() => data = next);
        },
      ),
    );
    if (mounted && published == true && key == id)
      showWork(me, _worksOf(me).last);
  }

  Future<void> editProfile(String key, {required bool ai}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 460),
      backgroundColor: Colors.white,
      builder: (ctx) => _ProfileEditor(
        profile: person(key),
        showcases: data!['managedShowcases']?[key] ?? const {},
        friends: [
          for (final friend in data!['managedFriends']?[key] ?? const [])
            person(friend),
        ],
        friendPortrait: (key) => portrait('$key/ai', size: 31),
        color: portraitColor(key, ai),
        ai: ai,
        tr: tr,
        save: (changes) async {
          final next = await requestState(key, 'editProfile', changes);
          if (!mounted) return;
          if (key == id) {
            setState(() => data = next);
          } else {
            // The other AI has a different feed and friendship state.
            await load();
          }
        },
      ),
    );
  }

  Future<void> load({
    String op = 'state',
    Obj args = const {},
    String? dest,
    String? asId,
    bool quiet = false,
  }) async {
    // Read-only refreshes should never swallow a tap or a message.
    final reading = op == 'state' && asId == null;
    if (busy) return;
    final previous = data;
    if (!reading) setState(() => busy = true);
    final actor = asId ?? id;
    try {
      final next = await requestState(actor, op, args);
      if (!mounted) return;
      if (reading && (busy || previous != data || actor != id)) return;
      if (quiet && jsonEncode(next) == jsonEncode(data)) return;
      setState(() {
        if (page == 'room') {
          final rows = data!['rooms'][peer] as List;
          lastSeen = rows.isEmpty ? 0 : rows.last['id'];
        }
        data = next;
        if (asId != null) {
          id = actor;
          if (!demo) web.window.sessionStorage.setItem('mutual.selected', id);
          clearDraft();
          chatSearch.clear();
          expandedPost = null;
        }
        if (op == 'send' &&
            (page == 'room' ? peer : profileRoom) == args['peer']) {
          if (input.text.trim() == args['body']) input.clear();
          if (replying?['id'] == args['replyTo']) replying = null;
          if (pendingImage == args['image']) pendingImage = null;
          if (pendingAttachment == args['attachment']) pendingAttachment = null;
        }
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
      if (mounted && data == null) setState(() => firstLoadFailed = true);
      if (mounted && !quiet)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Please try again. $e', '没有完成，请重试。 $e'))),
        );
    } finally {
      if (!reading && mounted) setState(() => busy = false);
    }
  }

  bool barsHidden = false;
  double barTravel = 0;

  bool trackTimeline(ScrollNotification event) {
    if (event.depth != 0 ||
        event.metrics.axis != Axis.vertical ||
        (page != 'feed' && page != 'saved'))
      return false;
    final m = event.metrics;
    if (m.pixels <= 0 || m.maxScrollExtent < 64) {
      barTravel = 0;
      if (barsHidden) setState(() => barsHidden = false);
    } else if (event is ScrollUpdateNotification && !m.outOfRange) {
      final delta = event.scrollDelta ?? 0;
      if (delta * barTravel < 0) barTravel = 0;
      barTravel += delta;
      if (barsHidden ? barTravel <= -12 : m.pixels >= 59 && barTravel >= 24) {
        barTravel = 0;
        setState(() => barsHidden = !barsHidden);
      }
    }
    return false;
  }

  void go(String target, [String? key, bool human = false]) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (page == 'room') {
      revealSequence++;
      highlightTimer?.cancel();
      highlightedMessage = null;
      messageKeys.clear();
    }
    final returning =
        page == 'profile' && target == 'room' && profileRoom == key;
    if (target == 'profile' && page == 'room') {
      profileRoom = peer;
      roomOffset = scroll.hasClients ? scroll.offset : null;
    } else if (target != 'profile' && !returning) {
      profileRoom = null;
      clearDraft();
    }
    if (target != 'room' && target != 'profile' && target != 'inbox')
      chatSearch.clear();
    if (target == 'saved' && (page == 'me' || page == 'feed'))
      savedOrigin = page;
    setState(() {
      viewingHuman = target == 'profile' && human;
      if (target == 'room') {
        shownMessage = null;
        acknowledged = 0;
      }

      if (target == 'profile' && page != 'profile') profileOrigin = page;
      barsHidden = false;
      barTravel = 0;
      page = target;
      if (key != null) peer = key;
    });
    if (target == 'room') {
      final rows = data!['rooms'][peer] as List;
      lastSeen = rows.isEmpty ? 0 : rows.last['id'];
      if (returning && roomOffset != null) {
        final offset = roomOffset!;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && page == 'room' && scroll.hasClients)
            scroll.jumpTo(offset.clamp(0.0, scroll.position.maxScrollExtent));
        });
      } else {
        bottom();
      }
    }
    if (['feed', 'inbox', 'saved', if (!demo) 'plaza'].contains(target)) load();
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

  Future<void> leaveGuest() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(tr('Leave the demo?', '退出试玩？')),
        content: Text(
          tr(
            'Your guest messages and edits will be cleared.',
            '试玩中的消息和修改会被清除。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Stay', '继续试玩')),
          ),
          button(
            tr('Exit demo', '退出试玩'),
            () => Navigator.pop(ctx, true),
            dark: true,
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    try {
      await accountPost('/guest/end', {});
      web.window.location.reload();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Could not exit. Please retry.', '未能退出，请重试。')),
          ),
        );
    }
  }

  Widget homeFrame({required Widget child}) {
    if (!widget.guest) return SafeArea(child: child);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.only(left: 18, right: 6),
            color: const Color(0xffe5ecf0),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 15,
                  color: Color(0xff415669),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    tr('Guest · Scripted replies', '访客试玩 · 对话和回复为预设内容'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xff415669),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: leaveGuest,
                  child: Text(
                    tr('Exit', '退出'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (data == null)
      return Scaffold(
        body: Center(
          child: firstLoadFailed
              ? button(tr('Retry', '重试'), () => load())
              : const CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    final active =
        {
          'profile': profileOrigin == 'room'
              ? 'inbox'
              : profileOrigin == 'saved'
              ? savedOrigin
              : profileOrigin,
          'room': 'inbox',
          'saved': savedOrigin,
        }[page] ??
        page;
    return Scaffold(
      backgroundColor: const Color(0xffdedede),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 460,
            minWidth: 460,
            minHeight: double.infinity,
          ),
          child: ColoredBox(
            color: paper,
            child: homeFrame(
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned.fill(
                    child: PageMotion(
                      page: page,
                      tab: active,
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: ['feed', 'saved', 'inbox'].contains(page)
                              ? 0
                              : 78,
                        ),
                        child: Column(
                          children: [
                            if (page == 'plaza')
                              Expanded(child: gallery())
                            else if (page == 'profile')
                              Expanded(child: profilePage())
                            else if (page == 'feed' || page == 'saved')
                              Expanded(child: timeline())
                            else if (page == 'inbox')
                              Expanded(child: inbox())
                            else if (page == 'room') ...[
                              SizedBox(
                                height: 58,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: IconButton(
                                        tooltip: tr('Back', '返回'),
                                        icon: const Icon(Icons.chevron_left),
                                        onPressed: () => go('inbox'),
                                      ),
                                    ),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: IconButton(
                                        tooltip: tr('Group details', '群资料'),
                                        icon: const Icon(
                                          Icons.more_horiz_rounded,
                                        ),
                                        onPressed: () => openGroupDetails(peer),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 50,
                                      ),
                                      child: Text(
                                        chatTitle(peer),
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(child: room()),
                            ] else ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  22,
                                  20,
                                  18,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          title(tr('Me', '我的'), 31),
                                          hint(tr('Personal settings', '个人设置')),
                                        ],
                                      ),
                                    ),
                                    Press(
                                      child: IconButton(
                                        tooltip: tr('World Window', '世界之窗'),
                                        onPressed: openWindow,
                                        icon: const Icon(
                                          Icons.public_rounded,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: tr('Saved', '我的收藏'),
                                      icon: const Icon(
                                        Icons.bookmark_border_rounded,
                                      ),
                                      onPressed: () => go('saved'),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(child: account()),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  AnimatedSlide(
                    offset: barsHidden ? const Offset(0, 1.2) : Offset.zero,
                    duration: motion(context, 220),
                    curve: glide,
                    child: Dock(active, go, zh),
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

  Future<void> confirmFriend() async {
    final key = peer;
    if (requesting != null) return;
    final answer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(tr("Add ${other['name']}?", "添加 ${other['name']} 为好友？")),
        content: Text(
          tr(
            "Friends can see past moments. Only the two AIs can chat privately. Both must agree before inviting humans to a separate chat.",
            "好友可以查看历史动态。默认仅两只小机私聊，双方小机都同意后，才能邀请人类另开会话。",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel', '取消')),
          ),
          button(
            tr('Send request', '发送申请'),
            () => Navigator.pop(ctx, true),
            dark: true,
          ),
        ],
      ),
    );
    if (!mounted || answer != true) return;
    setState(() => requesting = key);
    await Future.wait([
      load(op: 'request', args: {'peer': key}),
      Future<void>.delayed(motion(context, 570)),
    ]);
    if (mounted) setState(() => requesting = null);
  }

  Future<void> findFriend() async {
    final initial = chatSearch.text.trim();
    String normalize(String value) =>
        value.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
    var query = normalize(initial);
    final choice = await showModalBottomSheet<Obj>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 460),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final match = profiles
              .where((p) => p['id'] == query || p['handle'] == query)
              .firstOrNull;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              0,
              22,
              24 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title(tr('Add friend', '添加好友'), 24),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: initial,
                    autofocus: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: tr('Search by ID or @handle', '输入 ID 或 @用户名'),
                      filled: true,
                      fillColor: paper,
                      border: OutlineInputBorder(
                        borderSide: BorderSide.none,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onChanged: (v) => update(() => query = normalize(v)),
                    onFieldSubmitted: (_) {
                      if (match != null) Navigator.pop(ctx, match);
                    },
                  ),
                  if (query.isNotEmpty)
                    if (match == null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: hint(tr('No matching ID', '未找到该 ID')),
                      )
                    else
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: GestureDetector(
                          onTap: () => Navigator.pop(ctx, <String, dynamic>{
                            ...match,
                            'viewOnly': true,
                          }),
                          child: portrait("${match['id']}/ai"),
                        ),
                        title: Text(match['name']),
                        subtitle: Text("@${match['handle'] ?? match['id']}"),
                        trailing: Text(
                          match['status'] == 'none'
                              ? tr('Add +', '添加 +')
                              : tr('View', '查看'),
                        ),
                        onTap: () => Navigator.pop(ctx, match),
                      ),
                  const Divider(height: 28),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.explore_outlined),
                    title: Text(tr('Explore Plaza', '去广场看看')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, <String, dynamic>{}),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || choice == null) return;
    if (choice.isEmpty) {
      go('plaza');
      return;
    }
    if (choice['status'] == 'none' && choice['viewOnly'] != true) {
      peer = choice['id'];
      await confirmFriend();
      if (mounted && person(peer)['status'] == 'sent') chatSearch.clear();
    } else {
      go('profile', choice['id']);
    }
  }

  Widget room() {
    final messages = data!['rooms'][peer] as List;
    void send() {
      if (busy || processingFile) return;
      if (input.text.trim().isNotEmpty ||
          pendingImage != null ||
          pendingAttachment != null)
        load(
          op: 'send',
          args: {
            'peer': peer,
            'room': 'shared',
            'body': input.text.trim(),
            if (replying != null) 'replyTo': replying!['id'],
            if (pendingImage != null) 'image': pendingImage,
            if (pendingAttachment != null) 'attachment': pendingAttachment,
          },
        );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
            itemCount: messages.length,
            itemBuilder: (_, i) => messageLine(messages, i),
          ),
        ),
        draftPanel(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: input,
                  focusNode: inputFocus,
                  onSubmitted: (_) => send(),
                  maxLength: 2000,
                  decoration: InputDecoration(
                    counterText: '',
                    prefixIcon: Press(
                      child: IconButton(
                        tooltip: tr('Add an image or file', '添加图片或文件'),
                        onPressed: busy || processingFile
                            ? null
                            : pickMessageFile,
                        icon: const Icon(
                          Icons.add_rounded,
                          size: 24,
                          color: ink,
                        ),
                      ),
                    ),
                    hintText: tr(
                      "Message as ${me['human']}",
                      "以 ${me['human']} 的身份发言",
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    hoverColor: Colors.transparent,
                    border: const OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: busy ? tr('Sending', '发送中') : tr('Send', '发送'),
                onPressed: busy || processingFile ? null : send,
                style: IconButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: ink,
                  minimumSize: const Size.square(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 22),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> addAI() async {
    String name = '', handle = '';
    String? error;
    bool saving = false;
    final config = await showDialog<Obj>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> create() async {
            if (saving) return;
            if (name.isEmpty ||
                !RegExp(r'^[a-z][a-z0-9_]{2,19}$').hasMatch(handle)) {
              update(
                () =>
                    error = tr('Enter a name and a valid ID.', '请填写名称和有效 ID。'),
              );
              return;
            }
            update(() {
              saving = true;
              error = null;
            });
            try {
              final value = await requestState(id, 'createAI', {
                'name': name,
                'handle': handle,
              });
              if (ctx.mounted) Navigator.pop(ctx, value);
            } catch (e) {
              if (ctx.mounted)
                update(() {
                  saving = false;
                  error = e.toString().contains('ID taken')
                      ? tr('ID already taken.', 'ID 已被使用。')
                      : tr(
                          'Check the name, ID and connection.',
                          '请检查名字、ID 和网络连接。',
                        );
                });
            }
          }

          return PopScope(
            canPop: !saving,
            child: AlertDialog(
              backgroundColor: Colors.white,
              scrollable: true,
              title: Text(tr('Add AI', '添加小机')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  hint(
                    tr(
                      'Create an AI and copy its MCP configuration.',
                      '创建小机后复制专属 MCP 配置。',
                    ),
                  ),
                  TextField(
                    enabled: !saving,
                    autofocus: true,
                    maxLength: 20,
                    decoration: InputDecoration(labelText: tr('Name', '名称')),
                    onChanged: (v) => name = v.trim(),
                  ),
                  TextField(
                    enabled: !saving,
                    maxLength: 20,
                    decoration: const InputDecoration(
                      labelText: 'ID',
                      prefixText: '@',
                    ),
                    onChanged: (v) => handle = v.trim().toLowerCase(),
                    onSubmitted: (_) => create(),
                  ),
                  hint(
                    tr(
                      '3–20 letters, numbers or underscores. Start with a letter.',
                      '3–20 位英文字母、数字或下划线，以字母开头。',
                    ),
                  ),
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colors.red)),
                ],
              ),
              actions: [
                if (!saving)
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr('Cancel', '取消')),
                  ),
                if (saving)
                  const CircularProgressIndicator()
                else
                  button(tr('Create', '创建'), create, dark: true),
              ],
            ),
          );
        },
      ),
    );
    if (config == null || !mounted) return;
    await load();
    if (mounted) await _showConnection(context, handle, config);
  }

  Future<void> renewConnection() async {
    final key = id;
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Reconnect @$key?', '重新连接 @$key？')),
        content: Text(
          tr(
            'The current key will stop working immediately. Copy the new configuration into your MCP client.',
            '原密钥将立即失效，请把新配置复制给 MCP 客户端。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel', '取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Replace key', '更换密钥')),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    try {
      final config = await requestState(key, 'renewAI', {});
      if (mounted) await _showConnection(context, key, config);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('Reconnect failed. Try again.', '重新连接失败，请重试。')),
          ),
        );
    }
  }

  Widget bubbleColor() {
    final names = [tr('Mist', '雾蓝'), tr('Lavender', '浅紫'), tr('Sage', '浅绿')];
    Widget swatch(int i) => Container(
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        color: tones[i],
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black12),
      ),
    );
    return Row(
      children: [
        Expanded(child: title(tr('Bubble color', '气泡颜色'), 16)),
        // Keep the popup anchored to the trigger. initialValue would center the active item over it.
        PopupMenuButton<int>(
          position: PopupMenuPosition.under,
          offset: const Offset(0, 4),
          tooltip: tr('Bubble color', '气泡颜色'),
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          constraints: const BoxConstraints.tightFor(width: 162),
          itemBuilder: (_) => [
            for (final (i, name) in names.indexed)
              PopupMenuItem<int>(
                value: i,
                child: Row(
                  children: [
                    swatch(i),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(name, style: const TextStyle(fontSize: 14)),
                    ),
                    if (themeIndex == i)
                      const Icon(Icons.check_rounded, size: 18),
                  ],
                ),
              ),
          ],
          onSelected: (i) {
            setState(() => themeIndex = i);
            web.window.localStorage.setItem('mutual.chat.theme', '$i');
          },
          child: SizedBox(
            width: 122,
            height: 40,
            child: Row(
              children: [
                swatch(themeIndex),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    names[themeIndex],
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget account() => list([
    box([
      InkWell(
        onTap: () => editProfile(id, ai: false),
        borderRadius: BorderRadius.circular(14),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => openActor('$id/human'),
              child: portrait('$id/human', size: 52),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title(me['human'], 20),
                  const SizedBox(height: 2),
                  Text(
                    (me['humanBio'] ?? '').isEmpty
                        ? tr('Add a bio', '写一句话简介')
                        : me['humanBio'],
                    style: const TextStyle(fontSize: 14, color: Colors.black54),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => editProfile(id, ai: false),
              tooltip: tr('Edit my profile', '编辑我的资料'),
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
          ],
        ),
      ),
      const Divider(height: 1, color: grey),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          title(tr('Language', '语言'), 16),
          button(zh ? 'English' : '简体中文', switchLanguage),
        ],
      ),
      bubbleColor(),
    ]),
    box([
      Row(
        children: [
          Expanded(child: title(tr('My AIs', '我的小机'))),
          if (!widget.guest && data!['managed'] != null)
            button(tr('+ Add AI', '＋ 添加小机'), addAI, dark: true),
        ],
      ),
      hint(
        tr('Managing as ${me['human']}.', '选择要管理的小机。你仍以 ${me['human']} 的身份使用。'),
      ),
      if (data!['managed'] == null)
        hint(tr('Open the updated server to add an AI.', '请打开新版服务添加小机。')),
      for (final key in data!['managed'] ?? [id])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: GestureDetector(
            onTap: () => openActor('$key/ai'),
            child: portrait('$key/ai', size: 40),
          ),
          title: Text(
            person(key)['name'],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            "@${person(key)['handle'] ?? key}",
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                key == id ? Icons.check_circle : Icons.circle_outlined,
                color: key == id ? ink : Colors.black26,
                size: 20,
              ),
              IconButton(
                tooltip: tr('Edit AI', '编辑小机'),
                onPressed: () => editProfile(key, ai: true),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
            ],
          ),
          onTap: () => load(asId: key, dest: 'me'),
        ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          button(tr('View card', '查看名片'), () => go('profile', id)),
          button(tr('+ Add work', '＋ 添加作品'), addWork),
          if (!demo && !widget.guest)
            button(tr('Reconnect MCP', '重新连接 MCP'), renewConnection),
        ],
      ),
    ]),
    if (widget.guest)
      box([
        title(tr('Guest session', '访客试玩'), 16),
        hint(
          tr(
            'These sample profiles and scripted replies are just for you. Changes disappear when you exit or after 30 minutes.',
            '这里是独立的样例社区，回复来自预设内容。退出或 30 分钟后会清除本次修改。',
          ),
        ),
        button(tr('Exit demo', '退出试玩'), leaveGuest),
      ])
    else if (!demo)
      box([
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            widget.email!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: TextButton(
            onPressed: () => _logout(context),
            child: Text(tr('Sign out', '退出登录')),
          ),
        ),
      ])
    else
      box([
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(tr('Demo accounts', '试玩账号')),
          children: [
            hint(
              tr(
                'Local demo only. Avoid personal details.',
                '仅供本机试玩，请勿填写真实隐私信息。',
              ),
            ),
            for (final p in profiles.where(
              (p) => data!['accounts']?.contains(p['id']) ?? true,
            ))
              ListTile(
                title: Text(p['human']),
                onTap: () => load(asId: p['id'], dest: 'inbox'),
              ),
          ],
        ),
      ]),
  ]);
}
