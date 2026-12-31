import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/providers.dart';
import 'package:hoshi/features/extensions/extension_standing.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _url = 'https://repo.test/index.json';

Map<String, Object?> _manifest(Map<String, Object?> more) => {
  'id': 'moon',
  'name': 'Moon',
  'version': 1,
  'apiVersion': 1,
  'language': 'en',
  'types': ['anime'],
  'hosts': <String>[],
  ...more,
};

void main() {
  /// What is said about version 1 when the repository has [offered].
  Future<Standing?> standing(
    Map<String, Object?>? offered, {
    bool hasRepository = true,
  }) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    if (hasRepository) {
      await database
          .into(database.repositories)
          .insert(RepositoriesCompanion.insert(url: _url, name: 'Repo'));
    }
    await database
        .into(database.extensions)
        .insert(
          ExtensionsCompanion.insert(
            id: 'moon',
            manifest: jsonEncode(_manifest({})),
            script: '',
            repositoryUrl: _url,
          ),
        );
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        httpClientProvider.overrideWithValue(
          MockClient(
            (_) async => http.Response(
              jsonEncode({
                'name': 'Repo',
                'extensions': [
                  if (offered != null)
                    {
                      'manifest': _manifest(offered),
                      'script': 'moon.js',
                      'sha256': 'ab',
                    },
                ],
              }),
              200,
            ),
          ),
        ),
      ],
    )..listen(standingProvider('moon'), (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return container.read(standingProvider('moon'));
  }

  test('says nothing about one that works', () async {
    expect(await standing({}), isNull);
    // From a later version of the app.
    expect(await standing({'status': 'resting'}), isNull);
  });

  test('says what its makers say, without a new version', () async {
    expect(await standing({'status': 'broken', 'statusNote': 'No videos.'}), (
      kind: StandingKind.broken,
      note: 'No videos.',
    ));
    expect(
      (await standing({'status': 'outdated'}))?.kind,
      StandingKind.outdated,
    );
    expect(
      (await standing({'status': 'obsolete'}))?.kind,
      StandingKind.obsolete,
    );
  });

  test('an update that works comes first', () async {
    expect(
      await standing({
        'version': 2,
        'changes': {'2': 'Plays again.'},
      }),
      (kind: StandingKind.needsUpdate, note: 'Plays again.'),
    );
    expect(
      (await standing({'version': 2, 'status': 'broken'}))?.kind,
      StandingKind.broken,
    );
  });

  test('notices what nobody says', () async {
    expect((await standing(null))?.kind, StandingKind.obsolete);
    expect(
      (await standing({}, hasRepository: false))?.kind,
      StandingKind.outdated,
    );
    expect(
      (await standing({'version': 2, 'apiVersion': 2}))?.kind,
      StandingKind.needsApp,
    );
    // The manifest is one that this app cannot read.
    expect((await standing({'types': 'both'}))?.kind, StandingKind.needsApp);
  });
}
