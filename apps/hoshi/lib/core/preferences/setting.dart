/// One thing that can be set: where it is stored, what it is until then, and
/// how it is written down. Unknown stored values count as not set.
abstract class Setting<T extends Object> {
  const Setting(this.key, this.fallback);

  final String key;
  final T fallback;

  T? decode(String text);
  String encode(T value) => '$value';
}

class Toggle extends Setting<bool> {
  const Toggle(super.key, super.fallback);

  @override
  bool? decode(String text) => bool.tryParse(text);
}

class TextSetting extends Setting<String> {
  const TextSetting(super.key, [super.fallback = '']);

  @override
  String decode(String text) => text;
}

/// One of a few numbers.
class NumberSetting extends Setting<double> {
  const NumberSetting(super.key, super.fallback, this.options);

  final List<double> options;

  @override
  double? decode(String text) {
    final value = double.tryParse(text);
    return options.contains(value) ? value : null;
  }
}

class Choice<T extends Enum> extends Setting<T> {
  const Choice(super.key, super.fallback, this.options);

  final List<T> options;

  @override
  T? decode(String text) => options.asNameMap()[text];

  @override
  String encode(T value) => value.name;
}

typedef SavedPart = ({String id, bool shown});

/// Things in an order of the person's own, some of them hidden. Stored as
/// their ids, with a minus before the hidden ones.
class Arrangement extends Setting<List<SavedPart>> {
  const Arrangement(String key) : super(key, const []);

  @override
  List<SavedPart> decode(String text) => [
    for (final id in text.split(','))
      if (id.isNotEmpty)
        id.startsWith('-')
            ? (id: id.substring(1), shown: false)
            : (id: id, shown: true),
  ];

  @override
  String encode(List<SavedPart> value) =>
      value.map((part) => '${part.shown ? '' : '-'}${part.id}').join(',');
}
