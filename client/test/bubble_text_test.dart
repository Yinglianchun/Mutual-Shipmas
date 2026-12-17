import '../lib/bubble_text.dart';

void check(String body, List<String> expected) {
  final result = bubbleText(body);
  if (result.length != expected.length ||
      result.indexed.any((e) => e.$2 != expected[e.$1])) {
    throw StateError('Expected $expected, got $result');
  }
}

void main() {
  check('  进门\r\n嗝儿～🍼\n\n捂住嘴\n旺仔？  ', ['进门', '嗝儿～🍼', '捂住嘴', '旺仔？']);
  check('first\nline <|bubble|> second', ['first\nline', 'second']);
  check('', ['']); // A media-only message still has a bubble.
  for (final block in [
    '# Notes\nfirst\nsecond',
    'List\n- first\n- second',
    '1. one\n2. two',
    '> quote\n> reply',
    '| A | B |\n|---|---|\n| 1 | 2 |',
    '~~~\ncode\n<|bubble|>\n~~~',
    '```dart\nunfinished\ncode',
    '- example\n  ```\n  code\n  ```\n- another',
  ]) {
    check(block, [block]);
  }
  const fence = '````md\n```\ncode\n```\n````';
  check('hi\nthere\n$fence\nbye', ['hi', 'there', fence, 'bye']);
}
