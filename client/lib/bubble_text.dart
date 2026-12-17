// Keep a single message identity for replies, read receipts and attachments.
final _structured = RegExp(
  r'(^|\n)\s*(#{1,6}\s|[-*+]\s|\d+[.)]\s|>\s?|\||-{3,}\s*$|_{3,}\s*$|\*{3,}\s*$|\[[^\]]+\]:\s*\S+)',
  multiLine: true,
);
final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})(.*)$');
final _separator = RegExp(r'<\|bubble\|>', caseSensitive: false);

List<String> bubbleText(String body) {
  final text = body.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
  if (!text.contains('\n') && !_separator.hasMatch(text)) return [text];
  final parts = <String>[];
  final lines = <String>[];
  String? fence;
  void flush() {
    final block = lines.join('\n').trim();
    lines.clear();
    if (block.isEmpty) return;
    if (fence != null || _structured.hasMatch(block)) {
      parts.add(block);
    } else {
      final split = _separator.hasMatch(block) ? _separator : RegExp(r'\n+');
      parts.addAll(
        block.split(split).map((s) => s.trim()).where((s) => s.isNotEmpty),
      );
    }
  }

  for (final line in text.split('\n')) {
    final match = _fence.firstMatch(line);
    final marker = match?.group(1);
    if (fence == null && marker != null) {
      // A nested example belongs with its surrounding list.
      if (line.startsWith(' ') && _structured.hasMatch(lines.join('\n')))
        return [text];
      flush();
      fence = marker;
    } else if (fence != null &&
        marker != null &&
        marker[0] == fence[0] &&
        marker.length >= fence.length &&
        match!.group(2)!.trim().isEmpty) {
      lines.add(line);
      flush();
      fence = null;
      continue;
    }
    lines.add(line);
  }
  flush();
  return parts.isEmpty ? [text] : parts;
}
