part of 'main.dart';

const placeholder = Color(0xffc9c9c9);

// The two printed captions use the same tilt and tint as the Figma card.
// Scale the 517px artwork to the carousel's native width before fitting the text.
class _CardTag extends StatelessWidget {
  final String text;
  const _CardTag(this.text);

  @override
  Widget build(BuildContext context) {
    const scale = 304.44 / 517;
    final first = text.characters.first;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.rotationX(.2684)
        ..rotateY(.2707)
        ..rotateZ(-.1585),
      child: Container(
        height: 26.13 * scale,
        constraints: const BoxConstraints(maxWidth: 156),
        padding: const EdgeInsets.symmetric(horizontal: 15.94 * scale),
        decoration: const BoxDecoration(
          color: Color(0x96ffd0d0),
          borderRadius: BorderRadius.all(Radius.circular(99)),
          boxShadow: [
            BoxShadow(
              color: Color(0x40885a5a),
              offset: Offset(0, 4 * scale),
              blurRadius: 4 * scale,
              spreadRadius: 3 * scale,
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: first,
                  style: const TextStyle(fontSize: 20 * scale),
                ),
                TextSpan(text: text.substring(first.length)),
              ],
            ),
            style: const TextStyle(
              fontFamily: 'Inria',
              fontSize: 16 * scale,
              height: 1.15,
              color: Colors.black,
            ),
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}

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
            Positioned(
              left: 143.5,
              top: 0,
              bottom: 0,
              right: 0,
              child: ColoredBox(
                color: placeholder,
                child: person['avatar'] == null
                    ? null
                    : Image(
                        image: _photoSource(person['avatar']),
                        fit: BoxFit.cover,
                      ),
              ),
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
              width: 130,
              height: 52,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  person['name'],
                  style: serif.copyWith(fontSize: 40.42, height: 1.30),
                ),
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
            if ((person['tag2'] ?? '').isNotEmpty)
              Positioned(left: 124, top: 79.4, child: _CardTag(person['tag2'])),
            if (person['tag'].isNotEmpty)
              Positioned(
                right: 15.8,
                top: 152.6,
                child: _CardTag(person['tag']),
              ),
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
      final height = width * 187.48 / 304.44;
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
