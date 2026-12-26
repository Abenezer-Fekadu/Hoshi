import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/privacy/pin.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/motion.dart';

/// Keys for a PIN. The keyboard of a computer works too.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onDone,
    this.message,
    this.enabled = true,
    this.corner,
  });

  final String title;
  final String? message;
  final bool enabled;

  /// Takes the place left of the zero.
  final Widget? corner;

  /// What was typed is forgotten afterwards.
  final Future<void> Function(String pin) onDone;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  final _focus = FocusNode();
  var _pin = '';
  var _busy = false;

  bool get _ready => widget.enabled && !_busy;

  @override
  void initState() {
    super.initState();
    // Not with autofocus: the pages behind a lock may already have it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _type(String digit) {
    if (!_ready || _pin.length >= Pin.longest) return;
    HapticFeedback.selectionClick().ignore();
    setState(() => _pin += digit);
  }

  void _erase() {
    if (!_ready || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _done() async {
    if (!_ready || _pin.length < Pin.shortest) return;
    setState(() => _busy = true);
    try {
      await widget.onDone(_pin);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pin = '';
        });
      }
    }
  }

  KeyEventResult _key(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      _erase();
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _done().ignore();
    } else if (event.character case final digit?
        when RegExp(r'^[0-9]$').hasMatch(digit)) {
      _type(digit);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget digit(String digit) => _Key(
      label: digit,
      onTap: _ready ? () => _type(digit) : null,
      child: Text(digit, style: theme.textTheme.headlineSmall),
    );
    return Focus(
      focusNode: _focus,
      onKeyEvent: (_, event) => _key(event),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: Text(
              widget.message ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
          Semantics(
            label: '${_pin.length} digits typed',
            child: SizedBox(
              height: 32,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        for (
                          var i = 0;
                          i < _pin.length || i < Pin.shortest;
                          i++
                        )
                          AnimatedContainer(
                            duration: Motion.of(context, Motion.standard),
                            curve: Motion.spring,
                            width: i < _pin.length ? 14 : 10,
                            height: i < _pin.length ? 14 : 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < _pin.length
                                  ? colors.primary
                                  : colors.outlineVariant,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          for (final row in const ['123', '456', '789'])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (final key in row.split('')) digit(key)],
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_pin.isEmpty && widget.corner != null)
                SizedBox.square(dimension: _Key.size, child: widget.corner)
              else
                _Key(
                  label: 'Delete the last digit',
                  onTap: _ready && _pin.isNotEmpty ? _erase : null,
                  child: const Icon(Icons.backspace_outlined),
                ),
              digit('0'),
              _Key(
                label: 'Done',
                filled: _pin.length >= Pin.shortest,
                onTap: _ready && _pin.length >= Pin.shortest ? _done : null,
                child: Icon(
                  Icons.check_rounded,
                  color: _pin.length >= Pin.shortest ? colors.onPrimary : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.onTap,
    required this.child,
    this.filled = false,
  });

  static const size = 80.0;

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Pressable(
        onTap: onTap ?? () {},
        label: label,
        radius: 24,
        child: Container(
          width: size - 10,
          height: size - 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? colors.primary : colors.surfaceContainer,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Opacity(opacity: onTap == null ? .4 : 1, child: child),
        ),
      ),
    );
  }
}

/// Asks for a new PIN, twice. Null when the person changed their mind.
Future<String?> askNewPin(BuildContext context) {
  String? first;
  String? message = 'At least ${Pin.shortest} digits';
  return showFloatingSheet<String>(
    context,
    title: 'Your PIN',
    subtitle: 'Nobody can tell you a forgotten one',
    icon: Icons.pin_rounded,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: PinPad(
          title: first == null ? 'Choose a PIN' : 'Once more',
          message: message,
          onDone: (pin) async {
            if (first == null) {
              setState(() {
                first = pin;
                message = 'To be sure that it is the right one';
              });
            } else if (first == pin) {
              Navigator.pop(context, pin);
            } else {
              setState(() {
                first = null;
                message = 'Those were not the same. Start again';
              });
            }
          },
        ),
      ),
    ),
  );
}

/// Whether the person knows the PIN.
Future<bool> askForPin(BuildContext context, Pin pin) async =>
    await showFloatingSheet<bool>(
      context,
      title: 'Your PIN',
      icon: Icons.lock_open_rounded,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        child: PinCheck(
          pin,
          title: 'Type it to go on',
          onRight: () => Navigator.pop(context, true),
        ),
      ),
    ) ??
    false;

/// A [PinPad] that calls [onRight] for the right one, and slows down whoever
/// is guessing.
class PinCheck extends StatefulWidget {
  const PinCheck(
    this.pin, {
    super.key,
    required this.title,
    required this.onRight,
    this.corner,
  });

  final Pin pin;
  final String title;
  final VoidCallback onRight;
  final Widget? corner;

  @override
  State<PinCheck> createState() => _PinCheckState();
}

class _PinCheckState extends State<PinCheck> {
  String? _message;
  Duration? _wait;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.pin.pause.then((wait) {
      if (mounted && wait != null) _pause(wait);
    }).ignore();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pause(Duration wait) {
    _timer?.cancel();
    final over = DateTime.now().add(wait);
    void tick() {
      final left = over.difference(DateTime.now());
      setState(() => _wait = left > Duration.zero ? left : null);
      if (_wait == null) _timer?.cancel();
    }

    _message = null;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    tick();
  }

  Future<void> _try(String text) async {
    final answer = await widget.pin.check(text);
    if (!mounted) return;
    switch (answer) {
      case PinRight():
        widget.onRight();
      case PinWrong(:final left):
        HapticFeedback.heavyImpact().ignore();
        setState(
          () => _message =
              'That is not it. $left ${left == 1 ? 'try' : 'tries'} left',
        );
      case PinPause(:final wait):
        HapticFeedback.heavyImpact().ignore();
        _pause(wait);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = _wait;
    final seconds = wait == null ? 0 : wait.inSeconds + 1;
    return PinPad(
      title: widget.title,
      message: wait == null
          ? _message
          : 'Too many wrong tries. Wait ${seconds ~/ 60}:'
                '${'${seconds % 60}'.padLeft(2, '0')}',
      enabled: wait == null,
      corner: widget.corner,
      onDone: _try,
    );
  }
}
