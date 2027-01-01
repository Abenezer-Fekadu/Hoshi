/// The longer texts about the app. Whoever changes what Hoshi sends or stores
/// has to change [privacyPolicy] as well.
library;

typedef Part = ({String title, String text});

const developer = 'Abenezer-Fekadu';
const sourceCode = 'https://github.com/Abenezer-Fekadu/Hoshi';
const website = 'https://lumen-hoshi-web.vercel.app/hoshi';

/// Where people can give something, on the page “Support us”. To add a way,
/// add a line, such as `(title: 'Ko-fi', address: 'https://…')`.
const supportLinks = <({String title, String address})>[];

/// The day the texts below were last changed.
const wordsFrom = '31 December 2026';

const questions = <Part>[
  (
    title: 'Why is there nothing to watch or read?',
    text:
        'Hoshi comes without any sites. AniList tells it about titles, and '
        'extensions bring the episodes and chapters. Open Extensions in the '
        'bar at the bottom to install one. Files of your own, such as videos, '
        'CBZ or folders of pictures, work without any: open Local sources at '
        'the top of Extensions and add the folder.',
  ),
  (
    title: 'It opened the wrong title. What now?',
    text:
        'On the page of the title, open Episodes or Chapters and choose '
        '“Wrong title?”. Point out the right one, and Hoshi remembers it.',
  ),
  (
    title: 'An episode does not play',
    text:
        'Choose another server in the player, or put the ones that work first '
        'under Settings, Extensions, Servers. Some providers block sites: DNS over HTTPS '
        'under Settings, Downloads, Connection can help. If all of a site is down, use another '
        'extension from the menu on the page of the title.',
  ),
  (
    title: 'What does an extension do when it does not have a title?',
    text:
        'Hoshi asks your other extensions, one after the other, and says '
        'where it found it. You can turn that off under Settings, Extensions.',
  ),
  (
    title: 'Which chapters does “Download the next 5” take?',
    text:
        'Those after the last one you opened here or finished on your list, '
        'without what is already on this device. The menu says which. To '
        'begin somewhere else, hold a chapter and choose Download from here.',
  ),
  (
    title: 'My list was not updated',
    text:
        'It is updated when you finish an episode or chapter. Settings, '
        'Tracking shows when that is, and whether something still waits to be '
        'sent. Incognito mode pauses it, for everything or for the '
        'extensions you chose it for.',
  ),
  (
    title: 'How do I skip openings, endings, recaps and filler?',
    text:
        'Under Settings, Player. Where they are comes from AniSkip and '
        'MyAnimeList, '
        'which volunteers fill, so new or rare anime may be missing. You can '
        'mark an opening yourself in the menu of the player.',
  ),
  (
    title: 'Where are my downloads?',
    text:
        'Settings, Downloads shows the folder. Change lets you choose any '
        'other one, on the phone or its memory card. Inside it, each title '
        'has a folder of its own.',
  ),
  (
    title: 'Can another app download for me?',
    text:
        'Episodes, yes: choose it under Settings, Downloads. Hoshi hands over '
        'the link and cannot see what becomes of it, so those do not appear '
        'under Downloads and do not play offline in Hoshi.',
  ),
  (
    title: 'What are the stories?',
    text:
        'What the people you follow at AniList watched, read or wrote in the '
        'last two days. MyAnimeList does not tell apps about friends, so '
        'there are none from there.',
  ),
  (
    title: 'Where are my favourites kept?',
    text:
        'On this device and in its backups. With AniList also on your profile '
        'there, where everybody can see them. Settings, Library has a switch '
        'for that. MyAnimeList does not let apps see or change favourites.',
  ),
  (
    title: 'Hoshi stutters or needs much power',
    text:
        'Choose Few under Settings, Appearance, Movement. That turns the effects off that '
        'ask most of a device, above all the glow behind pages.',
  ),
  (
    title: 'I forgot my PIN',
    text:
        'Nobody can tell you what it was. Clear the data of Hoshi in the '
        'settings of your phone, or install it again, and restore a backup '
        'file if you have one. Your AniList and MyAnimeList lists are safe '
        'there.',
  ),
  (
    title: 'What works without a connection?',
    text:
        'Everything you downloaded, your own files, your history and your '
        'settings. What you finish meanwhile goes to your list later.',
  ),
];

