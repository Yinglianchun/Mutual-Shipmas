part of 'main.dart';

class _MutualDialog extends StatelessWidget {
  final Widget title;
  final Widget? content, portrait;
  final List<Widget> actions;
  final bool danger;
  const _MutualDialog({
    required this.title,
    this.content,
    this.portrait,
    required this.actions,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.circular(14),
    );
    final theme = Theme.of(context);
    final compact =
        MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    Widget action(int index) {
      final primary = index == actions.length - 1;
      final bg = primary ? (danger ? const Color(0xffac3933) : ink) : paper;
      final fg = primary ? Colors.white : ink;
      return Press(
        scale: .975,
        child: TextButtonTheme(
          data: TextButtonThemeData(
            style: TextButton.styleFrom(
              backgroundColor: bg,
              foregroundColor: fg,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              minimumSize: const Size(0, 46),
            ),
          ),
          child: FilledButtonTheme(
            data: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: bg,
                foregroundColor: fg,
                disabledBackgroundColor: grey,
                disabledForegroundColor: Colors.black45,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                minimumSize: const Size(0, 46),
              ),
            ),
            child: actions[index],
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 388),
        child: Theme(
          data: theme.copyWith(
            inputDecorationTheme: InputDecorationThemeData(
              filled: true,
              fillColor: paper,
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: const BorderSide(color: Color(0xff979797)),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              floatingLabelBehavior: FloatingLabelBehavior.auto,
              hintStyle: const TextStyle(color: Colors.black45, fontSize: 15),
            ),
          ),
          child: AnimatedSize(
            duration: motion(context, actions.isEmpty ? 380 : 0),
            curve: glide,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(23, 25, 23, 21),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (portrait != null) ...[
                        portrait!,
                        const SizedBox(width: 13),
                      ],
                      Expanded(
                        child: Semantics(
                          namesRoute: true,
                          header: true,
                          child: DefaultTextStyle.merge(
                            style: const TextStyle(
                              fontSize: 21,
                              height: 1.25,
                              letterSpacing: -.35,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                            child: title,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (content != null) ...[
                    const SizedBox(height: 16),
                    DefaultTextStyle.merge(
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.55,
                        color: Color(0xff616161),
                      ),
                      child: content!,
                    ),
                  ],
                  if (actions.isNotEmpty) const SizedBox(height: 22),
                  if (actions.length == 2 && !compact)
                    Row(
                      children: [
                        Expanded(flex: 4, child: action(0)),
                        const SizedBox(width: 10),
                        Expanded(flex: 6, child: action(1)),
                      ],
                    )
                  else
                    for (int i = actions.length - 1; i >= 0; i--) ...[
                      if (i != actions.length - 1) const SizedBox(height: 8),
                      action(i),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

OverlayEntry? _activeNotice;
Timer? _noticeTimer;

void _notice(BuildContext context, String message, {bool success = false}) {
  _noticeTimer?.cancel();
  _activeNotice?.remove();
  final visible = ValueNotifier(true);
  final entry = OverlayEntry(
    builder: (ctx) => Positioned(
      top: MediaQuery.paddingOf(ctx).top + 16,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Center(
          child: ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (ctx, show, child) => TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: show ? 1 : 0),
              duration: motion(ctx, show ? 230 : 160),
              curve: Curves.easeOutCubic,
              builder: (_, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, -10 * (1 - t)),
                  child: child,
                ),
              ),
              child: child,
            ),
            child: Semantics(
              liveRegion: true,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 380),
                padding: const EdgeInsets.fromLTRB(15, 12, 18, 12),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(23),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 20,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      success
                          ? Icons.check_circle_outline_rounded
                          : Icons.info_outline_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        message,
                        style: const TextStyle(
                          decoration: TextDecoration.none,
                          fontFamily: 'DM',
                          fontFamilyFallback: _uiFallback,
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                          height: 1.4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  _activeNotice = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
  _noticeTimer = Timer(Duration(milliseconds: success ? 2000 : 3100), () {
    visible.value = false;
    _noticeTimer = Timer(const Duration(milliseconds: 180), () {
      entry.remove();
      _activeNotice = null;
    });
  });
}
