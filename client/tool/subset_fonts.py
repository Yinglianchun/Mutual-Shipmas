"""Run with fonttools after changing Chinese UI copy. Both original fonts stay available in the app."""

from pathlib import Path

from fontTools import subset

client = Path(__file__).resolve().parents[1]
assets = client / "assets"


def build(source, output, text):
    options = subset.Options()
    options.hinting = False
    options.recalc_timestamp = False
    font = subset.load_font(source, options)
    selection = subset.Subsetter(options=options)
    selection.populate(text=text)
    selection.subset(font)
    subset.save_font(font, assets / output, options)


files = [*sorted((client / "lib").glob("*.dart")), client.parent / "guest-scene.js"]
copy = "".join(path.read_text(encoding="utf-8") for path in files)
build(client / "NotoSansSC.ttf", "interface-sc.ttf", copy)
build(assets / "card-song.otf", "welcome-song.otf", (client / "lib/sign_in.dart").read_text(encoding="utf-8"))
