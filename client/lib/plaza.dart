part of 'main.dart';

const placeholder = Color(0xffc9c9c9);

const _cardFallback = ['CardSong', 'NotoSC'];
const _stock = Colors.white;

class _CardTag extends StatelessWidget {
  final String text;
  final bool upper;
  const _CardTag(this.text, {this.upper = false});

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
  Widget build(BuildContext context) => Transform(
    alignment: Alignment.center,
    transform: Matrix4.rotationX(.2684)
      ..rotateY(.2707)
      ..rotateZ(-.1585),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.6),
      decoration: const BoxDecoration(
        color: Color(0x96ffd0d0),
        borderRadius: BorderRadius.all(Radius.circular(99)),
        boxShadow: [
          BoxShadow(
            color: Color(0x40885a5a),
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
          style: style,
          textScaler: TextScaler.noScaling,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}

class VisitingCard extends StatelessWidget {
  static const width = 304.44;
  static const ratio = 518 / 369;
  static const height = width / ratio;
  final Obj person;
  final double distance;
  final String introduction;
  final String? showcaseLabel;
  final Widget Function(int index) slot;

  const VisitingCard(
    this.person,
    this.distance, {
    required this.introduction,
    required this.showcaseLabel,
    required this.slot,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    const serif = TextStyle(
      fontFamily: 'Cormorant',
      fontStyle: FontStyle.italic,
      fontWeight: FontWeight.w600,
      fontFamilyFallback: _cardFallback,
      color: Color(0xff353332),
      height: 1.08,
    );
    TextStyle heading(String text) => RegExp(r'[\u3400-\u9fff]').hasMatch(text)
        ? serif.copyWith(
            fontFamily: 'CardSong',
            fontStyle: FontStyle.normal,
            fontWeight: FontWeight.w400,
          )
        : serif;
    return FittedBox(
      fit: BoxFit.contain,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: _stock,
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
            if (person['avatar'] != null) ...[
              Positioned(
                left: 120,
                top: 0,
                bottom: 29,
                right: 0,
                child: Image(
                  image: _photoSource(person['avatar']),
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                left: 118,
                top: 0,
                bottom: 28,
                width: 66,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _stock,
                        _stock.withAlpha(237),
                        _stock.withAlpha(0),
                      ],
                      stops: const [0, .30, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 118,
                right: 0,
                bottom: 28,
                height: 45,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        _stock.withAlpha(0),
                        _stock.withAlpha(74),
                        _stock,
                      ],
                      stops: const [0, .46, 1],
                    ),
                  ),
                ),
              ),
            ],
            Positioned(
              left: 15,
              top: 14,
              child: Text(
                "@${person['handle'] ?? person['id']}",
                style: const TextStyle(
                  fontFamily: 'Plex',
                  fontSize: 8.6,
                  color: Color(0xff605f5e),
                ),
              ),
            ),
            const Positioned(
              left: 15,
              top: 29,
              width: 23,
              height: .7,
              child: ColoredBox(color: Color(0xffa5a2a0)),
            ),
            Positioned(
              left: 14,
              top: 35,
              width: 127,
              height: 38,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  person['name'],
                  style: heading(person['name']).copyWith(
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
                top: 83,
                child: Text(
                  introduction,
                  style: heading(introduction).copyWith(fontSize: 16.5),
                ),
              ),
              if (!person['bio'].startsWith('“'))
                const Positioned(
                  left: 9,
                  top: 101,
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
                top: 105,
                width: 118,
                child: Text(
                  person['bio'],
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
              top: 152,
              width: 128,
              height: .65,
              child: ColoredBox(color: Color(0xffdddddd)),
            ),
            if (showcaseLabel != null)
              Positioned(
                top: 154.5,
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
                left: 10 + 41.5 * n,
                top: 164,
                width: 41,
                height: 45,
                child: slot(n),
              ),
            if ((person['tag2'] ?? '').isNotEmpty)
              Positioned(
                left: 146,
                top: 89,
                child: _CardTag(person['tag2'], upper: true),
              ),
            if (person['tag'].isNotEmpty)
              Positioned(right: 16, top: 174, child: _CardTag(person['tag'])),
          ],
        ),
      ),
    );
  }
}

extension PlazaView on _HomeState {
  Widget gallery() => LayoutBuilder(
    builder: (context, c) {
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
                  Text(
                    tr('Plaza', '广场'),
                    style: TextStyle(
                      fontFamily: 'DM',
                      color: ink,
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('Visiting cards', '名片广场'),
                    style: const TextStyle(
                      fontFamily: 'DM',
                      fontSize: 15,
                      color: Color(0xff636363),
                    ),
                  ),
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
                  final p = profiles[i % profiles.length];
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
                                label: p['name'],
                                child: Press(
                                  scale: .982,
                                  child: GestureDetector(
                                    onTap: () => a < .01
                                        ? go('profile', p['id'])
                                        : turnCard(i),
                                    child: VisitingCard(
                                      p,
                                      a,
                                      introduction: tr("Introduction", "自介"),
                                      showcaseLabel: p['showcaseMode'] == null
                                          ? null
                                          : _showcaseLabel(
                                              p['showcaseMode'],
                                              tr,
                                            ),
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
              top: (start.bottom + 43).clamp(
                0.0,
                (h - 48).clamp(0.0, double.infinity),
              ),
              left: 0,
              right: 0,
              child: pager(w),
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
