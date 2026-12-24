import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/database/database.dart';
import 'core/preferences/preferences.dart';
import 'core/providers.dart';
import 'features/player/desktop_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  DesktopEngine.registerIfNeeded();
  final database = AppDatabase();
  final preferences = await loadPreferences(database);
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
}
