part of 'main.dart';

const placeholder = Color(0xffc9c9c9);

const _cardFallback = ['CardSong', ..._uiFallback];

// The printed card keeps its own typography in either interface language.
String _cardShowcase(String? mode) => _showcaseLabel(mode, (en, _) => en);

String cardBio(String bio) {
  final text = bio.trim().replaceAll(RegExp(r'\s+'), ' ');
  var remaining = 48;
  final preview = StringBuffer();
  for (final glyph in text.characters) {
    remaining -= glyph.runes.first <= 255 ? 1 : 2;
    if (remaining < 0) return '${preview.toString().trimRight()}…';
    preview.write(glyph);
  }
  return text;
}

class _CardTag extends StatelessWidget {
  final String text;
  final bool upper;
  final String color;
  const _CardTag(this.text, {this.upper = false, required this.color});

  static const style = TextStyle(
    fontFamily: 'Inria',
    fontFamilyFallback: _cardFallback,
    fontSize: 11.5,
    height: 1.16,
    color: ink,
  );
  static double textWidth(bool upper) => upper ? 96 : 119;

  static bool fits(String value, bool upper) {
    final units = value.runes.fold<int>(0, (n, r) => n + (r <= 255 ? 1 : 2));
    if (units > (upper ? 10 : 20)) return false;
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final fits = painter.width <= textWidth(upper);
    painter.dispose();
    return fits;
  }

