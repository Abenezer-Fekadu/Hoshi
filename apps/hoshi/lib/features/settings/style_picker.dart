import 'package:material_ui/material_ui.dart';

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../../core/haptics.dart';
import '../../core/widgets/motion.dart';

/// Styles to swipe through or to choose by name, each shown as it will look. The
/// one in view is the one that is used.
class StylePicker<T extends Enum> extends StatefulWidget {
  const StylePicker({
    super.key,
    required this.options,
    required this.value,
    required this.label,
    required this.description,
    required this.height,
    required this.style,
    required this.preview,
    required this.onChanged,
  });

  final List<T> options;
  final T value;
  final String Function(T option) label;
  final String Function(T option) description;

  /// Of the preview.
  final double height;

  /// The style of cards with an option chosen.
  final CardStyle Function(CardStyle now, T option) style;
  final WidgetBuilder preview;
  final ValueChanged<T> onChanged;

  @override
  State<StylePicker<T>> createState() => _StylePickerState<T>();
}

class _StylePickerState<T extends Enum> extends State<StylePicker<T>> {
  late final _pages = PageController(initialPage: _index);

  /// Where a movement that was not made with a finger is going, so that the
  /// pages on the way are not chosen.
  int? _going;

  int get _index => widget.options.indexOf(widget.value);

  @override
  void didUpdateWidget(StylePicker<T> old) {
    super.didUpdateWidget(old);
    // Somebody went back to the first settings.
    if (_going == null &&
        _pages.hasClients &&
        !_pages.position.isScrollingNotifier.value &&
        _pages.page?.round() != _index) {
      // Not while the page is being built, because moving tells others.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pages.hasClients) return;
        _going = _index;
        _pages.jumpToPage(_index);
        _going = null;
      });
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _choose(int index) {
    Haptics.choose();
    widget.onChanged(widget.options[index]);
  }

  Future<void> _go(int index) async {
    if (index == _index) return;
    _going = index;
    _choose(index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      await _pages.animateToPage(
        index,
        duration: Motion.glide,
        curve: Motion.settle,
      );
    }
    if (_going == index) _going = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final index = _index;
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _pages,
            itemCount: widget.options.length,
            onPageChanged: (page) {
              if (_going == null) _choose(page);
            },
            itemBuilder: (context, page) => ExcludeSemantics(
              child: Theme(
                data: theme.copyWith(
                  extensions: [
                    widget.style(CardStyle.of(context), widget.options[page]),
                  ],
                ),
                child: IgnorePointer(
                  child: ExcludeFocus(child: Builder(builder: widget.preview)),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 0),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (page, option) in widget.options.indexed)
                ChoiceChip(
                  label: Text(widget.label(option)),
                  showCheckmark: false,
                  selected: page == index,
                  onSelected: (_) => _go(page),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 4, gutter, 12),
          child: Text(
            widget.description(widget.value),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
