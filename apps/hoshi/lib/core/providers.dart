import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'database/database.dart';
import 'log/app_log.dart';
import 'net/names.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

/// For the app's own requests. Every extension has a separate client.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = LoggingClient(newClient());
  ref.onDispose(client.close);
  return client;
});
