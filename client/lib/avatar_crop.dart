part of 'main.dart';

const _bannerAspect = 390 / 149;

Future<Rect?> _chooseAvatarCrop(
  BuildContext context,
  web.HTMLImageElement image,
  String objectUrl,
  bool ai,
  _Translate tr, {
  bool banner = false,
}) {
  final size = Size(
    image.naturalWidth.toDouble(),
    image.naturalHeight.toDouble(),
  );
  final origin = size.center(Offset.zero);
  final aspect = banner ? _bannerAspect : 1.0;
  final frame = size.aspectRatio > aspect
      ? Size(size.height * aspect, size.height)
      : Size(size.width, size.width / aspect);
  var center = origin;
  var zoom = 1.0, startZoom = 1.0;

  // The preview and the canvas export share the same source rectangle.
  Rect crop() => Rect.fromCenter(
    center: center,
    width: frame.width / zoom,
    height: frame.height / zoom,
  );

  void move(Offset target, double scale) {
    zoom = scale;
    final half = frame / (2 * zoom);
    center = Offset(
      target.dx.clamp(half.width, size.width - half.width),
      target.dy.clamp(half.height, size.height - half.height),
    );
  }

  return showDialog<Rect>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxWidth: 360),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
        child: LayoutBuilder(
          builder: (context, space) {
            final side = ((space.maxHeight - 140) * aspect).clamp(
              space.maxWidth.clamp(0.0, 112.0),
              space.maxWidth,
            );
            return StatefulBuilder(
              builder: (context, update) {
                final rect = crop();
                final ratio = side / rect.width;
                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: tr('Cancel', '取消'),
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                          Expanded(
                            child: Text(
                              banner
                                  ? tr('Adjust cover', '调整顶图')
                                  : tr('Adjust photo', '调整头像'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, crop()),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            child: Text(
                              banner ? tr('Save', '保存') : tr('Done', '完成'),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 12),
                        child: Text(
                          tr('Drag to reposition', '拖动照片调整位置'),
                          style: const TextStyle(
                            color: Color(0xff666666),
                            fontSize: 14,
                          ),
                        ),
                      ),
                      MouseRegion(
                        cursor: SystemMouseCursors.move,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: (_) => startZoom = zoom,
                          onScaleUpdate: (event) {
                            final scale = (startZoom * event.scale).clamp(
                              1.0,
                              4.0,
                            );
                            final oldWidth = frame.width / zoom;
                            final newWidth = frame.width / scale;
                            final focal =
                                event.localFocalPoint / side -
                                Offset(.5, .5 / aspect);
                            final next =
                                center -
                                event.focalPointDelta * (oldWidth / side) +
                                focal * (oldWidth - newWidth);
                            update(() => move(next, scale));
                          },
                          child: SizedBox(
                            width: side,
                            height: side / aspect,
                            child: CustomPaint(
                              foregroundPainter: banner
                                  ? null
                                  : _AvatarMask(ai),
                              child: Stack(
                                clipBehavior: Clip.hardEdge,
                                children: [
                                  Positioned(
                                    left: -rect.left * ratio,
                                    top: -rect.top * ratio,
                                    width: size.width * ratio,
                                    height: size.height * ratio,
                                    child: Image.network(
                                      objectUrl,
                                      fit: BoxFit.fill,
                                      excludeFromSemantics: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.zoom_in_rounded,
                            semanticLabel: tr('Zoom', '缩放'),
                          ),
                          Expanded(
                            child: Slider(
                              min: 1,
                              max: 4,
                              value: zoom,
                              semanticFormatterCallback: (value) =>
                                  '${(value * 100).round()}%',
                              onChanged: (value) =>
                                  update(() => move(center, value)),
                            ),
                          ),
                          IconButton(
                            tooltip: tr('Reset', '重置'),
                            onPressed: () => update(() => move(origin, 1)),
                            icon: const Icon(Icons.restart_alt_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    ),
  );
}

class _AvatarMask extends CustomPainter {
  final bool ai;
  const _AvatarMask(this.ai);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    final outline = RRect.fromRectAndRadius(
      frame,
      Radius.circular(size.width * (ai ? .32 : .5)),
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(frame)
        ..addRRect(outline),
      Paint()..color = const Color(0x88000000),
    );
    canvas.drawRRect(
      outline.deflate(.75),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_AvatarMask oldDelegate) => oldDelegate.ai != ai;
}
