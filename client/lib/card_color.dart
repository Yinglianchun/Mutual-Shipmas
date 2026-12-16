part of 'main.dart';

const _defaultTagColor = '#FFD0D0';
Color _hexColor(String hex) =>
    Color(0xff000000 | int.parse(hex.substring(1), radix: 16));

class _ColorDot extends StatelessWidget {
  final String value;
  final bool chosen;
  const _ColorDot(this.value, {this.chosen = false});
  @override
  Widget build(BuildContext context) {
    final color = _hexColor(value);
    return Container(
      width: 25,
      height: 25,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.black12),
      ),
      child: chosen
          ? Icon(
              Icons.check_rounded,
              size: 17,
              color: color.computeLuminance() < .18 ? Colors.white : ink,
            )
          : null,
    );
  }
}

Future<String?> _chooseTagColor(
  BuildContext context,
  _Translate tr,
  String label,
  String text,
  String initial,
  bool upper,
) async {
  const colors = [
    _defaultTagColor,
    '#FFDDB2',
    '#F8EBAB',
    '#CDE4CD',
    '#BCDBE6',
    '#D4CBF1',
    '#EEB7D2',
    '#566B79',
    '#333333',
    '#FFFFFF',
  ];
  final hex = TextEditingController(text: initial.substring(1));
  String? value = initial.toUpperCase();
  final route = DialogRoute<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(14),
        constraints: const BoxConstraints(maxWidth: 330),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              SizedBox(
                height: 66,
                child: Center(
                  child: Transform.scale(
                    scale: 1.26,
                    child: _CardTag(
                      text.trim().isEmpty
                          ? tr('Your words', '你的短句')
                          : text.trim(),
                      upper: upper,
                      color: value ?? initial,
                    ),
                  ),
                ),
              ),
              for (int row = 0; row < 2; row++)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final color in colors.skip(row * 5).take(5))
                      IconButton(
                        tooltip: color,
                        onPressed: () => update(() {
                          value = color;
                          hex.text = color.substring(1);
                        }),
                        icon: _ColorDot(color, chosen: color == value),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              TextField(
                controller: hex,
                onChanged: (s) => update(() {
                  final v = s.trim().replaceFirst(RegExp(r'^#'), '');
                  value = RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(v)
                      ? '#' + v.toUpperCase()
                      : null;
                }),
                decoration: InputDecoration(
                  labelText: value == null
                      ? tr('Use six hex digits', '请输入六位十六进制色号')
                      : tr('Custom color', '自定义颜色'),
                  prefixText: '# ',
                  filled: true,
                  fillColor: paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr('Cancel', '取消')),
                  ),
                  FilledButton(
                    onPressed: value == null
                        ? null
                        : () => Navigator.pop(ctx, value),
                    child: Text(tr('Done', '完成')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final result = await Navigator.of(context).push(route);
  await route.completed;
  hex.dispose();
  return result;
}

class _CardControls extends StatelessWidget {
  final _Translate tr;
  final String? mode;
  final bool busy, hasPhoto, matchPhoto;
  final VoidCallback onShowcase, onChange, onRemove;
  final ValueChanged<bool> onPaper;
  const _CardControls({
    required this.tr,
    required this.mode,
    required this.busy,
    required this.hasPhoto,
    required this.matchPhoto,
    required this.onShowcase,
    required this.onChange,
    required this.onRemove,
    required this.onPaper,
  });

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
        ),
        const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              flex: 11,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: busy ? null : onShowcase,
                child: label(_showcaseLabel(mode, tr)),
              ),
            ),
            Expanded(
              flex: 11,
              child: PopupMenuButton<bool>(
                tooltip: tr('Card color', '卡片颜色'),
                enabled: !busy,
                position: PopupMenuPosition.under,
                color: Colors.white,
                onSelected: onPaper,
                itemBuilder: (_) => [
                  for (final v in [false, true])
                    PopupMenuItem(
                      value: v,
                      child: Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.black12),
                              gradient: v
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xffc5e1ee),
                                        Color(0xfff6d7cb),
                                      ],
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            v ? tr('Match photo', '跟随图片') : tr('White', '纯白'),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 18,
                            child: matchPhoto == v
                                ? const Icon(Icons.check_rounded, size: 18)
                                : null,
                          ),
                        ],
                      ),
                    ),
                ],
                child: label(tr('Card color', '卡片颜色')),
              ),
            ),
            Expanded(
              flex: 9,
              child: !hasPhoto
                  ? TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: busy ? null : onChange,
                      child: Text(tr('Avatar', '头像')),
                    )
                  : PopupMenuButton<bool>(
                      tooltip: tr('Avatar', '头像'),
                      enabled: !busy,
                      position: PopupMenuPosition.under,
                      color: Colors.white,
                      onSelected: (change) => change ? onChange() : onRemove(),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: true,
                          child: Text(tr('Change avatar', '更换头像')),
                        ),
                        PopupMenuItem(
                          value: false,
                          child: Text(tr('Remove avatar', '移除头像')),
                        ),
                      ],
                      child: label(tr('Avatar', '头像')),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// Use the decoded avatar shown on the card. The left and bottom edges are