const privacyPolicy = <Part>[
  (
    title: 'In short',
    text:
        'Hoshi has no server of its own, no accounts of its own, no ads, no '
        'analytics and no crash reports. Its developer learns nothing about '
        'you from it.',
  ),
  (
    title: 'What stays on this device',
    text:
        'Your history, saved titles, categories, notes, settings, downloads, '
        'backups and the log, and your list while you connect no account. Sign-ins and the PIN are in the keychain or '
        'keystore of the device; of the PIN only something that it cannot be '
        'read back from. On a Linux without a keyring, they are in a file that '
        'only you can open. On a phone, removing Hoshi deletes all this, '
        'except for downloads and files you put in a shared folder. On a '
        'computer it stays, in case you come back.',
  ),
  (
    title: 'AniList and MyAnimeList',
    text:
        'Facts about titles come from AniList, so it receives what you search '
        'and open. It is also asked by name for pictures of titles in your '
        'history and of your own files. When you sign in, the service you chose also receives your '
        'progress and the changes you make to your list, follow or like. '
        'AniList shows your favourites on your profile, unless you turn that '
        'off under Settings, Library. What it does with them is in its own privacy policy. You can sign '
        'out under Settings, Tracking.',
  ),
  (
    title: 'AniSkip, MyAnimeList and ani.zip',
    text:
        'To find openings and filler, Hoshi sends the number of the anime and '
        'of the episode to AniSkip, and opens the list of episodes at '
        'MyAnimeList. '
        'Pictures and descriptions of episodes come from ani.zip, which gets '
        'the number of the anime too, and from TheTVDB, where it keeps the '
        'pictures. Turn these off under Settings, Player. MyAnimeList is also '
        'asked for the songs and news of a title when you open it. A tap on a '
        'song opens it on YouTube. Nothing about you is added.',
  ),
  (
    title: 'Your files',
    text:
        'Hoshi sees a folder only after you choose it. To keep downloads in a '
        'folder that Android protects, it asks for the right to manage files, '
        'and uses it for that folder only. None of your files are sent '
        'anywhere.',
  ),
  (
    title: 'Extensions',
    text:
        'An extension contacts the sites that are listed on its page, and no '
        'others. These see your address on the internet and what you open, as '
        'they would in a browser.',
  ),
  (
    title: 'Web pages',
    text:
        'When you open the page of a title, the site of an extension or the '
        'guide on the website of Hoshi, that site sees you as it would in a '
        'browser, and can keep cookies here. “Sign out of all '
        'sites” in the menu of such a page deletes them.',
  ),
  (
    title: 'Other requests',
    text:
        'GitHub is asked for new versions and extensions. News, if you turn '
        'it on, comes from MyAnimeList. With DNS over HTTPS, the service you '
        'chose sees the names of the sites. When you send a video to a TV or '
        'to another app, that receives the link.',
  ),
  (
    title: 'All of them',
    text:
        'Like every site on the internet, all of these see your address on '
        'the internet. Hoshi sends your name or email to none of them.',
  ),
];

const disclaimer = <Part>[
  (
    title: 'Hoshi hosts nothing',
    text:
        'There are no videos, chapters or pictures in this app, and none on a '
        'server that belongs to it. What you see comes straight from the '
        'sites that extensions contact, or from your own device.',
  ),
  (
    title: 'Extensions are up to you',
    text:
        'You decide which ones to install. Their authors are responsible for '
        'them, and you for using them only where you may. Laws and the terms '
        'of sites differ, so look at those that apply to you.',
  ),
  (
    title: 'Nobody else is behind this',
    text:
        'Hoshi is not affiliated with AniList, MyAnimeList, AniSkip or '
        'any site, studio or publisher. Names and covers belong to their '
        'owners.',
  ),
  (
    title: 'A project for learning',
    text:
        'Hoshi is made to learn how such an app works. It is free, and comes '
        'as it is, without any warranty.',
  ),
  (
    title: 'If you can, support the makers',
    text:
        'Anime and manga exist because somebody pays for them. If something '
        'you love is sold or streamed where you live, get it there.',
  ),
];
