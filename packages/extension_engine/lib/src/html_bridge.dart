import 'package:html/dom.dart';
import 'package:html/parser.dart' as parser;

/// Lets JavaScript query HTML that is parsed and kept on the Dart side.
///
/// JavaScript only ever holds integer handles. They stay valid until [clear],
/// which the engine calls once no extension call is running.
class HtmlBridge {
  final _nodes = <int, Node>{};
  var _nextHandle = 1;

  int parse(String source) => _store(parser.parse(source));

  List<int> select(int handle, String selector) =>
      _queryAll(handle, selector).map(_store).toList();

  int? selectOne(int handle, String selector) {
    final found = _queryAll(handle, selector);
    return found.isEmpty ? null : _store(found.first);
  }

  /// Text with runs of whitespace collapsed, the way a browser shows it.
  String text(int handle) =>
      (switch (_node(handle)) {
                Document(:final documentElement) => documentElement?.text,
                final node => node.text,
              } ??
              '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

  /// Text exactly as written. Needed for the contents of `<script>`.
  String rawText(int handle) => _node(handle).text ?? '';

  String html(int handle) => switch (_node(handle)) {
    final Element element => element.innerHtml,
    final Document document => document.outerHtml,
    _ => '',
  };

  String? attribute(int handle, String name) => _node(handle).attributes[name];

  void clear() => _nodes.clear();

  List<Element> _queryAll(int handle, String selector) {
    try {
      return switch (_node(handle)) {
        final Document document => document.querySelectorAll(selector),
        final Element element => element.querySelectorAll(selector),
        _ => const [],
      };
    } on Object catch (error) {
      if (error is StateError) rethrow;
      throw FormatException('Unsupported CSS selector: $selector');
    }
  }

  int _store(Node node) {
    final handle = _nextHandle++;
    _nodes[handle] = node;
    return handle;
  }

  Node _node(int handle) =>
      _nodes[handle] ??
      (throw StateError(
        'This element is no longer available. Do not keep elements between '
        'calls; store the text or attribute you need.',
      ));
}
