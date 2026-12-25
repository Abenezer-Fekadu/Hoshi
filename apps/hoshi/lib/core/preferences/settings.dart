import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType, VideoAudio;
import 'package:tracker_api/tracker_api.dart' show TitleLanguage;

import '../../app/theme.dart';
import 'setting.dart';

/// Everything that can be set in the app. To add something, add a line here
/// and a row on its page in `features/settings`.
abstract final class Settings {
  // Appearance
  static const theme = Choice('themeMode', ThemeMode.system, ThemeMode.values);
  static const look = Choice('look', Look.hoshi, Look.values);
  static const accent = Choice('accent', Accent.own, Accent.values);
  static const pureBlack = Toggle('pureBlack', false);
  static const posterSize = Choice(
    'posterSize',
    PosterSize.medium,
    PosterSize.values,
  );
  static const reduceMotion = Toggle('reduceMotion', false);
  static const titleLanguage = Choice(
    'titleLanguage',
    TitleLanguage.english,
    TitleLanguage.values,
  );
  static const startPage = Choice(
    'startPage',
    StartPage.home,
    StartPage.values,
  );

  // Library
  static const mediaType = Choice(
    'mediaType',
    MediaType.anime,
    MediaType.values,
  );

  /// The parts of Home; see `home_sections.dart`.
  static const homeParts = Arrangement('homeParts');
  static const homeLayout = Choice(
    'homeLayout',
    HomeLayout.rows,
    HomeLayout.values,
  );
  static const listOrder = Choice(
    'listOrder',
    ListOrder.changed,
    ListOrder.values,
  );
  static const showCountUp = Toggle('showCountUp', true);

  static Choice<UnitLayout> layout(MediaType type) =>
      Choice('layout.${type.name}', UnitLayout.list, UnitLayout.values);

  // Extensions
  static const updateExtensions = Toggle('updateExtensions', false);

  /// The extension to look in first. Empty means no preference.
  static TextSetting source(MediaType type) =>
      TextSetting('source.${type.name}');

  /// What new extensions begin with. Empty means the language of the device.
  static const contentLanguage = TextSetting('contentLanguage');

  /// The version of an extension the person did not want.
  static TextSetting skippedUpdate(String extension) =>
      TextSetting('skippedUpdate.$extension');

  /// The updates that were announced last, so that each is only once.
  static const announcedUpdates = TextSetting('announcedUpdates');

  /// The server chosen last at an extension, by its label.
  static TextSetting server(String extension) =>
      TextSetting('server.$extension');

  // Tracking
  static const updateLists = Toggle('updateLists', true);

  /// The tracker whose lists are shown. Empty means the first one connected.
  static const mainTracker = TextSetting('mainTracker');

  /// Only used when the app was built without one; see `accounts.dart`.
  static TextSetting clientId(String tracker) =>
      TextSetting('${tracker}ClientId');

  // Player
  static const autoplayNext = Toggle('autoplayNext', true);
  static const skipIntros = Toggle('player.skipIntros', false);
  static const speed = NumberSetting('player.speed', 1, [.75, 1, 1.25, 1.5, 2]);
  static const seekStep = NumberSetting('player.seekStep', 10, [5, 10, 15, 30]);

  /// Past this much an episode counts as watched: the rest is credits.
  static const watchedAt = NumberSetting('player.watchedAt', .9, [
    .8,
    .85,
    .9,
    .95,
  ]);

  /// Speed while a finger is held down. 0 turns it off.
  static const holdSpeed = NumberSetting('player.holdSpeed', 2, [0, 1.5, 2, 3]);
  static const doubleTapSeek = Toggle('player.doubleTapSeek', true);
  static const swipeControls = Toggle('player.swipeControls', true);
  static const subtitles = Toggle('player.subtitles', true);
  static const subtitleStyle = Choice(
    'player.subtitleStyle',
    SubtitleStyle.outline,
    SubtitleStyle.values,
  );
  static const videoQuality = Choice(
    'player.quality',
    VideoQuality.best,
    VideoQuality.values,
  );
  static const audio = Choice('player.audio', VideoAudio.sub, [
    VideoAudio.sub,
    VideoAudio.dub,
  ]);
  static const playInBackground = Toggle('player.background', false);

  // Reader
  static const readingMode = Choice(
    'readingMode',
    ReadingMode.rightToLeft,
    ReadingMode.values,
  );
  static const paper = Choice('reader.paper', Paper.black, Paper.values);
  static const tapToTurn = Toggle('reader.tapToTurn', true);
  static const swapTaps = Toggle('reader.swapTaps', false);
  static const animateTurns = Toggle('reader.animateTurns', true);
  static const pageNumber = Toggle('reader.pageNumber', true);
  static const keepAwake = Toggle('reader.keepAwake', true);
  static const hideBars = Toggle('reader.hideBars', false);
  static const pageFit = Choice('reader.fit', PageFit.page, PageFit.values);
  static const cropBorders = Toggle('reader.cropBorders', false);
  static const doubleTapZoom = Toggle('reader.doubleTapZoom', true);
  static const tapHint = Toggle('reader.tapHint', false);
  static const fullScreen = Toggle('reader.fullScreen', true);
  static const rotation = Choice(
    'reader.rotation',
    ScreenRotation.free,
    ScreenRotation.values,
  );

