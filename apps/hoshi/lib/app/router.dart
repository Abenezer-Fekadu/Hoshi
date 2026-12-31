import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../core/database/database.dart' show catalogueId;
import '../core/home_sections.dart';
import '../core/preferences/preferences.dart';
import '../core/sources/link_finder.dart';
import '../core/sources/source_providers.dart';
import '../core/tracking/sign_in_return.dart';
import '../core/widgets/cover_flight.dart';
import '../core/widgets/motion.dart';
import '../features/about/night_sky.dart';
import '../features/about/words_page.dart';
import '../features/browse/browse_page.dart';
import '../features/calendar/calendar_page.dart';
import '../features/details/details_page.dart';
import '../features/discover/discover_page.dart';
import '../features/discover/shelf_page.dart';
import '../features/downloads/downloads_page.dart';
import '../features/extensions/extension_page.dart';
import '../features/extensions/extensions_page.dart';
import '../features/favourites/favourites_page.dart';
import '../features/history/history_page.dart';
import '../features/home/home_page.dart';
import '../features/home/list_page.dart';
import '../features/local/local_files_page.dart';
import '../features/media/mal_link_page.dart';
import '../features/media/media_page.dart';
import '../features/media/surprise.dart';
import '../features/news/marks_seen.dart';
import '../features/news/new_units_page.dart';
import '../features/notes/note_page.dart';
import '../features/people/characters_page.dart';
import '../features/people/person_page.dart';
import '../features/player/player_page.dart';
import '../features/profile/people_page.dart';
import '../features/profile/profile_page.dart';
import '../features/reader/reader_page.dart';
import '../features/search/search_page.dart';
import '../features/settings/pages/about_page.dart';
import '../features/settings/pages/advanced_page.dart';
import '../features/settings/pages/appearance_page.dart';
import '../features/settings/pages/cache_page.dart';
import '../features/settings/pages/data_page.dart';
import '../features/settings/pages/download_settings.dart';
import '../features/settings/pages/extension_settings.dart';
import '../features/settings/pages/library_page.dart';
import '../features/settings/pages/log_page.dart';
import '../features/settings/pages/notification_settings.dart';
import '../features/settings/pages/permissions_page.dart';
import '../features/settings/pages/player_settings.dart';
import '../features/settings/pages/privacy_page.dart';
import '../features/settings/pages/reader_settings.dart';
import '../features/settings/pages/servers_page.dart';
import '../features/settings/pages/tracking_page.dart';
import '../features/settings/settings_page.dart';
import '../features/settings/settings_topic.dart';
import '../features/statistics/statistics_page.dart';
import '../features/updates/releases_page.dart';
import '../features/web/web_page.dart';
import 'links.dart';
import 'shell.dart';

/// Builds locations, so that no screen has to spell out a path.
///
/// Source ids go in the query because they usually contain slashes.
abstract final class Routes {
  static const home = '/home';
  static const discover = '/discover';
  static const history = '/history';
  static const extensions = '/extensions';
  static const settings = '/settings';

  /// Every version of the app, and what changed in it.
  static const releases = '/releases';

  /// What is on this device.
  static const downloads = '/downloads';

  /// Episodes and chapters that came out lately.
  static const news = '/new';

  /// The same, beginning with new episodes and chapters.
  static const latest = '$news?show=latest';

  /// Episodes and chapters that are about to come out.
  static const calendar = '/calendar';

  /// A page of a site, inside the app.
  static String web(Uri url, {String title = ''}) => Uri(
    path: '/web',
    queryParameters: {'url': '$url', 'title': title},
  ).toString();

  /// Where the person writes about a title.
  static String note(TitleKey key, {String name = ''}) =>
      _build('/note', key, {'name': name});

  /// What the app was doing.
  static const log = '/log';

  static const statistics = '/statistics';

  /// Manga in the person's own folders.
  static const files = '/files';

  /// Browses the extensions themselves, without the catalogue.
  static const sources = '/sources';

  /// Looks for [words] inside all extensions, or waits for them if empty.
  static String findInside([String words = '']) =>
      Uri(path: sources, queryParameters: {'find': words}).toString();

  /// Looks inside the hidden ones.
  static const findHidden = '$sources?hidden=yes';

  /// Browses the extension [id] alone. Others are a tap away.
  static String findIn(String id) =>
      Uri(path: sources, queryParameters: {'in': id}).toString();

  /// Titles in the catalogue, by words and filters.
  static String search({String? genre, bool filters = false}) => Uri(
    path: '/search',
    queryParameters: {'genre': ?genre, if (filters) 'filters': 'open'},
  ).toString();

