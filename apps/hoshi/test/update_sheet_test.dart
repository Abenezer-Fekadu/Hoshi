import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/app/theme.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/preferences/preferences.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/core/updates/release.dart';
import 'package:hoshi/core/updates/update_service.dart';
import 'package:hoshi/core/updates/updates.dart';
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

  @override
  Future<List<Release>> releases() async {
    checks++;
    return [_release('1.2.0'), _release('1.1.0'), _release('1.0.0')];
  }
}

void main() {
  late _Service service;
  late ProviderContainer container;

  Future<void> open(
    WidgetTester tester, {
    required String version,
    AppPreferences preferences = const AppPreferences(),
  }) async {
    service = _Service();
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
