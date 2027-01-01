import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType, VideoAudio;
import 'package:tracker_api/tracker_api.dart' show TitleLanguage;

import '../../app/card_style.dart';
import '../../app/theme.dart';
import '../haptics.dart';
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

  /// How many posters are next to each other in a grid. 0 is for as many as
  /// fit at that size.
  static const posterColumns = NumberSetting('poster.columns', 0, [
    ...[0, 2, 3, 4, 5, 6],
  ]);
  static const reduceMotion = Toggle('reduceMotion', false);

  /// The effects that ask most of a device, each on its own.
  static const glow = Toggle('effects.glow', true);
  static const entrances = Toggle('effects.entrances', true);
  static const flights = Toggle('effects.flights', true);
  static const drift = Toggle('effects.drift', true);
  static const pace = Choice('effects.pace', Pace.normal, Pace.values);

  // Cards
  static const posterStyle = Choice(
    'card.poster',
    PosterStyle.below,
    PosterStyle.values,
  );
  static const featureStyle = Choice(
    'card.feature',
    FeatureStyle.beside,
    FeatureStyle.values,
  );
  static const posterShape = Choice(
    'card.shape',
    PosterShape.tall,
    PosterShape.values,
  );
  static const posterOutline = Choice(
    'card.outline',
    PosterOutline.none,
    PosterOutline.values,
  );
  static const posterShadow = Choice(
    'card.shadow',
    PosterShadow.none,
    PosterShadow.values,
  );
  static const badgeLook = Choice(
    'card.badgeLook',
    BadgeLook.pill,
    BadgeLook.values,
  );
  static const posterTitle = Choice(
    'card.title',
    PosterTitle.left,
    PosterTitle.values,
  );
  static const badgePlace = Choice(
    'card.badgePlace',
    BadgePlace.bottom,
    BadgePlace.values,
  );
  static const posterBars = Toggle('card.bars', true);
  static const posterBadges = Toggle('card.badges', true);
  static const posterHearts = Toggle('card.hearts', true);
  static const corners = Choice('card.corners', Corners.round, Corners.values);
  static const surface = Choice(
    'card.surface',
    CardSurface.filled,
    CardSurface.values,
  );

  /// How much of a page the bar and the buttons over it hide. Below 1 they are
  /// glass.
  static const solid = NumberSetting('card.solid', 1, [.5, .6, .7, .8, .9, 1]);
  static const textSize = NumberSetting('textSize', 1, [.9, 1, 1.1, 1.2, 1.35]);

  // Navigation
  static const dockLabel = Toggle('dock.label', true);
  static const dockHides = Toggle('dock.hides', true);
  static const dockSize = Choice('dock.size', DockSize.normal, DockSize.values);

  /// The numbers and rings on its buttons.
  static const dockCounts = Toggle('dock.counts', true);

  /// Whether the button of the page that is open does something more.
  static const dockAgain = Toggle('dock.again', true);

  // Haptics
  static const haptics = Choice(
    'haptics',
    HapticStrength.normal,
    HapticStrength.values,
  );
  static const hapticChoices = Toggle('haptics.choices', true);
  static const hapticPages = Toggle('haptics.pages', false);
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
  static const homeCounts = Toggle('home.counts', true);

  /// What the lists of the tracker leave out; see `list_order.dart`.
  static const homeOnlyNew = Toggle('home.onlyNew', false);
  static const homeOnlyOngoing = Toggle('home.onlyOngoing', false);

  /// What sliding an episode or chapter to either side does.
  static const swipeRight = Choice(
    'units.swipeRight',
    UnitSwipe.bookmark,
    UnitSwipe.values,
  );
  static const swipeLeft = Choice(
    'units.swipeLeft',
    UnitSwipe.finished,
    UnitSwipe.values,
  );
  static Toggle newestFirst(MediaType type) =>
      Toggle('units.newestFirst.${type.name}', false);

  static Choice<UnitLayout> layout(MediaType type) =>
      Choice('layout.${type.name}', UnitLayout.list, UnitLayout.values);

  /// The rest of how episodes or chapters are shown, and how those of one
  /// title are; see `unit_view.dart`.
  static TextSetting unitView(MediaType type) =>
      TextSetting('units.view.${type.name}');
  static TextSetting unitViewOf(String sourceId, String entryId) =>
      TextSetting('units.of.$sourceId/$entryId');

  // Search
  static const searchLook = Choice(
    'search.look',
    SearchLook.posters,
    SearchLook.values,
  );
  static const searchHidesMine = Toggle('search.hideMine', false);

  /// For searching in all extensions: only the pinned ones, and only those
  /// that found something.
  static const searchScope = Choice(
    'search.scope',
    SearchScope.all,
    SearchScope.values,
  );
  static const searchFound = Toggle('search.found', true);

  /// See `search_memory.dart`.
  /// The parts of pages that are not as they begin, opened or closed.
  static const foldsChanged = TextSetting('title.folds');
  static const recentSearches = TextSetting('search.recent');
  static const savedSearches = TextSetting('search.saved');

  /// Local manga that are on no list, whatever their names say. One a line.
  static const localUnmatched = TextSetting('local.unmatched');

  // Backups
  static const autoBackup = Choice(
    'backup.auto',
    AutoBackup.weekly,
    AutoBackup.values,
  );

  // Calendar
  static const calendarSpan = Choice(
    'calendar.span',
    CalendarSpan.ahead,
    CalendarSpan.values,
  );
  static const updatesSpan = Choice(
    'updates.span',
    CalendarSpan.month,
    CalendarSpan.values,
  );
  static const calendarMine = Toggle('calendar.mine', true);

  /// What is known about when chapters come; see `calendar.dart`.
  static const chapterRhythm = TextSetting('calendar.chapters');

  // Extensions
  static const updateExtensions = Toggle('updateExtensions', false);

  /// Whether repositories may show extensions that are not for children.
  static const showAdult = Toggle('showAdultExtensions', false);

  /// The extension to look in first. Empty means no preference.
  static TextSetting source(MediaType type) =>
      TextSetting('source.${type.name}');

  /// Looks at the other extensions when one does not have a title.
  static const tryOtherSources = Toggle('source.tryOthers', true);

  /// What new extensions begin with. Empty means the language of the device.
  static const contentLanguage = TextSetting('contentLanguage');

  /// Ids of extensions in the order to list and ask them. The rest follows by
  /// name.
  static TextSetting extensionOrder(MediaType type) =>
      TextSetting('extensions.order.${type.name}');

  /// The order for both, which Hoshi had until 0.18. Holds until there is a new
  /// one.
  static const sharedExtensionOrder = TextSetting('extensions.order');

  /// Ids of those that leave no trace. See `AppPreferences.isPrivate`.
  static const privateExtensions = TextSetting('extensions.private');

  /// Ids of those that the pages of titles leave out. They are only for
  /// looking in directly.
  static const directExtensions = TextSetting('extensions.direct');

  /// Ids of those that are only shown when somebody asks for them.
  static const hiddenExtensions = TextSetting('extensions.hidden');

  /// Who the titles of an extension are for, as the person says: the name of a
  /// `ContentRating`. Counts when the extension does not say.
  static TextSetting contentOf(String extension) =>
      TextSetting('extensions.content.$extension');

  /// Ids of those that come before the others.
  static const pinnedExtensions = TextSetting('extensions.pinned');

  /// Where the pictures of each extension came from. See `ExtensionCache`.
  static const pictureSites = TextSetting('extensions.pictureSites');

  /// Codes of the languages to offer extensions in, or nothing for all.
  static const extensionLanguages = TextSetting('extensions.languages');

  /// The version of an extension the person did not want.
  static TextSetting skippedUpdate(String extension) =>
      TextSetting('skippedUpdate.$extension');

  /// The updates that were announced last, so that each is only once.
  static const announcedUpdates = TextSetting('announcedUpdates');

  /// Every server that was met, in the order to try them. See `ServerChoice`.
  static const servers = TextSetting('servers.order');

  /// Codes of languages, or nothing for all of them.
  static const serverLanguages = TextSetting('servers.languages');

  static const nameLookup = Choice(
    'network.names',
    NameLookup.automatic,
    NameLookup.values,
  );

  /// The names of the servers met at one extension, a line for each.
  static TextSetting serversMet(String extension) =>
      TextSetting('servers.met.$extension');

  /// Like [servers], for one extension. Empty until it is changed there.
  static TextSetting serversOf(String extension) =>
      TextSetting('servers.of.$extension');

  /// Like [videoQuality] and [audio], for one extension. Empty for the same
  /// as everywhere.
  static TextSetting qualityOf(String extension) =>
      TextSetting('player.quality.of.$extension');
  static TextSetting audioOf(String extension) =>
      TextSetting('player.audio.of.$extension');

  /// Which `VideoAudio` never to take at one extension, by name.
  static TextSetting audioOffAt(String extension) =>
      TextSetting('player.audio.off.$extension');

  /// The server chosen last at an extension, by its label.
  static TextSetting server(String extension) =>
      TextSetting('server.$extension');

  // Tracking
  static const updateLists = Toggle('updateLists', true);

  /// Asks once for each title whether to keep the lists up to date with it.
  static const askToUpdate = Toggle('tracking.ask', false);

  /// The answer for one title, by its number at AniList: "yes" or "no".
  static TextSetting updatesOf(int id) => TextSetting('tracking.updates.$id');

  /// Whether the last episode or chapter moves a title to what is completed.
  static const completeAlone = Toggle('tracking.complete', true);

  /// Whether to ask for a score after the last one.
  static const rateFinished = Toggle('tracking.rate', true);

  /// Puts a title on the list after a chapter 0, which counts as none.
  static const trackZero = Toggle('tracking.zero', false);

  /// Whether favourites are also favourites at the service, for all to see.
  static const shareFavourites = Toggle('favourites.share', true);

  /// The tracker whose lists are shown. Empty means the first one connected.
  static const mainTracker = TextSetting('mainTracker');

  /// Only used when the app was built without one; see `accounts.dart`.
  static TextSetting clientId(String tracker) =>
      TextSetting('$tracker$clientIdSuffix');
  static const clientIdSuffix = 'ClientId';

  // Player
  static const autoplayNext = Toggle('autoplayNext', true);
  static const skipOpenings = Toggle('player.skipIntros', false);
  static const skipEndings = Toggle('player.skipEndings', false);
  static const skipRecaps = Toggle('player.skipRecaps', false);

  /// Episodes that are not in the manga, on the way to the next one.
  static const skipFiller = Toggle('player.skipFiller', false);

  /// Asks AniSkip where openings and endings are, and MyAnimeList which episodes
  /// are filler. See `episode_facts.dart`.
  static const episodeFacts = Toggle('player.episodeFacts', true);

  /// Pictures, names and descriptions of episodes.
  static const episodeNotes = Toggle('details.episodeNotes', true);
  static const speed = NumberSetting('player.speed', 1, [.75, 1, 1.25, 1.5, 2]);
  static const seekStep = NumberSetting('player.seekStep', 10, [5, 10, 15, 30]);

  /// Past this much an episode counts as watched: the rest is credits.
  static const watchedAt = NumberSetting('player.watchedAt', .9, _percentages);
  static const _percentages = <double>[
    ...[.5, .55, .6, .65, .7, .75, .8, .85, .9, .95, 1],
  ];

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

  /// How far from the bottom they are, as a part of the height.
  static const subtitlePlace = NumberSetting('player.subtitlePlace', .05, [
    ...[.02, .05, .12, .2],
  ]);

  /// Seconds without a touch after which the controls go away.
  static const hideControls = NumberSetting('player.hideControls', 3, [
    ...[2, 3, 5, 10],
  ]);
  static const pictureFit = Choice(
    'player.fit',
    PictureFit.whole,
    PictureFit.values,
  );
  static const ambient = Toggle('player.ambient', true);

  /// Whether the buttons to skip are in the middle, next to the one to play.
  static const skipInMiddle = Toggle('player.skipInMiddle', false);

  /// Only for computers, where Hoshi brings the engine that plays.
  static const hardwareVideo = Toggle('player.hardware', true);
  static const videoBuffer = NumberSetting('player.buffer', 32, [
    ...[16, 32, 64, 128],
  ]);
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
  static const readerLayout = Choice(
    'reader.layout',
    ReaderLayout.paged,
    ReaderLayout.values,
  );
  static const readerDirection = Choice(
    'reader.direction',
    ReaderDirection.rightToLeft,
    ReaderDirection.values,
  );

  /// Whether the list of chapters in the reader begins with the last one.
  static const lastChapterFirst = Toggle('reader.lastChapterFirst', false);

  /// Opens what is not from Japan as a long strip.
  static const detectWebtoons = Toggle('reader.detectWebtoons', true);

  /// How one title opens, whatever is set for the others. See `ReaderLook`.
  static TextSetting readerLook(String sourceId, String entryId) =>
      TextSetting('reader.of.$sourceId/$entryId');
  static const twoPages = Choice(
    'reader.twoPages',
    TwoPages.never,
    TwoPages.values,
  );

  /// Shows the first page by itself, as a printed book does.
  static const coverAlone = Toggle('reader.coverAlone', true);
  static const turnWide = Toggle('reader.turnWide', false);
  static const closeUp = Toggle('reader.closeUp', true);
  static const pageTurn = Choice(
    'reader.turn',
    PageTurn.slide,
    PageTurn.values,
  );

  /// Whether the chapters before and after follow without a break.
  static const continuous = Toggle('reader.continuous', true);
  static const pullForNext = Toggle('reader.pullForNext', true);
  static const pageSlider = Choice(
    'reader.slider',
    PageSlider.below,
    PageSlider.values,
  );
  static const holdPage = Choice('reader.hold', HoldPage.open, HoldPage.values);
  static const sourceName = Toggle('reader.sourceName', false);

  /// Past this much a chapter counts as read. Some end with pages of notes.
  static const readAt = NumberSetting('reader.readAt', 1, _percentages);
  static const paper = Choice('reader.paper', Paper.black, Paper.values);
  static const tapToTurn = Toggle('reader.tapToTurn', true);
  static const swapTaps = Toggle('reader.swapTaps', false);
  static const flipTaps = Toggle('reader.flipTaps', false);
  static const tapZones = Choice(
    'reader.tapZones',
    TapZones.sides,
    TapZones.values,
  );

  /// The same in a long strip, which most people move with a finger.
  static const stripTaps = Toggle('reader.stripTaps', false);
  static const animateTurns = Toggle('reader.animateTurns', true);
  static const pageNumber = Toggle('reader.pageNumber', true);
  static const keepAwake = Toggle('reader.keepAwake', true);
  static const hideBars = Toggle('reader.hideBars', false);
  static const pageFit = Choice('reader.fit', PageFit.page, PageFit.values);
  static const cropBorders = Toggle('reader.cropBorders', false);
  static const zoomOut = Toggle('reader.zoomOut', true);

  /// Of a long strip, on each side.
  static const stripMargins = NumberSetting('reader.stripMargins', 0, [
    ...[0, .05, .1, .15, .2, .25, .3],
  ]);
  static const splitWide = Choice(
    'reader.splitWide',
    SplitWide.never,
    SplitWide.values,
  );

  // What the pages look like. See `page_colors.dart`.
  static const pageBrightness = NumberSetting('reader.brightness', 1, _tenths);
  static const pageTint = Choice('reader.tint', Tint.none, Tint.values);
  static const tintStrength = NumberSetting('reader.tintStrength', .5, _tenths);
  static const grayscale = Toggle('reader.grayscale', false);
  static const inverted = Toggle('reader.inverted', false);
  static const _tenths = <double>[.2, .3, .4, .5, .6, .7, .8, .9, 1];

  /// How much of the pages the controls hide.
  static const barOpacity = NumberSetting('reader.barOpacity', .7, [
    ...[.5, .6, .7, .8, .9, 1],
  ]);
  static const doubleTapZoom = Toggle('reader.doubleTapZoom', true);
  static const tapHint = Toggle('reader.tapHint', false);
  static const fullScreen = Toggle('reader.fullScreen', true);

  /// Whether pages also use the part of the screen that the camera is in.
  static const aroundCamera = Toggle('reader.aroundCamera', true);

  /// Whether something stands between two chapters that follow each other.
  static const chapterCards = Toggle('reader.chapterCards', true);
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
  static const stripGap = NumberSetting('reader.stripGap', 0, _gaps);

  /// The same for whole pages, which are easier to tell apart with some.
  static const flowingGap = NumberSetting('reader.flowingGap', 12, _gaps);
  static const _gaps = <double>[0, 6, 12, 32];

  /// Points a second in a long strip, and seconds for each page otherwise.
  static const scrollSpeed = NumberSetting('reader.scrollSpeed', 60, [
    ...[15, 25, 40, 60, 85, 115, 150, 200, 270, 360],
  ]);
  static const turnEvery = NumberSetting('reader.turnEvery', 10, [
    ...[3, 5, 7, 10, 15, 20, 30, 45, 60],
  ]);

  // Downloads
  /// Where they are. Empty means the app's own folder.
  static const downloadFolder = TextSetting('downloads.folder');

  /// The app that downloads episodes instead of Hoshi. Empty means Hoshi.
  static const downloadApp = TextSetting('downloads.app');
  static const wifiOnly = Toggle('downloads.wifiOnly', true);
  static const atOnce = NumberSetting('downloads.atOnce', 1, [1, 2, 3, 5]);

  /// Pages of one chapter.
  static const pagesAtOnce = NumberSetting('downloads.pagesAtOnce', 3, [
    1,
    3,
    5,
    10,
  ]);

  /// Pieces of one episode, where a site sends it in pieces.
  static const piecesAtOnce = NumberSetting('downloads.piecesAtOnce', 4, [
    1,
    2,
    4,
    8,
  ]);

  /// Megabytes a second for all downloads together. 0 is without a limit.
  static const downloadSpeed = NumberSetting('downloads.speed', 0, [
    ...[0, .5, 1, 2, 5],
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
  static const askQuality = Toggle('downloads.askQuality', true);
  static const deleteFinished = Choice(
    'downloads.deleteFinished',
    DeleteFinished.never,
    DeleteFinished.values,
  );

  // New episodes and chapters
  static Toggle notify(MediaType type) => Toggle('notify.${type.name}', false);

  /// Also about titles that are only planned.
  static const notifyPlanned = Toggle('notify.planned', false);

  /// Also about titles that are saved on this device but on no list.
  static const notifySaved = Toggle('notify.saved', true);

  /// What the trackers announce: about titles, about people, and articles.
  static const notifyTitles = Toggle('notify.announcements', false);
  static const notifyPeople = Toggle('notify.people', false);
  static const notifyNews = Choice(
    'notify.news',
    NewsChoice.off,
    NewsChoice.values,
  );

  /// Since when the person wants to be told about a kind of these.
  static TextSetting noticesSince(String kind) =>
      TextSetting('notify.since.$kind');

  /// Downloads while they run, and how they ended.
  static const notifyDownloads = Toggle('notify.downloads', true);
  static const notifyDownloadsEnd = Toggle('notify.downloadsEnd', true);
  static const askedForDownloads = Toggle('notify.downloadsAsked', false);

  /// Hours between two checks.
  static const notifyEvery = NumberSetting('notify.every', 6, [3, 6, 12, 24]);
  static const notifyWifiOnly = Toggle('notify.wifiOnly', false);

  /// When it was checked last, and what came of it.
  static const lastCheck = TextSetting('notify.lastCheck');

  // The connection
  static const dataSaver = Choice('dataSaver', DataSaver.off, DataSaver.values);
  static const offline = Toggle('offline', false);

  /// Goes offline by itself while there is no connection.
  static const offlineAlone = Toggle('offline.alone', true);

  // The profile
  /// The last thing seen of each person, as JSON; see `stories.dart`.
  static const seenStories = TextSetting('stories.seen');
  static const showStories = Toggle('stories.show', true);

  // Security and privacy
  static const incognito = Toggle('incognito', false);
  static const appLock = Toggle('appLock', false);
  static const lockWith = Choice('lockWith', LockWith.device, LockWith.values);

  /// Lets a fingerprint or face stand in for the PIN.
  static const pinOrFinger = Toggle('lock.finger', false);

  /// Minutes away from the app after which it locks.
  static const lockAfter = NumberSetting('lockAfter', 0, [0, 1, 5, 15]);
  static const hideContent = Choice(
    'hideContent',
    HideContent.never,
    HideContent.values,
  );

  /// Where the person keeps manga of their own, one folder on each line.
  static const mangaFolders = TextSetting('mangaFolders');

  /// Covers from the catalogue for them, instead of their first page.
  static const catalogueCovers = Toggle('files.catalogueCovers', true);

  // Room for what can be loaded again, in megabytes. 0 is without a limit.
  static const coverRoom = NumberSetting('cache.covers', 250, _rooms);
  static const pageRoom = NumberSetting('cache.pages', 500, _rooms);
  static const _rooms = <double>[50, 100, 250, 500, 1000, 2000, 0];

  /// Days after which a picture that nobody looked at goes. 0 is never.
  static const cacheDays = NumberSetting('cache.days', 30, [7, 30, 90, 0]);

  /// Chapters of the person's own files that stay unpacked.
  static const unpackedChapters = NumberSetting('cache.unpacked', 6, [
    ...[1, 3, 6, 12],
  ]);

  // Advanced
  static const keepLog = Toggle('log.keep', false);
  static const logRequests = Toggle('log.requests', false);
  static const performanceOverlay = Toggle('performanceOverlay', false);

  // The app itself
  static const checkForUpdates = Toggle('checkForUpdates', true);

  /// The version that ran last, to tell when the app was updated.
  static const lastVersion = TextSetting('lastVersion');

  /// The newest version the person was told about.
  static const announcedVersion = TextSetting('announcedVersion');

  /// What going back to the first settings leaves alone: it is no setting, or
  /// something that belongs to the person.
  static final keptOnReset = <Setting>[
    lastVersion,
    announcedVersion,
    announcedUpdates,
    mangaFolders,
    lastCheck,
    chapterRhythm,
    homeParts,
    savedSearches,
    // Only whoever can open the lock may take it off.
    appLock,
    lockWith,
    pinOrFinger,
    // The files are there.
    downloadFolder,
    seenStories,
    // Nobody expects these to begin to leave a trace.
    privateExtensions,
    hiddenExtensions,
    directExtensions,
    pinnedExtensions,
    pictureSites,
    sharedExtensionOrder,
    for (final type in MediaType.values) extensionOrder(type),
  ];

  /// About this device, so not part of a backup.
  static final Set<String> ofThisDevice = {
    for (final setting in <Setting>[
      incognito,
      appLock,
      lockWith,
      pinOrFinger,
      offline,
      downloadFolder,
      downloadApp,
      seenStories,
      lastVersion,
      announcedVersion,
      announcedUpdates,
      mangaFolders,
      // Android has to allow them on each device.
      for (final type in MediaType.values) notify(type),
      notifyTitles,
      notifyPeople,
      notifyNews,
      for (final kind in const ['title', 'people', 'news']) noticesSince(kind),
      askedForDownloads,
      lastCheck,
      chapterRhythm,
      localUnmatched,
      pictureSites,
      keepLog,
      logRequests,
      performanceOverlay,
      hardwareVideo,
      videoBuffer,
    ])
      setting.key,
  };
}

/// When to load less. See `data_saver.dart`.
enum DataSaver {
  off('Off'),
  mobile('Mobile data'),
  always('Always');

  const DataSaver(this.label);

  final String label;
}

/// How a video is put on a screen of another shape.
enum PictureFit {
  whole('All of it'),
  filled('Fill the screen');

  const PictureFit(this.label);

  final String label;
}

/// How the pages of a chapter follow each other.
enum ReaderLayout {
  paged('Single pages', 'One page fills the screen, and the next replaces it'),
  flowing(
    'Flowing',
    'Scrolls through whole pages, each small enough to see all of it',
  ),
  strip(
    'Long strip',
    'Scrolls through pages as wide as the screen, best for webtoons',
  );

  const ReaderLayout(this.label, this.description);

  final String label;
  final String description;
}

/// What it looks like when a page is turned to the side.
enum PageTurn {
  slide('Slide'),
  book('Book');

  const PageTurn(this.label);

  final String label;
}

/// Where the next page comes from.
enum ReaderDirection {
  rightToLeft('Right to left', 'The way manga is printed'),
  leftToRight('Left to right', 'The way Western comics are printed'),
  down('Top down', 'The way webtoons are drawn'),
  up('Bottom up', 'From the bottom to the top');

  const ReaderDirection(this.label, this.description);

  final String label;
  final String description;

  Axis get axis => this == down || this == up ? Axis.vertical : Axis.horizontal;
  bool get reversed => this == rightToLeft || this == up;
}

/// Whether to show two pages next to each other.
enum TwoPages {
  never('Never', 'One page at a time'),
  automatic('Automatic', 'While the screen is wider than high'),
  always('Always', 'Also on an upright screen');

  const TwoPages(this.label, this.description);

  final String label;
  final String description;
}

/// Where to put the slider that goes through the pages.
enum PageSlider {
  below('Below'),
  left('Left'),
  side('Right'),
  hidden('Hidden');

  const PageSlider(this.label);

  final String label;
}

/// What holding a page does.
enum HoldPage {
  open('Open it'),
  save('Save it'),
  nothing('Nothing');

  const HoldPage(this.label);

  final String label;
}

/// What opens the app lock.
enum LockWith {
  device('Screen lock'),
  pin('PIN');

  const LockWith(this.label);

  final String label;
}

/// Where to tap to turn a page.
enum TapZones {
  sides('Sides', 'The left and the right turn the page'),
  corner('L shape', 'The top and left go back, the bottom and right go on'),
  wide(
    'Wide',
    'Most of the page goes on, for one hand. The top is for the controls',
  ),
  edges('Edges', 'Both sides go on, and the bottom goes back');

  const TapZones(this.label, this.description);

  final String label;
  final String description;
}

/// What to do with a wide page in a long strip.
enum SplitWide {
  never('Never'),
  leftFirst('Left first'),
  rightFirst('Right first');

  const SplitWide(this.label);

  final String label;
}

/// A color that lies over the pages.
enum Tint {
  none('None', Color(0xFFFFFFFF)),
  sepia('Sepia', Color(0xFFF0D3A0)),
  amber('Amber', Color(0xFFFFA040)),
  rose('Rose', Color(0xFFFF9AA8)),
  green('Green', Color(0xFF9BDB96)),
  blue('Blue', Color(0xFF8FB8FF));

  const Tint(this.label, this.color);

  final String label;
  final Color color;
}

/// What is around the pages in the reader.
enum Paper {
  /// Like the app. See [under].
  auto('Auto', Color(0xFF7A7F8C)),
  black('Black', Color(0xFF000000)),
  grey('Grey', Color(0xFF24272E)),
  cream('Cream', Color(0xFFEFE6D5)),
  white('White', Color(0xFFFFFFFF));

  const Paper(this.label, this.color);

  final String label;
  final Color color;

  bool get isLight => color.computeLuminance() > .5;

  /// The one that is meant where the app is dark or light.
  Paper under(Brightness brightness) => this != auto
      ? this
      : brightness == Brightness.dark
      ? black
      : white;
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

/// Which extensions a search in many of them asks.
enum SearchScope {
  all('All'),
  pinned('Pinned'),

  /// Those that title pages use.
  titles('Used on title pages'),

  /// Those that are hidden, and only them. Never kept.
  hidden('Hidden');

  const SearchScope(this.label);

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
  compact('Compact'),
  grid('Numbers');

  const UnitLayout(this.label);

  final String label;
}

/// Who says where a site is.
enum NameLookup {
  off('Off', 'Ask the provider, as other apps do'),
  automatic('Automatic', 'Only for sites that the provider does not find'),
  cloudflare('Cloudflare', '1.1.1.1'),
  google('Google', '8.8.8.8'),
  quad9('Quad9', '9.9.9.9');

  const NameLookup(this.label, this.note);

  final String label;
  final String note;
}

/// How often to make a backup without being asked.
enum AutoBackup {
  off('Off'),
  daily('Daily', Duration(days: 1)),
  weekly('Weekly', Duration(days: 7));

  const AutoBackup(this.label, [this.every]);

  final String label;
  final Duration? every;
}

/// Which articles to be told about.
enum NewsChoice {
  off('Off'),
  mine('My titles'),
  all('All');

  const NewsChoice(this.label);

  final String label;
}

/// Which days the calendar shows.
enum CalendarSpan {
  ahead('Next 7 days'),
  week('Monday to Monday'),
  month('Month');

  const CalendarSpan(this.label);

  final String label;
}

enum UnitSwipe {
  nothing('Nothing'),
  bookmark('Bookmark'),
  finished('Finished'),
  download('Download');

  const UnitSwipe(this.label);

  final String label;
}

enum SearchLook {
  posters('Posters'),
  details('Details');

  const SearchLook(this.label);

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
