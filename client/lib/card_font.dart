part of 'main.dart';

// Flutter repaints text after a font is registered. Never hold the first page
// or a session retry on the download of a full CJK or decorative font.
final _fontRequests = <String>{};
Future<void> _loadFont(String family, String asset) async {
  if (!_fontRequests.add(asset)) return;
  try {
    final loader = FontLoader(family)..addFont(rootBundle.load(asset));
    await loader.load();
  } catch (_) {
    _fontRequests.remove(asset);
  }
}

void _loadSocialFonts() {
  _loadFont('TownEmoji', 'assets/noto-emoji.ttf');
  _loadFont('NotoSC', 'NotoSansSC.ttf');
  _loadFont('CardSong', 'assets/card-song.otf');
  _loadFont('Inria', 'assets/inriaserif.ttf');
  _loadFont('Cormorant', 'assets/cormorant-medium.ttf');
  _loadFont('Cormorant', 'assets/cormorant-italic.ttf');
  _loadFont('Playfair', 'assets/playfair-bold.ttf');
  _loadFont('Playfair', 'assets/playfair-italic.ttf');
  _loadFont('Fell', 'assets/im-fell-english.ttf');
  _loadFont('Cinzel', 'assets/cinzel.ttf');
  _loadFont('Caveat', 'assets/caveat-semibold.ttf');
  _loadFont('EBGaramond', 'assets/eb-garamond-semibold.ttf');
  _loadFont('Marcellus', 'assets/marcellus.ttf');
}

// Numbers match the printed samples. Only the stable id is saved on the AI.
enum _CardFont {
  original(
    'cormorant-italic',
    'Cormorant Garamond',
    'Cormorant',
    italic: true,
    weight: FontWeight.w600,
  ),
  cormorant(
    'cormorant',
    'Cormorant Garamond',
    'Cormorant',
    weight: FontWeight.w500,
  ),
  playfair(
    'playfair-bold',
    'Playfair Display',
    'Playfair',
    weight: FontWeight.w700,
  ),
  fell('fell', 'IM FELL English', 'Fell'),
  cinzel('cinzel', 'Cinzel', 'Cinzel'),
  caveat('caveat', 'Caveat', 'Caveat', weight: FontWeight.w600),
  garamond('garamond', 'EB Garamond', 'EBGaramond', weight: FontWeight.w600),
  baskerville('baskerville', 'Libre Baskerville', 'Baskerville'),
  marcellus('marcellus', 'Marcellus', 'Marcellus'),
  playfairItalic(
    'playfair-italic',
    'Playfair Display',
    'Playfair',
    italic: true,
  ),
  instrument('instrument', 'Instrument Serif', 'Instrument', italic: true),
  inria('inria', 'Inria Serif', 'Inria');

  final String id, label, family;
  final FontWeight weight;
  final bool italic;
  const _CardFont(
    this.id,
    this.label,
    this.family, {
    this.weight = FontWeight.w400,
    this.italic = false,
  });

  static _CardFont fromId(String? id) =>
      values.where((font) => font.id == id).firstOrNull ?? cormorant;

  String get number => (index + 1).toString().padLeft(2, '0');

  TextStyle heading(String text) {
    final chinese =
        RegExp(r'[\u3400-\u9fff]').hasMatch(text) &&
        !RegExp('[a-zA-Z]').hasMatch(text);
    return TextStyle(
      fontFamily: chinese ? 'CardSong' : family,
      fontStyle: !chinese && italic ? FontStyle.italic : FontStyle.normal,
      fontWeight: chinese ? FontWeight.w400 : weight,
      fontFamilyFallback: _cardFallback,
      color: const Color(0xff353332),
      height: 1.08,
    );
  }
}

class _NameFontMenu extends StatelessWidget {
  const _NameFontMenu({
    required this.selected,
    required this.enabled,
    required this.tr,
    required this.onSelected,
  });
  final _CardFont selected;
  final bool enabled;
  final _Translate tr;
  final ValueChanged<_CardFont> onSelected;

  @override
  Widget build(BuildContext context) {
    const numberStyle = TextStyle(
      fontFamily: 'Plex',
      fontSize: 12,
      color: Colors.black54,
    );
    return PopupMenuButton<_CardFont>(
      enabled: enabled,
      tooltip: tr('Name font', '名字字体'),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 5),
      constraints: const BoxConstraints(
        minWidth: 272,
        maxWidth: 272,
        maxHeight: 236,
      ),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onOpened: () => FocusManager.instance.primaryFocus?.unfocus(),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final font in _CardFont.values)
          PopupMenuItem(
            value: font,
            height: 44,
            child: Row(
              children: [
                Text(font.number, style: numberStyle),
                const SizedBox(width: 14),
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      font.label,
                      style: font.heading(font.label).copyWith(fontSize: 21),
                    ),
                  ),
                ),
                SizedBox(
                  width: 22,
                  child: font == selected
                      ? const Icon(Icons.check_rounded, size: 18)
                      : null,
                ),
              ],
            ),
          ),
      ],
      child: SizedBox(
        width: 92,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 32,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Aa',
                  style: selected.heading('Aa').copyWith(fontSize: 21),
                ),
              ),
            ),
            const SizedBox(width: 5),
            Text(selected.number, style: numberStyle),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}