// where the picture fades into the paper; sample separate bands for the wash.
Future<List<Color>> _edgeColors(ImageProvider source) async {
  final stream = source.resolve(ImageConfiguration.empty);
  final ready = Completer<ImageInfo>();
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (frame, _) {
      stream.removeListener(listener);
      ready.complete(frame);
    },
    onError: (Object error, StackTrace? stack) {
      stream.removeListener(listener);
      ready.completeError(error, stack);
    },
  );
  stream.addListener(listener);
  final frame = await ready.future;
  try {
    final image = frame.image;
    final bytes = await image.toByteData();
    if (bytes == null) return _whitePaper;
    Color band(int n) {
      int r = 0, g = 0, b = 0, count = 0;
      void sample(double x, double y) {
        final px = (x * (image.width - 1)).round(),
            py = (y * (image.height - 1)).round();
        final i = (py * image.width + px) * 4;
        r += bytes.getUint8(i);
        g += bytes.getUint8(i + 1);
        b += bytes.getUint8(i + 2);
        count++;
      }

      for (int i = 0; i < 30; i++) {
        final t = (i + .5) / 30;
        for (final depth in [.015, .05, .09]) {
          sample(depth, (n + t) / 3);
          if (n != 1) sample(t, n == 0 ? depth : 1 - depth);
        }
      }
      final hsl = HSLColor.fromColor(
        Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count),
      );
      return hsl
          .withLightness(.845 + .155 * hsl.lightness)
          .withSaturation(.82 * hsl.saturation)
          .toColor();
    }

    return [band(0), band(1), band(2)];
  } finally {
    frame.dispose();
  }
}

const _whitePaper = [Colors.white, Colors.white, Colors.white];

class _CardPaper extends StatefulWidget {
  final String url;
  final bool match;
  const _CardPaper({required this.url, required this.match});
  @override
  State<_CardPaper> createState() => _CardPaperState();
}

class _CardPaperState extends State<_CardPaper> {
  late ImageProvider source = _photoSource(widget.url);
  Future<List<Color>>? palette;
  Widget? paper;
  @override
  void didUpdateWidget(_CardPaper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.match != widget.match) {
      paper = null;
    }
    if (oldWidget.url != widget.url) {
      source = _photoSource(widget.url);
      palette = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.match) palette ??= _edgeColors(source);
    // Keep the photo, masks and sampled paper intact while the card text changes.
    return paper ??= RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          FutureBuilder<List<Color>>(
            future: palette,
            builder: (ctx, snapshot) => AnimatedContainer(
              duration: motion(ctx, 220),
              curve: glide,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: const Alignment(-.43, -1),
                  end: const Alignment(.12, 1),
                  colors:
                      widget.match &&
                          snapshot.connectionState == ConnectionState.done
                      ? snapshot.data ?? _whitePaper
                      : _whitePaper,
                ),
              ),
            ),
          ),
          Positioned(
            left: 120,
            top: 0,
            bottom: 29,
            right: 0,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                colors: [Colors.transparent, Color(0x12ffffff), Colors.white],
                stops: [0, .095, .35],
              ).createShader(bounds),
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.transparent, Color(0xb5ffffff), Colors.white],
                  stops: [.02, .13, .24],
                ).createShader(bounds),
                // Keep the photo inside the shader boundary on fractional card scales.
                child: Padding(
                  padding: const EdgeInsets.only(left: 2, bottom: 2),
                  child: Image(
                    image: source,
                    gaplessPlayback: widget.url.startsWith('data:'),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