  /// Pages loaded before they are needed.
  static const loadAhead = NumberSetting('reader.loadAhead', 2, [1, 2, 5, 10]);
  static const skipFinished = Toggle('reader.skipFinished', false);
  static const skipDuplicates = Toggle('reader.skipDuplicates', false);
  static const volumeKeys = Toggle('reader.volumeKeys', false);
  static const swapVolumeKeys = Toggle('reader.swapVolumeKeys', false);
  static const stripWidth = NumberSetting('reader.stripWidth', 820, [
    600,
    820,
    1100,
  ]);
  static const stripGap = NumberSetting('reader.stripGap', 0, [0, 12, 32]);

  // Downloads
  static const wifiOnly = Toggle('downloads.wifiOnly', true);
  static const atOnce = NumberSetting('downloads.atOnce', 1, [1, 2, 3, 5]);

  /// Pages of one chapter.
  static const pagesAtOnce = NumberSetting('downloads.pagesAtOnce', 3, [
    1,
    3,
    5,
    10,
  ]);

  /// How many more to download when an episode or chapter is opened.
  static const downloadAhead = NumberSetting('downloads.ahead', 0, [
    0,
    1,
    3,
    5,
  ]);
  static const downloadQuality = Choice(
    'downloads.quality',
    VideoQuality.best,
    VideoQuality.values,
  );
  static const deleteFinished = Choice(
    'downloads.deleteFinished',
    DeleteFinished.never,
    DeleteFinished.values,
  );

  // Security and privacy
  static const incognito = Toggle('incognito', false);
  static const appLock = Toggle('appLock', false);

  /// Minutes away from the app after which it locks.
  static const lockAfter = NumberSetting('lockAfter', 0, [0, 1, 5, 15]);
  static const hideContent = Choice(
    'hideContent',
    HideContent.never,
    HideContent.values,
  );

  /// Where the person keeps manga of their own, one folder on each line.
  static const mangaFolders = TextSetting('mangaFolders');

  // The app itself
  static const checkForUpdates = Toggle('checkForUpdates', true);

  /// The version that ran last, to tell when the app was updated.
  static const lastVersion = TextSetting('lastVersion');

  /// The newest version the person was told about.
  static const announcedVersion = TextSetting('announcedVersion');

  /// About this device, so not part of a backup.
  static final Set<String> ofThisDevice = {
    for (final setting in <Setting>[
      incognito,
      appLock,
      lastVersion,
      announcedVersion,
      announcedUpdates,
      mangaFolders,
    ])
      setting.key,
  };
}

enum ReadingMode {
  rightToLeft('Right to left', 'Pages, the way manga is printed'),
  leftToRight('Left to right', 'Pages, the way Western comics are printed'),
  vertical('Vertical scroll', 'One long strip, best for webtoons');

  const ReadingMode(this.label, this.description);

  final String label;
  final String description;
}

/// What is around the pages in the reader.
enum Paper {
  black('Black', Color(0xFF000000)),
  grey('Grey', Color(0xFF24272E)),
  cream('Cream', Color(0xFFEFE6D5)),
  white('White', Color(0xFFFFFFFF));

  const Paper(this.label, this.color);

  final String label;
  final Color color;

  bool get isLight => color.computeLuminance() > .5;
}

/// How large a page is before zooming in.
enum PageFit {
  page('Whole page'),
  width('Full width');

  const PageFit(this.label);

  final String label;
}

enum ScreenRotation {
  free('Free'),
  portrait('Upright'),
  landscape('Sideways');

  const ScreenRotation(this.label);

  final String label;
}

/// What happens to downloads that were watched or read.
enum DeleteFinished {
  never('Keep'),
  now('Delete'),
  keepThree('Keep last 3');

  const DeleteFinished(this.label);

  final String label;
}

/// When to keep the app out of screenshots and the list of open apps.
enum HideContent {
  never('Never'),
  incognito('Incognito'),
  always('Always');

  const HideContent(this.label);

  final String label;
}

/// The main screen to open the app on.
enum StartPage {
  home('Home'),
  discover('Discover'),
  history('History');

  const StartPage(this.label);

  final String label;
}

/// How the episodes or chapters of a title are laid out.
enum UnitLayout {
  list('List'),
  grid('Numbers');

  const UnitLayout(this.label);

  final String label;
}

enum HomeLayout {
  rows('Rows'),
  tabs('Tabs');

  const HomeLayout(this.label);

  final String label;
}

enum PosterSize {
  small('Small', .82),
  medium('Medium', 1),
  large('Large', 1.3);

  const PosterSize(this.label, this.scale);

  final String label;
  final double scale;
}

enum ListOrder {
  changed('Recent'),
  title('Name'),
  score('Score'),
  unseen('Most left');

  const ListOrder(this.label);

  final String label;
}

enum SubtitleStyle {
  outline('Outline'),
  box('Box'),
  shadow('Shadow');

  const SubtitleStyle(this.label);

  final String label;
}

enum VideoQuality {
  best('Best'),
  p1080('1080p', 1080),
  p720('720p', 720),
  p480('480p', 480),
  small('Lowest', 0);

  const VideoQuality(this.label, [this.height]);

  final String label;

  /// The tallest video wanted. Null for no limit.
  final int? height;
}
