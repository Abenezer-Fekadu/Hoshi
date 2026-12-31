import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/database/database.dart';
import 'core/log/app_log.dart';
import 'core/net/names.dart';
import 'core/net/offline.dart';
import 'core/preferences/preferences.dart';
import 'core/providers.dart';
import 'core/self_check.dart';
import 'features/player/desktop_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final log = AppLog.instance..listen();
  DesktopEngine.registerIfNeeded();
  final database = AppDatabase();
  final preferences = await loadPreferences(database);
  log
    ..requests = preferences.get(Settings.logRequests)
    ..keep = preferences.get(Settings.keepLog);
  OfflineGuard.isUp = preferences.get(Settings.offline);
  SiteNames.instance.mode = preferences.get(Settings.nameLookup);
  runApp(
    ProviderScope(
      // Errors are shown with a retry button instead of being retried silently.
      retry: (retryCount, error) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        initialPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const HoshiApp(),
    ),
  );
  unawaited(checkIfAsked(database));
}
