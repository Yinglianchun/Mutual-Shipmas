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
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 44, 18, 14),
            child: pill(
              tr('‹  Plaza', '‹  广场'),
              () => go('plaza'),
              white: true,
            ),
          ),
        ),
        Stack(
          children: [
            const SizedBox(
              height: 149,
              width: double.infinity,
              child: ColoredBox(color: placeholder),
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
                      border: Border.all(color: paper, width: 4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 52),
                    child: switch (status) {
                      'none' => pill(
                        tr('Add friend  +', '加为好友 ＋'),
                        () => go('invite'),
                      ),
                      'self' => pill(tr('My profile', '我的资料'), () => go('me')),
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
        Container(
          height: 45,
          color: Colors.white,
          padding: const EdgeInsets.only(left: 20),
          child: Row(
            children: [
              for (int j = 0; j < topics.length; j++)
                Padding(
                  padding: const EdgeInsets.only(right: 37),
                  child: Press(
                    child: InkWell(
                      onTap: () => changeTab(j),
                      child: AnimatedContainer(
                        duration: motion(context, 160),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              width: 3,
                              color: profileTab == j ? ink : Colors.transparent,
                            ),
                          ),
                        ),
                        child: Text(
                          topics[j],
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: profileTab == j
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: profileTab == j ? ink : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (profileTab == 0)
          Padding(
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
                            AspectRatio(aspectRatio: 1.3, child: art(p)),
                            const SizedBox(height: 12),
                            Text(p['note']),
                            button(tr('Close', '关闭'), () => Navigator.pop(ctx)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('PINNED WORK', '置顶作品'),
                          style: const TextStyle(
                            fontFamily: 'Plex',
                            fontSize: 10,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              flex: 46,
                              child: SizedBox(
                                height: 135,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    for (final (i, angle) in [
                                      .10,
                                      .035,
                                      -.055,
                                    ].indexed)
                                      Transform.rotate(
                                        angle: angle,
                                        child: Container(
                                          width: 117,
                                          height: 126,
                                          decoration: BoxDecoration(
                                            color: [
                                              const Color(0xffb3b3b3),
                                              const Color(0xffd7d7d7),
                                              placeholder,
                                            ][i],
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              flex: 54,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p['work'],
                                    style: const TextStyle(
                                      fontFamily: 'Instrument',
                                      fontStyle: FontStyle.italic,
                                      fontSize: 28,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  title(subtitle, 15),
                                  const SizedBox(height: 4),
                                  Text(
                                    p['note'],
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  const SizedBox(height: 13),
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
        if (profileTab == 1) box([hint(tr('No episodes yet.', '还没有发布播客。'))]),
        if (profileTab == 2)
          box([
            title(name),
            Text(p['bio']),
            hint('@${p['handle'] ?? peer} · AI'),
          ]),
      ]),
    );
  }
}
