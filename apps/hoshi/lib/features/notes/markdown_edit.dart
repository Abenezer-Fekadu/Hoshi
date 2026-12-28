import 'package:flutter/services.dart';

/// Puts [mark] around what is selected, or takes it away again.
TextEditingValue wrapSelection(TextEditingValue value, String mark) {
  final (text, range) = _of(value);
  final inside = range.textInside(text);
  final before = text.substring(0, range.start);
  final after = text.substring(range.end);
  final n = mark.length;
  if (before.endsWith(mark) && after.startsWith(mark)) {
    return _value(
      before.substring(0, before.length - n) + inside + after.substring(n),
      range.start - n,
      range.end - n,
    );
  }
  return _value(
    '$before$mark$inside$mark$after',
    range.start + n,
    range.end + n,
  );
}

/// Begins the selected lines with [mark], or takes it away where all have it.
/// Marks of other kinds of lines are replaced.
TextEditingValue markLines(TextEditingValue value, String mark) {
  final (text, range) = _of(value);
  final from = range.start == 0
      ? 0
      : text.lastIndexOf('\n', range.start - 1) + 1;
  final next = text.indexOf('\n', range.end);
  final to = next < 0 ? text.length : next;
  final lines = text.substring(from, to).split('\n');
  final numbered = mark == '1. ';
  final kind = numbered
      ? RegExp(r'^\d+\. ')
      : RegExp('^${RegExp.escape(mark)}');
  // A box is also a bullet, so that has to be a bullet without a box.
  bool has(String line) =>
      kind.hasMatch(line) && (mark != '- ' || !_box.hasMatch(line));
  final remove = lines.every(has);
  final changed = [
    for (final (index, line) in lines.indexed)
      if (remove)
        line.replaceFirst(kind, '')
      else
        '${numbered ? '${index + 1}. ' : mark}'
            '${line.replaceFirst(_marks, '')}',
  ].join('\n');
  final end = from + changed.length;
  return _value(
    text.replaceRange(from, to, changed),
    range.isCollapsed
        ? (range.start + changed.length - (to - from)).clamp(from, end)
        : from,
    end - (range.isCollapsed ? to - range.end : 0).clamp(0, changed.length),
  );
}

/// Makes the selection the words of a link and selects where its address goes.
TextEditingValue insertLink(TextEditingValue value) {
  final (text, range) = _of(value);
  final inside = range.textInside(text);
  final isAddress = RegExp(r'^https?://\S+$').hasMatch(inside);
  final words = isAddress || inside.isEmpty ? 'words' : inside;
  final address = isAddress ? inside : 'https://';
  final start = isAddress ? range.start + 1 : range.start + words.length + 3;
  return _value(
    text.replaceRange(range.start, range.end, '[$words]($address)'),
    start,
    start + (isAddress ? words.length : address.length),
  );
}

/// Goes on with a list on the next line, and ends it on an empty one.
class ListContinuer extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final at = newValue.selection.baseOffset;
    if (newValue.text.length != oldValue.text.length + 1 ||
        !newValue.selection.isCollapsed ||
        at < 1 ||
        newValue.text[at - 1] != '\n') {
      return newValue;
    }
    final text = newValue.text;
    final from = at < 2 ? 0 : text.lastIndexOf('\n', at - 2) + 1;
    final line = text.substring(from, at - 1);
    final match = RegExp(r'^(\s*)([-*] \[[ xX]\] |[-*] |(\d+)\. |> )(.*)$')
        .firstMatch(line);
    if (match == null) return newValue;
    if (match[4]!.trim().isEmpty) {
      return _value(text.replaceRange(from, at, ''), from, from);
    }
    final mark = match[3] != null
        ? '${int.parse(match[3]!) + 1}. '
        : match[2]!.replaceFirst(RegExp('[xX]'), ' ');
    final begin = '${match[1]}$mark';
    return _value(
      text.replaceRange(at, at, begin),
      at + begin.length,
      at + begin.length,
    );
  }
}

/// [text] with the box that is drawn as number [index] ticked or not. The same
/// text when that box is not as the person saw it.
String toggleBox(String text, int index, {required bool checked}) {
  final lines = text.split('\n');
  final boxes = _drawnBoxes(lines);
  if (index >= boxes.length) return text;
  final at = boxes[index];
  final match = _anyBox.firstMatch(lines[at])!;
  if ((match[2] != ' ') != checked) return text;
  lines[at] = '${match[1]}${checked ? ' ' : 'x'}${match[3]}';
  return lines.join('\n');
}

int countBoxes(String text) => _drawnBoxes(text.split('\n')).length;

/// The lines with a box, in the order they are drawn: what is indented below
/// one comes before it.
List<int> _drawnBoxes(List<String> lines) {
  final drawn = <int>[];
  final open = <({int line, int indent})>[];
  String? fence;
  for (final (index, line) in lines.indexed) {
    if (RegExp(r'^\s*(```|~~~)').firstMatch(line) case final match?) {
      if (fence == null) {
        fence = match[1];
      } else if (fence == match[1]) {
        fence = null;
      }
      continue;
    }
    if (fence != null) continue;
    final match = _anyBox.firstMatch(line);
    if (match == null) continue;
    final indent = line.length - line.trimLeft().length;
    while (open.isNotEmpty && open.last.indent >= indent) {
      drawn.add(open.removeLast().line);
    }
    open.add((line: index, indent: indent));
  }
  return [...drawn, for (final box in open.reversed) box.line];
}

final _anyBox = RegExp(r'^(\s*(?:[-*+]|\d+[.)])\s+\[)([ xX])(\]\s.*)$');
final _box = RegExp(r'^- \[[ xX]\] ');
final _marks = RegExp(r'^(#{1,6} |- \[[ xX]\] |[-*] |\d+\. |> )');

(String, TextRange) _of(TextEditingValue value) => (
  value.text,
  value.selection.isValid
      ? TextRange(start: value.selection.start, end: value.selection.end)
      : TextRange.collapsed(value.text.length),
);

TextEditingValue _value(String text, int start, int end) => TextEditingValue(
  text: text,
  selection: TextSelection(baseOffset: start, extentOffset: end),
);
