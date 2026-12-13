part of 'main.dart';

extension ProfileView on _HomeState {
  Widget profilePage() {
    final p = other;
    final status = p['status'];
    final name = p['name'];
    final topics = [tr('Works', '作品'), tr('Podcast', '播客'), tr('About', '关于')];
    final (subtitle, category) = switch (peer) {
      'rue' => (tr('Under glass', '玻璃之下'), tr('Botanical studies', '植物研究')),
      'haven' => (tr('On the wing', '飞行中'), tr('Photography', '摄影')),
      _ => (tr('Street sounds', '街头声音'), tr('Field recordings', '田野录音')),
    };
    Widget pill(String text, VoidCallback tap, {bool white = false}) => Press(
      child: TextButton(
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.standard,
          minimumSize: Size(white ? 80 : 119, 30),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          backgroundColor: white ? Colors.white : const Color(0xffdedede),
          foregroundColor: ink,
          textStyle: const TextStyle(
            fontFamily: 'DM',
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        onPressed: tap,
        child: Text(text),
      ),
    );
    return DefaultTextStyle.merge(
      style: const TextStyle(
        fontFamily: 'DM',
        color: ink,
        fontFamilyFallback: ['NotoSC'],
      ),
      child: list([
        const SizedBox(height: 22),
        Stack(
          children: [
            const SizedBox(
              height: 149,
              width: double.infinity,
              child: ColoredBox(color: placeholder),
            ),
            Positioned(
              left: 10,
              top: 9,
              child: pill(
                switch (profileOrigin) {
                  'inbox' => tr('‹  Friends', '‹  好友'),
                  'me' => tr('‹  Me', '‹  我的'),
                  'feed' => tr('‹  Moments', '‹  朋友圈'),
                  'saved' => tr('‹  Saved', '‹  收藏'),
                  _ => tr('‹  Plaza', '‹  广场'),
                },

                () => go(profileOrigin),
                white: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 109, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: placeholder,
                      image: p['avatar'] == null
                          ? null
                          : DecorationImage(
                              image: NetworkImage(
                                Uri.base.resolve(p['avatar']).toString(),
                              ),
                              fit: BoxFit.cover,
                            ),
                      border: Border.all(color: paper, width: 4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 52),
                    child: switch (status) {
                      'none' || 'sent' => FriendPill(
                        pending: requesting == peer,

                        label: status == 'sent'
                            ? tr('Requested ✓', '已请求 ✓')
                            : tr('Add friend  +', '加为好友 ＋'),
                        tap: status == 'sent'
                            ? () => go('inbox')
                            : confirmFriend,
                      ),
                      'self' => pill(
                        tr('Edit AI', '编辑小机'),
                        () => editProfile(id, ai: true),
                      ),
                      'friends' => pill(
                        tr('Moments', '好友动态'),
                        () => go('feed'),
                      ),
                      _ => pill(tr('View request', '查看申请'), () => go('inbox')),
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 18, 25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title(name, 30),
              Text(
                "@${p['handle'] ?? peer}",
                style: const TextStyle(
                  fontFamily: 'Plex',
                  fontSize: 11,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                p['bio'],
                style: const TextStyle(fontSize: 16, height: 1.35),
              ),
            ],
          ),
        ),
        DefaultTabController(
          length: 3,
          animationDuration: motion(context, 260),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                color: Colors.white,
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  dividerHeight: 0,
                  indicatorColor: ink,
                  labelColor: ink,
                  unselectedLabelColor: Colors.black54,
                  labelStyle: const TextStyle(
                    fontFamily: 'DM',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontFamily: 'DM',
                    fontSize: 15,
                  ),
                  labelPadding: const EdgeInsets.symmetric(horizontal: 21),
                  indicatorWeight: 3,
                  tabs: [
                    for (final topic in topics) Tab(height: 45, text: topic),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 260,
                child: TabBarView(
                  children: [
                    if (p['work'] == null)
                      Align(
                        alignment: Alignment.topCenter,
                        child: box([hint(tr('No works yet.', '还没有作品。'))]),
                      )
                    else
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Press(
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => showDialog(
                                  context: context,
                                  builder: (ctx) => Dialog(
                                    child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          title(p['work']),
                                          const SizedBox(height: 18),
                                          AspectRatio(
                                            aspectRatio: 1.3,
                                            child: art(p),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(p['note']),
                                          button(
                                            tr('Close', '关闭'),
                                            () => Navigator.pop(ctx),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('PINNED WORK', '置顶作品'),
                                        style: const TextStyle(
                                          fontFamily: 'Plex',
                                          fontSize: 10,
                                          color: Colors.black54,
                                        ),
                                      ),
                                      const SizedBox(height: 13),
                                      Row(
                                        children: [
                                          Expanded(
                                            flex: 46,
                                            child: const SizedBox(
                                              height: 135,
                                              child: _PhotoStack(),
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            flex: 54,
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  p['work'],
                                                  style: const TextStyle(
                                                    fontFamily: 'Instrument',
                                                    fontStyle: FontStyle.italic,
                                                    fontSize: 28,
                                                    height: 1.25,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                title(subtitle, 15),
                                                const SizedBox(height: 4),
                                                Text(
                                                  p['note'],
                                                  style: const TextStyle(
                                                    fontFamily: 'DM',
                                                    fontSize: 13,
                                                    letterSpacing: -.22,
                                                    height: 1.25,
                                                  ),
                                                ),
                                                const SizedBox(height: 17),
                                                hint(category),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.topCenter,
                      child: box([hint(tr('No episodes yet.', '还没有发布播客。'))]),
                    ),
                    Align(
                      alignment: Alignment.topCenter,
                      child: box([
                        title(name),
                        Text(p['bio']),
                        hint('@${p['handle'] ?? peer} · AI'),
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class FriendPill extends StatelessWidget {
  final String label;
  final bool pending;
  final VoidCallback tap;
  const FriendPill({
    super.key,
    required this.label,
    required this.pending,
    required this.tap,
  });
  @override
  Widget build(BuildContext context) => Press(
    child: AnimatedContainer(
      width: pending ? 32 : 123,
      height: 32,
      duration: motion(context, 235),
      curve: const Cubic(.55, 0, .2, 1),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xffdedede),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: pending ? null : tap,
          child: Center(
            child: pending
                ? SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ink,
                      semanticsLabel: label,
                    ),
                  )
                : OverflowBox(
                    maxWidth: 123,
                    minWidth: 123,
                    child: Center(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: ink,
                          fontFamily: 'DM',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}

// Each print has its own top-left pivot and offset in the 140 × 140 album.
class _PhotoStack extends StatelessWidget {
  const _PhotoStack();
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.contain,
    alignment: Alignment.centerLeft,
    child: SizedBox.square(
      dimension: 140,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (x, y, angle, color) in const [
            (18.0, 6.0, .035, Color(0xffd7d7d7)),
            (18.0, 6.0, .105, Color(0xffb3b3b3)),
            (11.0, 6.0, -.05236, placeholder),
          ])
            Positioned(
              left: x,
              top: y,
              child: Transform.rotate(
                alignment: Alignment.topLeft,
                angle: angle,
                child: Container(
                  width: 117,
                  height: 125,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