  static const favourites = '/favourites';

  /// What is kept to be quicker, and how much of it.
  static const storage = '/storage';

  /// Who is signed in.
  static const profile = '/profile';

  /// Somebody else at AniList.
  static String profileOf(int id) => '$profile/$id';

  static String peopleOf(int id, {required bool followers}) =>
      '$profile/$id/${followers ? 'followers' : 'following'}';

  /// A longer text about the app.
  static String about(AboutTopic topic) => '/about/${topic.name}';

  static const sky = '/sky';

  static String extension(String id) => '$extensions/$id';

  /// The extensions on top of another page, to go back to that.
  static const installed = '/installed';

  /// Opens the page of an extension, on top of [installed] if that is where
  /// one is, or else within the main screen for them.
  static void openExtension(BuildContext context, String id) {
    final router = GoRouter.of(context);
    final pages = router.routerDelegate.currentConfiguration.matches;
    if (pages.any((page) => page.matchedLocation == installed)) {
      router.push('$installed/$id').ignore();
    } else {
      router.go(extension(id));
    }
  }

  static String media(MediaType type, int id) => '/media/${type.name}/$id';

  /// The same, by the number MyAnimeList has for the title.
  static String malMedia(MediaType type, int id) => '/mal/${type.name}/$id';

  static String shelf(MediaType type, Shelf shelf) =>
      '/shelf/${type.name}/${shelf.name}';

  static String list(MediaType type, HomeSection section) =>
      '/list/${type.name}/${section.id}';

  static String characters(int mediaId) => '/characters/$mediaId';

  static String person(Person person) => personOf(person.kind, person.id);

  static String personOf(PersonKind kind, int id) => '/person/${kind.name}/$id';

  static String title(TitleKey key) => _build('/title', key);

  static String settingsOf(SettingsTopic topic) => '$settings/${topic.name}';

  /// The same page on top of another one, to go back to that.
  static String openSettings(SettingsTopic topic) =>
      '$settings-page/${topic.name}';

  /// Opens the reader or the player, whichever suits the title.
  static String unit(TitleKey key, String unitId) => _build(
    key.type == MediaType.manga ? '/read' : '/watch',
    key,
    {'unit': unitId},
  );

  static String _build(
    String path,
    TitleKey key, [
    Map<String, String> extra = const {},
  ]) => Uri(
    path: path,
    queryParameters: {
      'source': key.sourceId,
      'id': key.entryId,
      'type': key.type.name,
      ...extra,
    },
  ).toString();
}

