part of 'main.dart';

const placeholder = Color(0xffc9c9c9);

class VisitingCard extends StatelessWidget {
  final Obj person;
  final double distance;
  const VisitingCard(this.person, this.distance, {super.key});
  @override
  Widget build(BuildContext context) {
    const serif = TextStyle(
      fontFamily: 'Instrument',
      fontStyle: FontStyle.italic,
      color: ink,
    );
    return FittedBox(
      fit: BoxFit.fill,
      child: Container(
        width: 304.44,
        height: 187.48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15.48),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(
                const Color(0x17000000),
                const Color(0x0e000000),
                distance,
              )!,
              offset: const Offset(0, 4),
              blurRadius: 12,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned(
              left: 143.5,
              top: 0,
              bottom: 0,
              right: 0,
              child: ColoredBox(color: placeholder),
            ),
            const Positioned(
              left: 141.5,
              top: 0,
              bottom: 0,
              width: 51.6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white, Color(0x00ffffff)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 13.76,
              top: 17.2,
              child: Text(
                "@${person['handle'] ?? person['id']}",
                style: const TextStyle(
                  fontFamily: 'Plex',
                  fontSize: 8.6,
                  color: Color(0xff636363),
                ),
              ),
            ),
            Positioned(
              left: 12.9,
              top: 36.12,
              child: Text(
                person['name'],
                style: serif.copyWith(fontSize: 40.42, height: 1.30),
              ),
            ),
            const Positioned(
              left: 14.62,
              top: 93.74,
              width: 104.92,
              height: .86,
              child: ColoredBox(color: Color(0xffdedede)),
            ),
            Positioned(
              left: 14.62,
              top: 103.2,
              width: 123,
              child: Text(
                person['bio'],
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.04,
                  fontFamily: 'DM',
                  height: 1.33,
                  color: ink,
                ),
              ),
            ),
            for (int n = 0; n < 3; n++)
              Positioned(
                left: 14.62 + 26.66 * n,
                top: 152.22,
                child: Container(
                  width: 21.5,
                  height: 21.5,
                  decoration: BoxDecoration(
                    color: Color.fromARGB(
                      255,
                      212 - 9 * n,
                      212 - 9 * n,
                      212 - 9 * n,
                    ),
                    borderRadius: BorderRadius.circular(3.44),
                  ),
                ),
              ),
            Positioned(
              bottom: 19,
              right: 14,
              child: Transform.rotate(
                angle: -.087266,
                child: Container(
                  height: 25,
                  padding: const EdgeInsets.symmetric(horizontal: 10.32),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xffe8e8e8),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    person['tag'],
                    style: serif.copyWith(fontSize: 15.48),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension PlazaView on _HomeState {
  Widget gallery() => TweenAnimationBuilder<double>(
    tween: Tween(end: page == 'profile' ? 1.0 : 0.0),
    duration: motion(context, 360),
    curve: const Cubic(.22, .72, .22, 1),
    builder: (context, t, _) => LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final width = w * .780615;
        final height = width * 187.48 / 304.44;
        final center = h * .513;
        final start = Rect.fromCenter(
          center: Offset(w / 2, center),
          width: width,
          height: height,
        );
        final cover = Rect.fromLTWH(0, 72, w, 150);
        final frame = Rect.lerp(start, cover, t)!;
        final reveal = Curves.easeOut.transform(
          ((t - .22) / .78).clamp(0.0, 1.0),
        );
        final header = (h * .065).clamp(5.0, 48.0);
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (t < 1)
                Positioned(
                  left: 20,
                  top: header - 240 * t,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Plaza',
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
                        'Visiting cards',
                        style: const TextStyle(
                          fontFamily: 'DM',
                          fontSize: 15,
                          color: Color(0xff636363),
                        ),
                      ),
                    ],
                  ),
                ),
              if (t < 1)
                Positioned(
                  right: 22,
                  top: header + 8 - 200 * t,
                  child: Semantics(
                    button: true,
                    label: "${me['human']} · 我的",
                    child: Press(
                      child: GestureDetector(
                        onTap: () => go('me'),
                        child: const CircleAvatar(
                          radius: 21,
                          backgroundColor: placeholder,
                        ),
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
                child: IgnorePointer(
                  ignoring: t > 0,
                  child: Offstage(
                    offstage: t == 1,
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
                            if (t > 0 && a < .01)
                              return const SizedBox.shrink();
                            return Transform.translate(
                              offset: Offset(
                                d * (-w * .014 + 85 * t),
                                height * .061 * a * a,
                              ),
                              child: Transform.rotate(
                                angle: d * .087266,
                                child: Transform.scale(
                                  scale: 1 - .116 * a * a * (2 - a),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    child: Semantics(
                                      button: true,
                                      label: "查看 ${p['name']}",
                                      child: Press(
                                        scale: .982,
                                        child: GestureDetector(
                                          onTap: () => a < .01
                                              ? go('profile', p['id'])
                                              : turnCard(i),
                                          child: VisitingCard(p, a),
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
                ),
              ),
              if (t < 1)
                Positioned(
                  top:
                      (start.bottom + 43).clamp(
                        0.0,
                        (h - 48).clamp(0.0, double.infinity),
                      ) +
                      h * .33 * t,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(ignoring: t > 0, child: pager(w)),
                ),
              if (t > 0) ...[
                Positioned(
                  left: 0,
                  right: 0,
                  key: const ValueKey('profile-body'),
                  top: frame.bottom - 150,
                  height: (h - 72).clamp(0.0, double.infinity),
                  child: ClipPath(
                    clipper: _Reveal(reveal),
                    child: ColoredBox(color: paper, child: detail()),
                  ),
                ),
                if (t < 1)
                  Positioned.fromRect(
                    rect: frame,
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15.48 * (1 - t)),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ColoredBox(color: placeholder),
                            Transform.translate(
                              offset: Offset(
                                -frame.width * (t * 1.25).clamp(0.0, 1.0),
                                0,
                              ),
                              child: VisitingCard(other, 0),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  key: const ValueKey('back'),
                  left: 20,
                  top: 16 - 180 * (1 - t),
                  child: button('‹  广场', () => go('plaza')),
                ),
                Positioned(
                  right: 20,
                  top: 16 - 180 * (1 - t),
                  child: button("${me['human']} · 试玩", () => go('me')),
                ),
              ],
            ],
          ),
        );
      },
    ),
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
              return Row(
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
              );
            },
          ),
        ),
        arrow(1),
      ],
    );
  }
}

class _Reveal extends CustomClipper<Path> {
  final double fraction;
  _Reveal(this.fraction);
  @override
  Path getClip(Size size) => Path()
    ..addRect(
      Rect.fromLTRB(
        0,
        fraction == 1 ? 0 : 150 - 42 * fraction,
        size.width,
        150 + (size.height - 150) * fraction,
      ),
    );
  @override
  bool shouldReclip(_Reveal old) => fraction != old.fraction;
}
