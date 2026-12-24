import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/privacy/privacy.dart';
import 'package:hoshi/features/privacy/lock_gate.dart';
import 'package:material_ui/material_ui.dart';

class _Auth implements DeviceAuth {
  final questions = <Completer<bool>>[];

  @override
  Future<bool> get isAvailable async => true;

  @override
  Future<bool> ask(String reason) {
    questions.add(Completer());
    return questions.last.future;
  }
}

void main() {
  testWidgets('asks once each time the app is opened', (tester) async {
    final auth = _Auth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialPreferencesProvider.overrideWithValue(
            const AppPreferences()
                .having(Settings.appLock, true)
                .having(Settings.lockAfter, 0.0),
          ),
          deviceAuthProvider.overrideWithValue(auth),
        ],
        child: const MaterialApp(home: LockGate(child: Text('Inside'))),
      ),
    );
    // As the system sends it, with the states in between.
    Future<void> go(AppLifecycleState state) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/lifecycle',
          const StringCodec().encodeMessage(state.toString()),
          (_) {},
        );
    final locked = find.text('Hoshi is locked');

    // The question fills the screen, and is answered before the app is back.
    Future<void> answer({required bool right}) async {
      await tester.pump();
      await go(AppLifecycleState.paused);
      auth.questions.last.complete(right);
      await tester.pump();
      await go(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    await answer(right: true);
    expect(auth.questions, hasLength(1));
    expect(locked, findsNothing);

    await go(AppLifecycleState.paused);
    await go(AppLifecycleState.resumed);
    await tester.pump();
    expect(locked, findsOneWidget);
    expect(auth.questions, hasLength(2));

    // Whoever says no can ask for another try.
    await answer(right: false);
    expect(auth.questions, hasLength(2));
    await tester.tap(find.text('Unlock'));
    await answer(right: true);
    expect(auth.questions, hasLength(3));
    expect(locked, findsNothing);
  });
}
