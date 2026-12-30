import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/downloads/downloads.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/releases/notifications.dart';
import 'package:hoshi/core/updates/release.dart';
import 'package:hoshi/core/updates/update_service.dart';
import 'package:hoshi/core/updates/updates.dart';
import 'package:hoshi/features/settings/settings_news.dart';
import 'package:hoshi/features/updates/update_sheet.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:pub_semver/pub_semver.dart';

Release _release(String version) => Release(
  version: Version.parse(version),
  notes: '- **Better** things in\n  $version',
  page: Uri.parse('https://example.com'),
  package: AppPackage(url: Uri(), size: 20000000, sha256: ''),
);

class _Service extends UpdateService {
  _Service() : super(http.Client());

  var checks = 0;
  var installs = 0;
  File? kept;
  void Function(double)? progress;
  var arriving = Completer<File>();

  @override
  Future<({Version version, File file})?> downloaded(Version installed) async =>
      kept == null ? null : (version: Version(1, 2, 0), file: kept!);

  @override
  Future<File> download(
    Release release,
    void Function(double progress) onProgress, {
    Future<void>? stop,
  }) {
    progress = onProgress;
    arriving = Completer();
    stop?.then((_) => arriving.completeError(const UpdateStopped())).ignore();
    return arriving.future;
  }

  @override
  Future<void> install(File file) async => installs++;

  @override
  Future<void> clear() async => kept = null;

  @override
  Future<List<Release>> releases() async {
    checks++;
    return [_release('1.2.0'), _release('1.1.0'), _release('1.0.0')];
  }
}

class _Notifications implements Notifications {
  final told = <String>[];

  @override
  Future<bool> ask() async => true;

  @override
  Future<void> showUpdate(UpdateNote? note) async => told.add(switch (note) {
    null => 'nothing',
    UpdateLoading(:final progress) => '${(progress * 100).round()}',
    UpdateWaiting(:final version) => '$version waits',
    UpdateFailed(:final reason) => reason,
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Notifications notifications;
  late _Service service;
  late ProviderContainer container;

  Future<void> open(
    WidgetTester tester, {
    required String version,
    AppPreferences preferences = const AppPreferences(),
    File? kept,
  }) async {
    service = _Service()..kept = kept;
    notifications = _Notifications();
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    late BuildContext context;
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          initialPreferencesProvider.overrideWithValue(preferences),
          appVersionProvider.overrideWith((_) async => Version.parse(version)),
          updateServiceProvider.overrideWithValue(service),
          notificationsProvider.overrideWithValue(notifications),
          downloadsProvider.overrideWith((_) => Stream.value(const [])),
          canInstallProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.dark, Accent.vermilion),
          home: Consumer(
            builder: (c, r, _) {
              context = c;
              ref = r;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(context);
    announceUpdates(context, ref).ignore();
    await tester.pumpAndSettle();
  }

  testWidgets('offers a new version with all notes since this one', (
    tester,
  ) async {
    await open(tester, version: '1.0.0');
    expect(find.text('Hoshi 1.2.0 is here'), findsOneWidget);
    expect(find.text('You have 1.0.0'), findsOneWidget);
    expect(find.text('Better things in 1.2.0'), findsOneWidget);
    expect(find.text('Better things in 1.1.0'), findsOneWidget);
    expect(find.text('Better things in 1.0.0'), findsNothing);
    expect(find.text('Update (20 MB)'), findsOneWidget);
    expect(
      container.read(preferencesProvider).get(Settings.announcedVersion),
      '1.2.0',
    );
  });

  testWidgets('downloads, stops, and installs now or later', (tester) async {
    // It is there, or the installer would have nothing to open.
    final file = File('pubspec.yaml');
    await open(tester, version: '1.0.0');
    await tester.tap(find.text('Update (20 MB)'));
    await tester.pump();
    service.progress!(.4);
    await tester.pump();
    expect(find.text('Downloading, 40% of 20 MB'), findsOneWidget);
    expect(container.read(settingsNewsProvider).update, '1.2.0 is 40% here');
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(notifications.told.last, 'nothing');

    // Finished while another app is open: nothing may open then.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.tap(find.text('Update (20 MB)'));
    await tester.pump();
    service.arriving.complete(file);
    await tester.pumpAndSettle();
    expect(notifications.told.last, '1.2.0 waits');
    expect(service.installs, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.textContaining('whenever you like'), findsOneWidget);
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    expect(service.installs, 1);
    // Whoever said no to Android can still do it later.
    expect(find.text('Install'), findsOneWidget);
    await tester.tap(find.text('Delete the download'));
    await tester.pumpAndSettle();
    expect(find.text('Update (20 MB)'), findsOneWidget);
    expect(notifications.told.last, 'nothing');
  });

  testWidgets('knows what was downloaded before', (tester) async {
    await open(tester, version: '1.0.0', kept: File('pubspec.yaml'));
    expect(find.text('Install'), findsOneWidget);
    expect(
      container.read(settingsNewsProvider).update,
      '1.2.0 can be installed',
    );
  });

  testWidgets('mentions a version only once', (tester) async {
    await open(
      tester,
      version: '1.0.0',
      preferences: const AppPreferences({
        'lastVersion': '1.0.0',
        'announcedVersion': '1.2.0',
      }),
    );
    expect(find.text('Hoshi 1.2.0 is here'), findsNothing);
    expect(container.read(newReleaseProvider)?.version, Version(1, 2, 0));
  });

  testWidgets('says what changed after an update', (tester) async {
    await open(
      tester,
      version: '1.2.0',
      preferences: const AppPreferences({'lastVersion': '1.0.0'}),
    );
    expect(find.text('Hoshi is now 1.2.0'), findsOneWidget);
    expect(find.text('Better things in 1.1.0'), findsOneWidget);
    expect(
      container.read(preferencesProvider).get(Settings.lastVersion),
      '1.2.0',
    );
  });

  testWidgets('does not ask GitHub when switched off', (tester) async {
    await open(
      tester,
      version: '1.0.0',
      preferences: const AppPreferences({'checkForUpdates': 'false'}),
    );
    expect(service.checks, 0);
  });
}
