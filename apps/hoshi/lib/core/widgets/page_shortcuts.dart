import 'package:material_ui/material_ui.dart';

/// Keyboard shortcuts for a whole page.
///
/// Shortcuts only work while something on the page has the focus. When a menu
/// or button that had it goes away, nothing does, so the page takes it back.
class PageShortcuts extends StatefulWidget {
  const PageShortcuts({super.key, required this.bindings, required this.child});

  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;

  @override
  State<PageShortcuts> createState() => _PageShortcutsState();
}

class _PageShortcutsState extends State<PageShortcuts> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_takeBack);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_takeBack);
    _focus.dispose();
    super.dispose();
  }

  void _takeBack() {
    // A scope with the focus means that nothing inside it wants it.
    if (FocusManager.instance.primaryFocus is FocusScopeNode &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: widget.bindings,
    child: Focus(focusNode: _focus, autofocus: true, child: widget.child),
  );
}
