import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/preferences/preferences.dart';
import '../../core/privacy/pin.dart';
import '../../core/privacy/privacy.dart';
import 'pin_pad.dart';

/// Stands in front of the whole app and asks for a fingerprint or the like,
/// when the person has turned that on.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  late var _locked = _isOn;
  var _asking = false;

  /// Answered before the app was back in front.
  var _answeredEarly = false;
  var _covered = false;
  DateTime? _leftAt;
  var _state = AppLifecycleState.resumed;

  bool get _isOn => ref.read(preferencesProvider).get(Settings.appLock);

  static bool _hides(AppPreferences preferences) =>
      switch (preferences.get(Settings.hideContent)) {
        HideContent.never => false,
        HideContent.incognito => preferences.get(Settings.incognito),
        HideContent.always => true,
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      preferencesProvider.select((p) => _hides(p)),
      (_, hide) => hideContent(hide).ignore(),
      fireImmediately: true,
    );
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // An app that comes back is hidden for a moment as well.
    final leaves =
        state == AppLifecycleState.hidden && _state != AppLifecycleState.paused;
    _state = state;
    final cover =
        Platform.isIOS &&
        state != AppLifecycleState.resumed &&
        _hides(ref.read(preferencesProvider));
    if (cover != _covered) setState(() => _covered = cover);

    // The question itself can take the place of the app for a moment.
    if (_asking) return;
    if (state == AppLifecycleState.resumed) {
      final leftAt = _leftAt;
      _leftAt = null;
      if (_isOn && leftAt != null && !_locked) {
        final minutes = ref.read(preferencesProvider).get(Settings.lockAfter);
        final away = DateTime.now().difference(leftAt);
        if (away.inSeconds >= minutes * 60) setState(() => _locked = true);
      }
      if (_locked && !_answeredEarly) _ask();
      _answeredEarly = false;
    } else if (leaves && _isOn) {
      _leftAt ??= DateTime.now();
      // Right away, so that nothing shows for a moment on coming back.
      if (!_locked &&
          ref.read(preferencesProvider).get(Settings.lockAfter) == 0) {
        setState(() => _locked = true);
      }
    }
  }

  /// Keeps the back button from moving the pages behind the lock.
  @override
  Future<bool> didPopRoute() async => _locked;

  /// Null until it is known.
  bool? _pinned;

  /// Whether a fingerprint or the like may stand in for the PIN.
  bool get _orFinger => ref.read(preferencesProvider).get(Settings.pinOrFinger);

  /// Asks the device, unless there is a PIN to be typed. [finger] is for when
  /// the person asks for that instead.
  Future<void> _ask({bool finger = false}) async {
    if (_asking || !_locked) return;
    _asking = true;
    final auth = ref.read(deviceAuthProvider);
    try {
      // A PIN that can no longer be read opens nothing, so the lock of the
      // device takes its place.
      final pinned =
          ref.read(preferencesProvider).get(Settings.lockWith) ==
              LockWith.pin &&
          await ref.read(pinProvider).isSet;
      if (!mounted) return;
      if (pinned != _pinned) setState(() => _pinned = pinned);
      if (pinned) {
        if (!finger && !_orFinger) return;
        if (await auth.isAvailable &&
            await auth.ask('Unlock Hoshi to go on') &&
            mounted) {
          setState(() => _locked = false);
        }
        return;
      }
      // Somebody who removed the screen lock could never get in again.
      final open =
          !await auth.isAvailable || await auth.ask('Unlock Hoshi to go on');
      if (open && mounted) setState(() => _locked = false);
    } finally {
      _asking = false;
      _answeredEarly = _state != AppLifecycleState.resumed;
      _leftAt = null;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeFocus(
        excluding: _locked,
        child: ExcludeSemantics(excluding: _locked, child: widget.child),
      ),
      if (_locked || _covered)
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: _covered && !_locked
              ? null
              : _pinned ?? false
              ? SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      child: PinCheck(
                        ref.watch(pinProvider),
                        title: 'Hoshi is locked',
                        corner: !ref.setting(Settings.pinOrFinger)
                            ? null
                            : IconButton(
                                tooltip: 'Use your fingerprint or face',
                                icon: const Icon(Icons.fingerprint_rounded),
                                iconSize: 30,
                                onPressed: () => _ask(finger: true),
                              ),
                        onRight: () => setState(() {
                          _locked = false;
                          _leftAt = null;
                        }),
                      ),
                    ),
                  ),
                )
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_rounded,
                        size: 44,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Hoshi is locked',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _ask,
                        child: const Text('Unlock'),
                      ),
                    ],
                  ),
                ),
        ),
    ],
  );
}