final routerProvider = Provider<GoRouter>((ref) {
  late final GoRouter router;
  void openLink(Uri link) {
    if (link.scheme == signInScheme) {
      if (link.host != 'go') {
        ref.read(signInReturnProvider.notifier).receive(link).ignore();
      } else if (goLink(link) case final location?) {
        router.push(location).ignore();
      } else if (link.path == '/surprise') {
        ref
            .read(surpriseProvider)
            .open(router)
            .catchError((Object error) => debugPrint('No surprise: $error'));
      }
    } else if (siteLink(link) case final location?) {
      router.push(location).ignore();
    } else {
      ref.read(linkFinderProvider).find(link).then((title) {
        if (title != null) router.push(Routes.title(title)).ignore();
      }).ignore();
    }
  }

  router = GoRouter(
    initialLocation: switch (ref
        .read(preferencesProvider)
        .get(Settings.startPage)) {
      StartPage.home => Routes.home,
      StartPage.discover => Routes.discover,
      StartPage.history => Routes.history,
    },
    // Only links from outside have a host. They open on top of Home, so that
    // there is somewhere to go back to.
    redirect: (context, state) {
      final link = state.uri;
      if (!link.hasAuthority) return null;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => openLink(link))
        ..scheduleFrame();
      return Routes.home;
    },
    routes: [
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (context, shell, children) =>
            BranchSwitcher(index: shell.currentIndex, children: children),
        branches: [
          _branch(Routes.home, const HomePage()),
          _branch(Routes.discover, const DiscoverPage()),
          _branch(Routes.history, const HistoryPage()),
          _branch(Routes.extensions, const ExtensionsPage(), [
            GoRoute(
              path: ':id',
              // With Android's own transition, its back gesture would close
              // this page even from under the pages on top of it, and those
              // with it.
              pageBuilder: (context, state) =>
                  _page(state, ExtensionPage(id: state.pathParameters['id']!)),
            ),
          ]),
          _branch(Routes.settings, const SettingsPage(), [
            for (final topic in SettingsTopic.values)
              GoRoute(
                path: topic.name,
                pageBuilder: (context, state) =>
                    _page(state, _settingsPage(topic)),
              ),
          ]),
        ],
      ),
      GoRoute(
        path: '/media/:type/:id',
        pageBuilder: (context, state) {
          final flight = state.extra;
          return _page(
            state,
            MarksSeen(
              (
                sourceId: catalogueId,
                entryId: state.pathParameters['id']!,
                type: _typeOf(state),
              ),
              child: CatalogTitlePage(
                mediaKey: (
                  type: _typeOf(state),
                  id: int.parse(state.pathParameters['id']!),
                ),
                flight: flight is CoverFlight ? flight : null,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: '/search',
        pageBuilder: (context, state) => _page(
          state,
          SearchPage(
            genre: state.uri.queryParameters['genre'],
            showFilters: state.uri.queryParameters.containsKey('filters'),
          ),
        ),
      ),
      GoRoute(
        path: '/mal/:type/:id',
        pageBuilder: (context, state) => _page(
          state,
          MalLinkPage(
            type: _typeOf(state),
            id: int.parse(state.pathParameters['id']!),
          ),
        ),
      ),
      GoRoute(
        path: '/characters/:id',
        pageBuilder: (context, state) => _page(
          state,
          CharactersPage(id: int.parse(state.pathParameters['id']!)),
        ),
      ),
      GoRoute(
        path: '/person/:kind/:id',
        pageBuilder: (context, state) {
          final flight = state.extra;
          return _page(
            state,
            PersonPage(
              personKey: (
                kind: PersonKind.values.byName(state.pathParameters['kind']!),
                id: int.parse(state.pathParameters['id']!),
              ),
              flight: flight is CoverFlight ? flight : null,
            ),
          );
        },
      ),
      GoRoute(
        path: '/shelf/:type/:shelf',
        pageBuilder: (context, state) => _page(
          state,
          ShelfPage(
            type: _typeOf(state),
            shelf: Shelf.values.byName(state.pathParameters['shelf']!),
          ),
        ),
      ),
      GoRoute(
        path: '/list/:type/:section',
        pageBuilder: (context, state) => _page(
          state,
          ListPage(
            type: _typeOf(state),
            section: state.pathParameters['section']!,
          ),
        ),
      ),
      GoRoute(
        path: Routes.favourites,
        pageBuilder: (context, state) => _page(state, const FavouritesPage()),
      ),
      GoRoute(
        path: Routes.storage,
        pageBuilder: (context, state) => _page(state, const CachePage()),
      ),
      GoRoute(
        path: Routes.profile,
        pageBuilder: (context, state) => _page(state, const ProfilePage()),
      ),
      GoRoute(
        path: '/profile/:id',
        pageBuilder: (context, state) => _page(
          state,
          ProfilePage(id: int.parse(state.pathParameters['id']!)),
        ),
      ),
      GoRoute(
        path: '/profile/:id/:people',
        pageBuilder: (context, state) => _page(
          state,
          PeoplePage(
            id: int.parse(state.pathParameters['id']!),
            followers: state.pathParameters['people'] == 'followers',
          ),
        ),
      ),
      GoRoute(
        path: '/about/:topic',
        pageBuilder: (context, state) => _page(
          state,
          WordsPage(AboutTopic.values.byName(state.pathParameters['topic']!)),
        ),
      ),
      GoRoute(
        path: Routes.sky,
        pageBuilder: (context, state) =>
            _page(state, const NightSky(), immersive: true),
      ),
      GoRoute(
        path: Routes.releases,
        pageBuilder: (context, state) => _page(state, const ReleasesPage()),
      ),
      GoRoute(
        path: Routes.downloads,
        pageBuilder: (context, state) => _page(state, const DownloadsPage()),
      ),
      GoRoute(
        path: Routes.news,
        pageBuilder: (context, state) => _page(
          state,
          NewUnitsPage(latest: state.uri.queryParameters['show'] == 'latest'),
        ),
      ),
      GoRoute(
        path: Routes.calendar,
        pageBuilder: (context, state) => _page(state, const CalendarPage()),
      ),
      GoRoute(
        path: Routes.log,
        pageBuilder: (context, state) => _page(state, const LogPage()),
      ),
      GoRoute(
        path: Routes.statistics,
        pageBuilder: (context, state) => _page(state, const StatisticsPage()),
      ),
      GoRoute(
        path: Routes.installed,
        pageBuilder: (context, state) =>
            _page(state, const Scaffold(body: ExtensionsPage(isOnTop: true))),
      ),
      GoRoute(
        path: '${Routes.installed}/:id',
        pageBuilder: (context, state) =>
            _page(state, ExtensionPage(id: state.pathParameters['id']!)),
      ),
      for (final topic in SettingsTopic.values)
        GoRoute(
          path: Routes.openSettings(topic),
          pageBuilder: (context, state) => _page(state, _settingsPage(topic)),
        ),
      GoRoute(
        path: Routes.files,
        pageBuilder: (context, state) => _page(state, const LocalFilesPage()),
      ),
      GoRoute(
        path: Routes.sources,
        pageBuilder: (context, state) => _page(
          state,
          BrowsePage(
            query: state.uri.queryParameters['find'],
            hidden: state.uri.queryParameters.containsKey('hidden'),
            sourceId: state.uri.queryParameters['in'],
          ),
        ),
      ),
      GoRoute(
        path: '/web',
        pageBuilder: (context, state) => _page(
          state,
          WebPage(
            url: Uri.parse(state.uri.queryParameters['url']!),
            title: state.uri.queryParameters['title'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/note',
        pageBuilder: (context, state) => _page(
          state,
          NotePage(
            _keyOf(state),
            name: state.uri.queryParameters['name'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/title',
        pageBuilder: (context, state) {
          final flight = state.extra;
          return _page(
            state,
            MarksSeen(
              _keyOf(state),
              child: DetailsPage(
                titleKey: _keyOf(state),
                flight: flight is CoverFlight ? flight : null,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: '/read',
        pageBuilder: (context, state) => _page(
          state,
          MarksSeen(
            _keyOf(state),
            child: ReaderPage(
              // A new key per chapter gives each one a fresh state.
              key: ValueKey(state.uri),
              titleKey: _keyOf(state),
              unitId: state.uri.queryParameters['unit']!,
            ),
          ),
          immersive: true,
        ),
      ),
      GoRoute(
        path: '/watch',
        pageBuilder: (context, state) => _page(
          state,
          MarksSeen(
            _keyOf(state),
            child: PlayerPage(
              key: ValueKey(state.uri),
              titleKey: _keyOf(state),
              unitId: state.uri.queryParameters['unit']!,
            ),
          ),
          immersive: true,
        ),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Pages rise gently into place; the reader and the player open towards you.
Page<void> _page(GoRouterState state, Widget child, {bool immersive = false}) {
  // Keeps the swipe from the edge that people on iPhones expect.
  if (!immersive && defaultTargetPlatform == TargetPlatform.iOS) {
    return MaterialPage(key: state.pageKey, child: child);
  }
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: Motion.glide,
    reverseTransitionDuration: Motion.standard,
    child: child,
    transitionsBuilder: (context, animation, _, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final settle = CurvedAnimation(parent: animation, curve: Motion.settle);
      return FadeTransition(
        opacity: settle,
        child: immersive
            ? ScaleTransition(
                scale: Tween(begin: .92, end: 1.0).animate(settle),
                child: child,
              )
            : SlideTransition(
                position: Tween(
                  begin: const Offset(0, .04),
                  end: Offset.zero,
                ).animate(settle),
                child: child,
              ),
      );
    },
  );
}

StatefulShellBranch _branch(
  String path,
  Widget page, [
  List<RouteBase> routes = const [],
]) => StatefulShellBranch(
  routes: [
    GoRoute(path: path, builder: (context, state) => page, routes: routes),
  ],
);

MediaType _typeOf(GoRouterState state) =>
    MediaType.parse(state.pathParameters['type']);

TitleKey _keyOf(GoRouterState state) {
  final query = state.uri.queryParameters;
  return (
    sourceId: query['source']!,
    entryId: query['id']!,
    type: MediaType.parse(query['type']),
  );
}

Widget _settingsPage(SettingsTopic topic) => switch (topic) {
  SettingsTopic.appearance => const AppearancePage(),
  SettingsTopic.library => const LibraryPage(),
  SettingsTopic.player => const PlayerSettingsPage(),
  SettingsTopic.servers => const ServersPage(),
  SettingsTopic.reader => const ReaderSettingsPage(),
  SettingsTopic.extensions => const ExtensionSettingsPage(),
  SettingsTopic.downloads => const DownloadSettingsPage(),
  SettingsTopic.tracking => const TrackingPage(),
  SettingsTopic.data => const DataPage(),
  SettingsTopic.privacy => const PrivacyPage(),
  SettingsTopic.permissions => const PermissionsPage(),
  SettingsTopic.notifications => const NotificationSettingsPage(),
  SettingsTopic.advanced => const AdvancedPage(),
  SettingsTopic.about => const AboutPage(),
};
