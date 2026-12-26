import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/privacy/pin.dart';
import 'package:hoshi/core/privacy/privacy.dart';
import 'package:hoshi/features/privacy/lock_gate.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_tracker.dart';

/// Has the focus from the first moment on, as the pages of the app do.
class _Inside extends StatelessWidget {
  const _Inside();

  @override
  Widget build(BuildContext context) => Navigator(
    onGenerateRoute: (_) => MaterialPageRoute(
      builder: (_) => const Focus(autofocus: true, child: Text('Inside')),
    ),
  );
}

class _NoAuth implements DeviceAuth {
  @override
  Future<bool> get isAvailable async => false;

  @override
  Future<bool> ask(String reason) async => fail('There is nothing to ask');
}

void main() {
  test('knows the PIN, and slows down whoever guesses', () async {
    final secrets = MemorySecrets();
    var now = DateTime(2026);
    final pin = Pin(secrets, rounds: 10, now: () => now);
    expect(await pin.isSet, isFalse);
    await pin.set('2468');
    expect(await pin.isSet, isTrue);
    expect(secrets.values.values.single, isNot(contains('2468')));
    expect(await pin.check('2468'), isA<PinRight>());

    for (var left = 4; left > 0; left--) {
      final answer = await pin.check('0000');
      expect((answer as PinWrong).left, left);
    }
    expect(
      (await pin.check('0000') as PinPause).wait,
      const Duration(seconds: 30),
    );
    // Even the right one has to wait, and starting again does not help.
    final again = Pin(secrets, rounds: 10, now: () => now);
    expect(await again.check('2468'), isA<PinPause>());
    now = now.add(const Duration(seconds: 31));
    expect(
      (await again.check('1111') as PinPause).wait,
      const Duration(minutes: 1),
    );
    now = now.add(const Duration(seconds: 61));
    expect(await again.check('2468'), isA<PinRight>());
    expect((await again.check('1111') as PinWrong).left, 4);
  });

  testWidgets('opens the app with it', (tester) async {
    final pin = Pin(MemorySecrets(), rounds: 2);
    await tester.runAsync(() => pin.set('13579'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialPreferencesProvider.overrideWithValue(
            const AppPreferences()
                .having(Settings.appLock, true)
                .having(Settings.lockWith, LockWith.pin),
          ),
          deviceAuthProvider.overrideWithValue(_NoAuth()),
          pinProvider.overrideWithValue(pin),
        ],
        child: const MaterialApp(home: LockGate(child: _Inside())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hoshi is locked'), findsOneWidget);

    Future<void> done() async {
      await tester.runAsync(() async {
        await tester.tap(find.byIcon(Icons.check_rounded));
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await tester.pumpAndSettle();
    }

    for (final digit in '1111'.split('')) {
      await tester.tap(find.text(digit));
    }
    await tester.pump();
    await done();
    expect(find.textContaining('4 tries left'), findsOneWidget);

    // With a keyboard.
    for (final key in const [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit9,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump();
    await done();
    expect(find.text('Hoshi is locked'), findsNothing);
  });
}
