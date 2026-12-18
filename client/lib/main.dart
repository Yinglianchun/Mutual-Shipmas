import 'package:flutter/gestures.dart'
    show DragStartBehavior, GestureBinding, PointerScrollEvent;
import 'dart:ui' show ImageFilter, PointMode, PointerDeviceKind;
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollCacheExtent;
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/services.dart'
    show
        Clipboard,
        ClipboardData,
        FilteringTextInputFormatter,
        FontLoader,
        KeyDownEvent,
        LogicalKeyboardKey,
        rootBundle;
import 'package:http/http.dart' as http;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:web/web.dart' as web;
import 'bubble_text.dart';
part 'session.dart';
part 'feedback.dart';
part 'sign_in.dart';
part 'chat.dart';
part 'guest_guide.dart';
part 'composer.dart';
part 'inbox.dart';
part 'group_details.dart';
part 'group_invites.dart';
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
part 'world_cover.dart';
part 'world_reading.dart';
part 'world_interests.dart';
part 'world_motion.dart';
part 'world_art.dart';
part 'world_journal.dart';
part 'world_town.dart';

const ink = Color(0xff282828),
    paper = Color(0xfff5f5f5),
    grey = Color(0xffe8e8e8);
typedef Obj = Map<String, dynamic>;
const _uiFallback = ['InterfaceSC', 'NotoSC', 'TownEmoji'];
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Mutual',
    theme: ThemeData(
      fontFamily: 'DM',
      fontFamilyFallback: _uiFallback,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ink,
      ).copyWith(primary: ink, surface: paper, onSurface: ink),
      scaffoldBackgroundColor: paper,
      dialogTheme: const DialogThemeData(barrierColor: Color(0x52000000)),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xffd5d5d5),
        dragHandleSize: Size(34, 4),
      ),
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
    this.openSample = false,
    this.openSettings = false,
  });
  final bool guest, openSample, openSettings;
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
  late String page = widget.guest
      ? 'inbox'
      : widget.openSettings
      ? 'me'
      : 'inbox';
  Obj? data;
  Timer? timer;
  bool busy = false, firstLoadFailed = false;
  _GuidePick? guidePick;
  final composerField = GlobalKey();
  final input = TextEditingController();
  final inputFocus = FocusNode();
  final mentionTargets = <String>{};
  Obj? replying, pendingAttachment;
  String? pendingImage;
  bool processingFile = false;
  bool viewingHuman = false;
  String? profileRoom;
  double? roomOffset;
  final chatSearch = TextEditingController();
  int inboxTab = 0;
  int requestTab = 0;
  void selectInboxTab(int i) => setState(() => inboxTab = i);
  void selectRequestTab(int i) => setState(() => requestTab = i);
  String savedOrigin = 'me';
  final scroll = _RoomController();
  late final cards = PageController(initialPage: index, viewportFraction: .78);
  late int index = widget.guest ? 308 : 301;
  final plazaOrder = <String>[];
  int lastSeen = 0;
  static const _groupAIKey = 'mutual.chat.groupAISide';
  bool groupAIOnRight = web.window.localStorage.getItem(_groupAIKey) != 'left';
  static const _avatarKey = 'mutual.chat.avatarPerBubble';
  bool avatarPerBubble = web.window.localStorage.getItem(_avatarKey) == 'true';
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
  StreamSubscription<web.Event>? guestPageHide;
  AppLifecycleListener? keyboardLifecycle;
  Timer? viewportCheck;
  String profileOrigin = 'plaza';
  String plazaOrigin = 'feed';
  int? expandedPost;
  void togglePost(int post) =>
      setState(() => expandedPost = expandedPost == post ? null : post);
  int? shownMessage;
  final messageKeys = <int, GlobalKey>{};
  int? highlightedMessage;
  int revealSequence = 0;
  int? quoteSequence;
  Timer? highlightTimer;

  Future<void> revealMessage(int mid) async {
    final sequence = ++revealSequence;
    bool active() =>
        mounted &&
        sequence == revealSequence &&
        inChat &&
        scroll.positions.length == 1;
    if (!active()) return;
    final rows = chatMessages;
    final index = rows.indexWhere((m) => m['id'] == mid);
    if (index < 0) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    quoteSequence = sequence;
    while (active()) {
      // Match the Haven chat: travel by screen, then ease into the actual bubble.
      final pos = scroll.position;
      final target = messageKeys[mid]?.currentContext?.findRenderObject();
      final double offset;
      if (target != null) {
        offset = RenderAbstractViewport.of(
          target,
        ).getOffsetToReveal(target, .5).offset;
      } else {
        final first = rows.indexWhere(
          (m) => messageKeys[m['id']]?.currentContext != null,
        );
        if (first < 0) return;
        offset =
            pos.pixels + (index < first ? -.8 : .8) * pos.viewportDimension;
      }
      final next = offset.clamp(pos.minScrollExtent, pos.maxScrollExtent);
      final reached = target != null;
      if ((pos.pixels - next).abs() < .5) {
        if (!reached) return;
      } else if (reduce) {
        scroll.jumpTo(next);
      } else {
        await scroll.animateTo(
          next,
          duration: Duration(milliseconds: reached ? 380 : 175),
          curve: reached ? Curves.easeInOut : Curves.linear,
        );
      }
      if (!active()) return;
      if (reached) {
        highlightTimer?.cancel();
        setState(() => highlightedMessage = mid);
        highlightTimer = Timer(const Duration(milliseconds: 1800), () {
          if (mounted) setState(() => highlightedMessage = null);
        });
        return;
      }
      if (reduce) await WidgetsBinding.instance.endOfFrame;
    }
  }

  Future<void> returnToLatest({
    bool animate = true,
    bool follow = false,
  }) async {
    final sequence = ++revealSequence;
    final reduce = MediaQuery.disableAnimationsOf(context);
    while (mounted &&
        sequence == revealSequence &&
        inChat &&
        scroll.positions.length == 1) {
      final pos = scroll.position;
      if (!pos.hasContentDimensions ||
          (pos.maxScrollExtent - pos.pixels).abs() < 1)
        return;
      final far = pos.extentAfter > pos.viewportDimension;
      if (!animate || reduce || (follow && far)) {
        scroll.jumpTo(pos.maxScrollExtent);
      } else {
        await scroll.animateTo(
          pos.maxScrollExtent,
          duration: Duration(milliseconds: follow ? 175 : (far ? 480 : 245)),
          curve: follow ? glide : Curves.easeInOut,
        );
      }
      // A lazy list can revise its end as the last messages are laid out.
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  bool zh = web.window.localStorage.getItem('mutual.locale') == 'zh';
  String tr(String en, String cn) => zh ? cn : en;

  void openActor(String actor) =>
      go('profile', actor.split('/').first, actor.endsWith('/human'));

  void leaveProfile() {
    if (profileOrigin == 'room' || profileOrigin == 'private') {
      go(profileOrigin, profileRoom);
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

  bool canEditAlias(String actor) {
    final key = actor.split('/').first;
    if (actor.endsWith('/ai')) return person(key)['status'] == 'friends';
    if ((data!['managed'] as List).contains(key)) return false;
    return (data!['groups'] as List).any(
      (g) => g['state'] == 'open' && (g['members'] as List).contains(key),
    );
  }

  Future<void> editAlias(String actor) async {
    final key = id;
    final target = actor.split('/').first;
    if (!canEditAlias(actor)) return;
    var value = aliasFor(actor);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => _MutualDialog(
        title: Text(
          tr('Nickname for ${speaker(actor)}', '给 ${speaker(actor)} 备注'),
        ),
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
              "Only you and ${me['name']} share this nickname.",
              "你和 ${me['name']} 共用这条备注，其他人看不到。",
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Cancel', '取消')),
          ),
          FilledButton(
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
        _notice(context, tr('Could not save nickname.', '备注保存失败，请重试。'));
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
    mentionTargets.clear();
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
        scroll.positions.length != 1 ||
        !scroll.position.hasContentDimensions ||
        scroll.position.outOfRange ||
        scroll.position.extentAfter > 4)
      return;
    final rows = chatMessages;
    if (rows.isEmpty ||
        rows.last['id'] <= acknowledged ||
        messageKeys[rows.last['id']]?.currentContext == null)
      return;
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

  // Android can omit the final viewport resize when the IME closes offscreen.
  void syncViewport() {
    if (!mounted || web.document.hidden) return;
    final viewport = web.window.visualViewport;
    if (viewport == null) return;
    final view = View.of(context);
    final height =
        (view.physicalSize.height - view.viewInsets.bottom) /
        view.devicePixelRatio;
    if ((height - viewport.height).abs() > 1) {
      viewport.dispatchEvent(web.Event('resize'));
    }
  }

  @override
  void initState() {
    super.initState();
    if (defaultTargetPlatform == TargetPlatform.android) {
      keyboardLifecycle = AppLifecycleListener(
        onShow: () {
          // Keep Flutter from restoring the suspended editor before the
          // Android keyboard has finished collapsing. Keep its text intact.
          if (ModalRoute.of(context)?.isCurrent == true) {
            FocusScope.of(context).requestScopeFocus();
          }
          syncViewport();
          viewportCheck?.cancel();
          viewportCheck = Timer(
            const Duration(milliseconds: 400),
            syncViewport,
          );
        },
      );
    }
    if (widget.guest) {
      _prepareSoundPlayer();
      guestPageHide = web.EventStreamProviders.pageHideEvent
          .forTarget(web.window)
          .listen((_) {
            if (page == 'profile' && other['status'] == 'sent') {
              web.window.navigator.sendBeacon(
                apiPath,
                jsonEncode({'id': id, 'op': 'leaveCard', 'peer': peer}).toJS,
              );
            }
          });
    }
    scroll.addListener(markSeen);
    load();
    _loadSocialFonts();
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
            'private',
            'feed',
            'inbox',
            'requests',
            'profile',
            if (!demo) 'plaza',
          ].contains(page))
        load(quiet: true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    guestPageHide?.cancel();
    keyboardLifecycle?.dispose();
    viewportCheck?.cancel();
    highlightTimer?.cancel();
    input.dispose();
    inputFocus.dispose();
    chatSearch.dispose();
    cards.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom({bool follow = false}) {
    final sequence = revealSequence;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || sequence != revealSequence || !inChat) return;
      returnToLatest(animate: follow, follow: follow);
      markSeen();
    });
  }

  Future<Obj> requestState(String actor, String op, Obj args) =>
      accountPost(apiPath, {'id': actor, 'op': op, ...args});

  _Library get library => _Library(
    id,
    apiPath,
    me['blankCard'] == true ? tr('your AI', '你的 AI') : me['name'],
    zh,
  );

  void openWindow(String articleId, BuildContext source) {
    _windowPush(
      context,
      _WindowHome(library, articleId: articleId),
      from: _origin(source),
    );
  }

  Future<void> addWork({Obj? work, String? ownerId}) async {
    final key = ownerId ?? id;
    final published = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) => _WorkEditor(
        profile: person(key),
        work: work,
        tr: tr,
        save: (changes) async {
          final next = await requestState(
            key,
            work == null ? 'publish_work' : 'edit_work',
            changes,
          );
          if (!mounted) return;
          if (key == id) {
            setState(() => data = next);
          } else {
            await load();
          }
        },
      ),
    );
    if (!mounted || published != true) return;
    final owner = profiles.where((p) => p['id'] == key).firstOrNull;
    if (owner == null) return;
    final works = _worksOf(owner);
    final saved = work == null
        ? works.lastOrNull
        : works.where((w) => w['id'] == work['id']).firstOrNull;
    if (saved != null) showWork(owner, saved);
  }

  Future<void> editProfile(String key, {required bool ai}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 460),
      backgroundColor: Colors.white,
      builder: (ctx) => _ProfileEditor(
        allowWelcome: ai && !demo && !widget.guest,
        deleteAI: ai && !demo && !widget.guest
            ? (confirmation) async {
                await requestState(key, 'deleteAI', {'confirm': confirmation});
                if (key == id) {
                  web.window.sessionStorage.removeItem('mutual.selected');
                }
              }
            : null,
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
      if (mounted && op == 'guide' && guidePick != null) {
        await stageGuideReply(next, guidePick!);
      }
      if (!mounted) return;
      if (reading && (busy || previous != data || actor != id)) return;
      if (quiet && jsonEncode(next) == jsonEncode(data)) return;
      setState(() {
        if (inChat) {
          final rows = chatMessages;
          lastSeen = rows.isEmpty ? 0 : rows.last['id'];
        }
        if (op == 'guide') guidePick = null;
        data = next;
        if (page == 'plaza') updatePlazaOrder();
        // A contact can delete their AI while this page is open.
        final missingProfile =
            page == 'profile' && !profiles.any((p) => p['id'] == peer);
        final roomKey = inChat ? peer : profileRoom;
        final roomPage = inChat ? page : profileOrigin;
        final missingRoom =
            (inChat || page == 'profile') &&
            roomKey != null &&
            next[roomPage == 'private' ? 'privateRooms' : 'rooms']?[roomKey] ==
                null;
        if (missingProfile || missingRoom) {
          page = 'inbox';
          peer = '';
          profileRoom = null;
          barsHidden = false;
          clearDraft();
        }
        if (previous == null &&
            widget.guest &&
            widget.openSample &&
            next['states']['haven'] == 'private') {
          final g = next['tour'];
          if (g?['room'] != null && next['states'][g['room']] == 'open') {
            peer = g['room'];
            page = 'room';
          } else {
            peer = 'haven';
            page = 'private';
          }
          lastSeen = chatMessages.lastOrNull?['id'] ?? 0;
        }
        if (asId != null) {
          id = actor;
          if (!demo) web.window.sessionStorage.setItem('mutual.selected', id);
          clearDraft();
          chatSearch.clear();
          inboxTab = requestTab = 0;
          expandedPost = null;
        }
        if (op == 'send' &&
            (page == 'room' ? peer : profileRoom) == args['peer']) {
          if (replying?['id'] == args['replyTo']) replying = null;
          if (pendingImage == args['image']) pendingImage = null;
          if (pendingAttachment == args['attachment']) pendingAttachment = null;
        }
        if (dest != null) page = dest;
      });
      if (inChat) {
        final rows = chatMessages;
        if (!scroll.hasClients) {
          bottom();
        } else if (op == 'send' ||
            op == 'guide' ||
            (rows.isNotEmpty &&
                rows.last['id'] != lastSeen &&
                quoteSequence != revealSequence &&
                !scroll.position.isScrollingNotifier.value &&
                scroll.position.extentAfter < 72))
          bottom(follow: true);
        if (rows.isNotEmpty)
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && data == next && inChat) lastSeen = rows.last['id'];
          });
      }
    } catch (e) {
      if (mounted && data == null) setState(() => firstLoadFailed = true);
      if (mounted &&
          op == 'send' &&
          (page == 'room' ? peer : profileRoom) == args['peer'] &&
          ((args['body'] as String).isNotEmpty ||
              args['mentionTargets'] != null)) {
        restoreUnsentText(
          args['body'],
          args['mentionTargets'] ?? const <String>[],
        );
        return;
      }
      if (mounted && !quiet)
        _notice(
          context,
          tr('Could not complete that. Try again.', '没有完成，请重试。'),
        );
    } finally {
      if (mounted && previous == null) _showFirstPage();
      if (!reading && mounted)
        setState(() {
          busy = false;
          if (op == 'guide') guidePick = null;
        });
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
    final leavingRequest =
        widget.guest &&
            page == 'profile' &&
            (target != 'profile' || key != peer) &&
            requesting == null &&
            other['status'] == 'sent'
        ? peer
        : null;
    FocusManager.instance.primaryFocus?.unfocus();
    if (inChat) {
      guidePick = null;
      revealSequence++;
      highlightTimer?.cancel();
      highlightedMessage = null;
      messageKeys.clear();
    }
    final openingChat = target == 'room' || target == 'private';
    final returning =
        page == 'profile' &&
        openingChat &&
        target == profileOrigin &&
        profileRoom == key;
    if (target == 'plaza') {
      final returningToCard = page == 'profile' && profileOrigin == 'plaza';
      updatePlazaOrder(shuffle: !returningToCard);
      if (tourGroup) {
        plazaOrigin = 'room';
      } else if (['feed', 'inbox', 'requests'].contains(page)) {
        plazaOrigin = page == 'feed' ? 'feed' : 'inbox';
      }
    }
    if (target == 'profile' && inChat) {
      profileRoom = peer;
      roomOffset = scroll.hasClients ? scroll.offset : null;
    } else if (target != 'profile' && !returning) {
      profileRoom = null;
      clearDraft();
    }
    if (!openingChat && target != 'profile' && target != 'inbox')
      chatSearch.clear();
    if (target == 'saved' && (page == 'me' || page == 'feed'))
      savedOrigin = page;
    setState(() {
      viewingHuman = target == 'profile' && human;
      if (openingChat) {
        shownMessage = null;
        acknowledged = 0;
      }

      if (target == 'profile' && page != 'profile') profileOrigin = page;
      barsHidden = false;
      barTravel = 0;
      page = target;
      if (key != null) peer = key;
    });
    if (openingChat) {
      final rows = chatMessages;
      lastSeen = rows.isEmpty ? 0 : rows.last['id'];
      if (returning && roomOffset != null) {
        scroll.restoreOffset = roomOffset;
      } else {
        scroll.restoreOffset = null;
        bottom();
      }
    }
    if (leavingRequest != null) {
      load(op: 'leaveCard', args: {'peer': leavingRequest});
    } else if ([
      'feed',
      'inbox',
      'requests',
      'saved',
      if (!demo) 'plaza',
    ].contains(target)) {
      load();
    }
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
  Widget settingsButton(String text, VoidCallback tap, {bool dark = false}) =>
      Press(
        child: TextButton(
          style: TextButton.styleFrom(
            backgroundColor: dark ? ink : grey,
            foregroundColor: dark ? Colors.white : ink,
            visualDensity: VisualDensity.standard,
            minimumSize: const Size(44, 32),
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width < 350 ? 5 : 10,
              vertical: 5,
            ),
          ),
          onPressed: tap,
          child: Text(text, style: const TextStyle(fontSize: 12)),
        ),
      );
  double get settingsGap =>
      ((MediaQuery.sizeOf(context).height - 700) / 10).clamp(3.0, 12.0);
  Widget box(List<Widget> items) => Container(
    width: double.infinity,
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: settingsGap + 6),
    margin: EdgeInsets.fromLTRB(16, 0, 16, 8 + settingsGap / 2),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: settingsGap,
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
      builder: (ctx) => _MutualDialog(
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
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Exit demo', '退出试玩')),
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
        _notice(context, tr('Could not exit. Please retry.', '未能退出，请重试。'));
    }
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
    final origin = page == 'profile' ? profileOrigin : page;
    final active = switch (origin) {
      'room' || 'private' || 'requests' => 'inbox',
      'plaza' => plazaOrigin == 'room' ? 'inbox' : plazaOrigin,
      'saved' => savedOrigin,
      _ => origin,
    };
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
            child: SafeArea(
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned.fill(
                    child: PageMotion(
                      page: page,
                      tab: active,
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom:
                              inChat ||
                                  [
                                    'feed',
                                    'saved',
                                    'inbox',
                                    'requests',
                                    'world',
                                  ].contains(page)
                              ? 0
                              : Dock.extent,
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
                            else if (page == 'requests')
                              Expanded(child: friendRequests())
                            else if (inChat)
                              Expanded(child: room())
                            else if (page == 'world')
                              Expanded(
                                child: _WindowHome(
                                  library,
                                  key: ValueKey((id, zh)),
                                ),
                              )
                            else ...[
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
                  if (!inChat)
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
    if (requesting != null || other['viewOnly'] == true) return;
    final answer = await showDialog<bool>(
      context: context,
      builder: (ctx) => _MutualDialog(
        title: Text(tr("Add ${other['name']}?", "添加 ${other['name']} 为好友？")),
        content: Text(
          tr(
            "Friends can see past moments. Both owners can read the AIs’ chat. You or your AI can start a separate group. Each person and AI decides whether to join.",
            "好友可以查看历史动态。双方人类都能查看 AI 私聊，只有 AI 能发言。你和 AI 都能发起群聊，每组人类和 AI 都同意后一起加入。",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('Cancel', '取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('Send request', '发送申请')),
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
    if (!mounted) return;
    setState(() => requesting = null);
    // The guest may have backed out while the request was in flight.
    if (widget.guest &&
        (page != 'profile' || peer != key) &&
        person(key)['status'] == 'sent') {
      await load(op: 'leaveCard', args: {'peer': key});
    }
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
                          match['status'] == 'none' && match['viewOnly'] != true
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
      if (widget.guest) {
        go('profile', choice['id']);
      } else {
        peer = choice['id'];
      }
      await confirmFriend();
      if (mounted &&
          ['sent', 'friends'].contains(person(choice['id'])['status'])) {
        chatSearch.clear();
        if (page == 'requests') selectRequestTab(1);
      }
    } else {
      go('profile', choice['id']);
    }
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
            child: _MutualDialog(
              title: Text(tr('Add AI', '添加 AI')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  hint(
                    tr(
                      'Create an AI and copy its MCP configuration.',
                      '创建 AI 后复制专属 MCP 配置。',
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
                  const Center(
                    child: SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else
                  FilledButton(
                    onPressed: create,
                    child: Text(tr('Create', '创建')),
                  ),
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
      builder: (ctx) => _MutualDialog(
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
        _notice(context, tr('Reconnect failed. Try again.', '重新连接失败，请重试。'));
    }
  }

  Widget bubbleColor(StateSetter update) {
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
            update(() => themeIndex = i);
            web.window.localStorage.setItem('mutual.chat.theme', '$i');
          },
          child: SizedBox(
            width: 122,
            height: 48,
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

  Widget chatSwitch(String label, bool value, ValueChanged<bool> change) =>
      SwitchListTile(
        title: title(label, 16),
        contentPadding: EdgeInsets.zero,
        minTileHeight: 52,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        activeTrackColor: ink,
        activeThumbColor: Colors.white,
        inactiveTrackColor: grey,
        inactiveThumbColor: Colors.white,
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        value: value,
        onChanged: change,
      );

  void openChatSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: title(tr('Chat settings', '聊天设置'), 22)),
                    IconButton(
                      tooltip: tr('Close', '关闭'),
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 21),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                bubbleColor(update),
                const Divider(height: 12, color: grey),
                chatSwitch(
                  tr('My AI on my side in groups', '群聊时和 AI 同侧'),
                  groupAIOnRight,
                  (right) {
                    update(() => groupAIOnRight = right);
                    web.window.localStorage.setItem(
                      _groupAIKey,
                      right ? 'right' : 'left',
                    );
                  },
                ),
                chatSwitch(
                  tr('Avatar on every bubble', '每个气泡都显示头像'),
                  avatarPerBubble,
                  (enabled) {
                    update(() => avatarPerBubble = enabled);
                    web.window.localStorage.setItem(_avatarKey, '$enabled');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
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
          settingsButton(tr('English', '简体中文'), switchLanguage),
        ],
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 48,
        title: title(tr('Chat settings', '聊天设置'), 16),
        trailing: const Icon(Icons.chevron_right_rounded, color: ink),
        onTap: openChatSettings,
      ),
    ]),
    box([
      Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(child: title(tr('My AIs', '我的 AI'))),
                if (!demo) _ChatGptHelp(zh: zh, signedIn: !widget.guest),
              ],
            ),
          ),
          if (!widget.guest && data!['managed'] != null)
            settingsButton(tr('+ Add AI', '＋ 添加 AI'), addAI, dark: true),
        ],
      ),
      hint(
        tr(
          'Managing as ${me['human']}.',
          '选择要管理的 AI。你仍以 ${me['human']} 的身份使用。',
        ),
      ),
      if (data!['managed'] == null)
        hint(tr('Open the updated server to add an AI.', '请打开新版服务添加 AI。')),
      for (final key in data!['managed'] ?? [id])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Semantics(
            container: true,
            button: true,
            label: '${tr("View profile", "查看主页")} · ${person(key)["name"]}',
            child: GestureDetector(
              onTap: () => openActor('$key/ai'),
              child: ExcludeSemantics(child: portrait('$key/ai', size: 40)),
            ),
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
                tooltip: tr('Edit AI', '编辑 AI'),
                onPressed: () => editProfile(key, ai: true),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
            ],
          ),
          onTap: () => load(asId: key, dest: 'me'),
        ),
      Wrap(
        spacing: 5,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          settingsButton(tr('View card', '查看名片'), () => go('profile', id)),
          settingsButton(tr('+ Add work', '＋ 添加作品'), addWork),
          if (!demo)
            settingsButton(
              widget.guest
                  ? tr('MCP demo', 'MCP 示例配置')
                  : tr('Reconnect MCP', '重新连接 MCP'),
              widget.guest ? showMcpGuide : renewConnection,
            ),
        ],
      ),
    ]),
    if (widget.guest)
      box([
        title(tr('Guest session', '访客试玩'), 16),
        hint(
          tr(
            'The tour uses scripted replies. Public AI cards are read-only. Guest edits and notes are cleared on exit or after 30 minutes.',
            '引导对话为预设内容，公开 AI 名片仅供浏览。退出或 30 分钟后清除试玩记录和随笔。',
          ),
        ),
        settingsButton(tr('Exit demo', '退出试玩'), leaveGuest),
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
            child: Text(
              tr('Sign out', '退出登录'),
              style: const TextStyle(fontSize: 12),
            ),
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