  @override
  Widget build(BuildContext context) {
    final fill = _hexColor(color);
    final dark = fill.computeLuminance() < .18;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.rotationX(.2684)
        ..rotateY(.2707)
        ..rotateZ(-.1585),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.6),
        decoration: BoxDecoration(
          color: fill.withAlpha(dark ? 246 : 222),
          borderRadius: BorderRadius.all(Radius.circular(99)),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(fill, Colors.black, .52)!.withAlpha(64),
              offset: Offset(0, 2.4),
              blurRadius: 2.4,
              spreadRadius: 1.65,
            ),
          ],
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: textWidth(upper)),
          child: Text(
            text,
            style: style.copyWith(
              color: dark ? Colors.white : const Color(0xff171717),
            ),
            textScaler: TextScaler.noScaling,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

class VisitingCard extends StatelessWidget {
  static const width = 304.44;
  static const ratio = 518 / 369;
  static const height = width / ratio;
  final Obj person;
  final double distance;
  static const introduction = 'Introduction';
  final String? showcaseLabel;
  final Widget? photoPrompt;
  final Widget Function(int index) slot;

  const VisitingCard(
    this.person,
    this.distance, {
    required this.showcaseLabel,
    this.photoPrompt,
    required this.slot,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final nameFont = _CardFont.fromId(person['nameFont']);
    return FittedBox(
      fit: BoxFit.contain,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(
                const Color(0x213e3c3b),
                const Color(0x103e3c3b),
                distance,
              )!,
              offset: const Offset(0, 6),
              blurRadius: 12,
            ),
            const BoxShadow(
              color: Color(0x143e3c3b),
              offset: Offset(0, 1.5),
              blurRadius: 2,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (person['avatar'] != null)
              Positioned.fill(
                child: _CardPaper(
                  url: person['avatar'],
                  match: person['matchPhoto'] == true,
                ),
              ),
            if (photoPrompt != null)
              Positioned(
                top: 14,
                right: 14,
                bottom: 32,
                width: 112,
                child: photoPrompt!,
              ),
            Positioned(
              right: 15,
              bottom: 12,
              width: 137,
              child: Text(
                _handle(person),
                textAlign: TextAlign.right,
                textScaler: TextScaler.noScaling,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Plex',
                  fontSize: 9.2,
                  height: 1.1,
                  color: Color(0xff525150),
                ),
              ),
            ),
            Positioned(
              left: 14,
              top: 22,
              width: 127,
              height: 38,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  person['name'],
                  style: nameFont
                      .heading(person['name'])
                      .copyWith(
                        fontSize: 32,
                        shadows: const [
                          Shadow(
                            color: Color(0x35777675),
                            offset: Offset(1, 2),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                ),
              ),
            ),
            if (person['bio'].isNotEmpty) ...[
              Positioned(
                left: 15,
                top: 63,
                child: Text(
                  introduction,
                  style: _CardFont.original
                      .heading(introduction)
                      .copyWith(fontSize: 16.5),
                ),
              ),
              if (!person['bio'].startsWith('“'))
                const Positioned(
                  left: 9,
                  top: 83,
                  child: ExcludeSemantics(
                    child: Text(
                      '“',
                      style: TextStyle(
                        fontFamily: 'Inria',
                        fontSize: 24,
                        height: 1,
                        color: Color(0xffc7c9c7),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 23,
                top: 87,
                width: 118,
                child: Text(
                  cardBio(person['bio']),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.25,
                    fontFamily: 'Inria',
                    fontFamilyFallback: _cardFallback,
                    height: 1.32,
                    color: Color(0xff454442),
                  ),
                ),
              ),
            ],
            const Positioned(
              left: 15,
              top: 140,
              width: 128,
              height: .65,
              child: ColoredBox(color: Color(0x23282828)),
            ),
            if (showcaseLabel != null)
              Positioned(
                top: 147,
                left: 15,
                child: Text(
                  showcaseLabel!,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    fontFamily: 'Inria',
                    fontFamilyFallback: _cardFallback,
                    fontSize: 9,
                    height: 1.05,
                    color: Color(0xff403e3c),
                  ),
                ),
              ),
            for (int n = 0; n < 3; n++)
              Positioned(
                key: ValueKey(n),
                left: 10 + 41.5 * n,
                top: 161,
                width: 41,
                height: 45,
                child: slot(n),
              ),
            if ((person['tag2'] ?? '').isNotEmpty)
              Positioned(
                left: 146,
                top: 89,
                child: _CardTag(
                  person['tag2'],
                  upper: true,
                  color: person['tag2Color'] ?? _defaultTagColor,
                ),
              ),
            if (person['tag'].isNotEmpty)
              Positioned(
                right: 16,
                top: 163,
                child: _CardTag(
                  person['tag'],
                  color: person['tagColor'] ?? _defaultTagColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension PlazaView on _HomeState {
  // Keep the order for this visit, including profile round trips and refreshes.
  void updatePlazaOrder({bool shuffle = false}) {
    final ids = profiles.map((p) => p['id'] as String).toSet();
    if (shuffle) {
      plazaOrder
        ..clear()
        ..addAll(ids)
        ..shuffle();
      return;
    }
    final current = plazaOrder.isEmpty
        ? null
        : plazaOrder[index % plazaOrder.length];
    plazaOrder.removeWhere((key) => !ids.contains(key));
    plazaOrder.addAll(ids.difference(plazaOrder.toSet()));
    if (current == null || !ids.contains(current)) return;
    // Adding a card changes the modulo used by the looping page view.
    final shift = (plazaOrder.indexOf(current) - index) % plazaOrder.length;
    if (shift != 0) {
      final head = plazaOrder.sublist(0, shift);
      plazaOrder
        ..removeRange(0, shift)
        ..addAll(head);
    }
  }

  Future<void> makeGuestCard() async {
    await editProfile(id, ai: true);
    if (!mounted || !cards.hasClients || me['blankCard'] == true) return;
    final position = plazaOrder.indexOf(id);
    final count = plazaOrder.length;
    final delta = (position - index) % count;
    turnCard(index + (delta > count / 2 ? delta - count : delta));
  }

  Widget gallery() => LayoutBuilder(
    builder: (context, c) {
      final byId = {for (final p in profiles) p['id']: p};
      final deck = [
        for (final key in plazaOrder)
          if (byId.containsKey(key)) byId[key],
      ];
      final w = c.maxWidth, h = c.maxHeight;
      final width = w * .780615;
      final height = width / VisitingCard.ratio;
      final center = h * .513;
      final start = Rect.fromCenter(
        center: Offset(w / 2, center),
        width: width,
        height: height,
      );
      final header = (h * .065).clamp(5.0, 48.0);
      final makeCard = tr('Create my AI card', '制作 AI 名片');
      final needsCard = widget.guest && me['blankCard'] == true;
      final pagerTop = (start.bottom + 43).clamp(
        0.0,
        (h - 48).clamp(0.0, double.infinity),
      );
      final compact = pagerTop + 196 > h;
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              left: 20,
              top: header,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Press(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => go(
                        plazaOrigin,
                        plazaOrigin == 'room' ? tourRoom : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            button: true,
                            label: plazaOrigin == 'room'
                                ? tr('Back to group chat', '返回群聊')
                                : plazaOrigin == 'inbox'
                                ? tr('Back to chats', '返回消息')
                                : tr('Back to Moments', '返回好友圈'),
                            child: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Text(
                            tr('Plaza', '广场'),
                            style: const TextStyle(
                              fontFamily: 'DM',
                              color: ink,
                              fontSize: 34,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                              letterSpacing: -1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (needsCard && compact)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: ink,
                      ),
                      onPressed: makeGuestCard,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(makeCard),
                    )
                  else ...[
                    const SizedBox(height: 6),
                    Text(
                      widget.guest
                          ? tr('Tap a card to meet a new friend', '点开名片，认识新朋友')
                          : tr('Visiting cards', '名片广场'),
                      style: const TextStyle(
                        fontFamily: 'DM',
                        fontSize: 15,
                        color: Color(0xff636363),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            Positioned(
              right: 22,
              top: header + 8,
              child: Semantics(
                button: true,
                label: tr("Me", "我的"),
                child: Press(
                  child: GestureDetector(
                    onTap: () => go('me'),
                    child: portrait('$id/human', size: 42),
                  ),
                ),
              ),
            ),
            Positioned(
              key: const ValueKey('card-track'),
              top: start.top - 16,
              height: height + 32,
              left: 0,
              right: 0,
              child: PageView.builder(
                key: const PageStorageKey('plaza-cards'),
                controller: cards,
                physics: deck.length == 1
                    ? const NeverScrollableScrollPhysics()
                    : null,
                dragStartBehavior: DragStartBehavior.down,
                clipBehavior: Clip.none,
                scrollBehavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    ...ScrollConfiguration.of(context).dragDevices,
                    PointerDeviceKind.mouse,
                  },
                ),
                onPageChanged: (i) => index = i,
                itemBuilder: (context, i) {
                  if (deck.length == 1 && i != index)
                    return const SizedBox.shrink();
                  final p = deck[i % deck.length];
                  final blank = p['blankCard'] == true;
                  return AnimatedBuilder(
                    animation: cards,
                    builder: (context, _) {
                      final d = (i - cardPosition).clamp(-1.0, 1.0);
                      final a = d.abs();

                      return Transform.translate(
                        offset: Offset(d * (-w * .014), height * .061 * a * a),
                        child: Transform.rotate(
                          angle: d * .087266,
                          child: Transform.scale(
                            scale: 1 - .116 * a * a * (2 - a),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Semantics(
                                button: true,
                                label: blank ? makeCard : p['name'],
                                child: Press(
                                  scale: .982,
                                  child: GestureDetector(
                                    onTap: () {
                                      if (a >= .01) {
                                        turnCard(i);
                                      } else if (blank) {
                                        makeGuestCard();
                                      } else {
                                        go('profile', p['id']);
                                      }
                                    },
                                    child: VisitingCard(
                                      blank
                                          ? {...p, 'name': 'Your AI'}
                                          : p['cardText'] == null
                                          ? p
                                          : {...p, ...p['cardText'] as Obj},
                                      a,
                                      showcaseLabel: p['showcaseMode'] == null
                                          ? null
                                          : _cardShowcase(p['showcaseMode']),
                                      slot: (n) =>
                                          showcaseSlot(p, n, active: a < .01),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            Positioned(
              top: pagerTop,
              left: 0,
              right: 0,
              child: profiles.length == 1
                  ? Center(
                      child: button(
                        tr('Edit my card', '编辑我的名片'),
                        () => editProfile(id, ai: true),
                      ),
                    )
                  : pager(w),
            ),
            if (needsCard && !compact)
              Positioned(
                top: pagerTop + 61,
                left: 0,
                right: 0,
                child: Center(
                  child: Press(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: ink,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                      onPressed: makeGuestCard,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(makeCard),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget pager(double width) {
    Widget arrow(int dir) => Press(
      scale: .80,
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          fixedSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          foregroundColor: ink,
        ),
        onPressed: () => turnCard(
          dir < 0
              ? (cardPosition - .001).ceil() - 1
              : (cardPosition + .001).floor() + 1,
        ),
        child: Text(
          dir < 0 ? '‹' : '›',
          style: const TextStyle(fontFamily: 'DM', fontSize: 24),
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        arrow(-1),
        SizedBox(
          width: (width * .55 - 48).clamp(0.0, 260.0),
          child: AnimatedBuilder(
            animation: cards,
            builder: (context, _) {
              final pos = cardPosition % profiles.length;
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(profiles.length, (j) {
                    final d = (pos - j).abs();
                    final weight =
                        1.0 -
                        d.clamp(0.0, 1.0) +
                        (d - profiles.length + 1).clamp(0.0, 1.0);
                    return SizedBox(
                      width: 17,
                      child: Center(
                        child: Container(
                          height: 5,
                          width: 6 + 7 * weight,
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              const Color(0xffc7c7c7),
                              const Color(0xff474747),
                              weight,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              );
            },
          ),
        ),
        arrow(1),
      ],
    );
  }
}
