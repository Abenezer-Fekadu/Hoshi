import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/router.dart';
import '../../core/share.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../extensions/open_link.dart';

/// Whether this device can show [url] inside the app.
bool showsInside(Uri url) =>
    WebViewPlatform.instance != null &&
    (url.isScheme('https') || url.isScheme('http'));

/// Opens a page in the app, or in the browser where that does not work.
Future<void> openWebPage(
  BuildContext context,
  Uri url, {
  String title = '',
}) async {
  if (showsInside(url)) {
    await context.push(Routes.web(url, title: title));
  } else if (!await launchUrl(url, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    showMessage(context, 'No app here can open this page');
  }
}

/// A page of a site, with a way back to the title that it came from.
class WebPage extends ConsumerStatefulWidget {
  const WebPage({super.key, required this.url, this.title = ''});

  final Uri url;
  final String title;

  @override
  ConsumerState<WebPage> createState() => _WebPageState();
}

class _WebPageState extends ConsumerState<WebPage> {
  late final WebViewController _web;
  late var _at = widget.url;
  late var _title = widget.title;
  var _progress = 0;
  var _canGoBack = false;
  WebResourceError? _error;

  @override
  void initState() {
    super.initState();
    _web = WebViewController();
    _open().catchError(
      (Object error) => debugPrint('The page did not open: $error'),
    );
  }

  Future<void> _open() async {
    await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _web.setNavigationDelegate(
      NavigationDelegate(
        onProgress: (progress) => _set(() => _progress = progress),
        onPageStarted: (_) => _set(() => _error = null),
        onPageFinished: (_) => _finished().ignore(),
        onUrlChange: (change) => _moved(change.url),
        // Sites try to open other apps. Whoever wants that has a browser.
        onNavigationRequest: (request) =>
            Uri.tryParse(request.url)?.isScheme('http') == true ||
                Uri.tryParse(request.url)?.isScheme('https') == true ||
                !request.isMainFrame
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) _set(() => _error = error);
        },
      ),
    );
    await _web.loadRequest(widget.url);
  }

  void _set(VoidCallback change) {
    if (mounted) setState(change);
  }

  Future<void> _finished() async {
    _set(() => _progress = 100);
    if (widget.title.isNotEmpty) return;
    final title = await _web.getTitle() ?? '';
    _set(() => _title = title);
  }

  Future<void> _moved(String? url) async {
    final canGoBack = await _web.canGoBack();
    _set(() {
      _canGoBack = canGoBack;
      if (Uri.tryParse(url ?? '') case final at? when at.hasAuthority) {
        _at = at;
      }
    });
  }

  void _reload() {
    _set(() => _error = null);
    _web.reload().ignore();
  }

  void _openInBrowser() =>
      launchUrl(_at, mode: LaunchMode.externalApplication).ignore();

  Future<void> _forget() async {
    await WebViewCookieManager().clearCookies();
    await _web.clearLocalStorage();
    await _web.clearCache();
    if (!mounted) return;
    showMessage(context, 'Signed out of all sites in Hoshi');
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secure = _at.isScheme('https');
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _web.goBack().ignore();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  spacing: 10,
                  children: [
                    FloatingIconButton(
                      icon: Icons.close_rounded,
                      label: 'Close',
                      onTap: () => context.pop(),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title.isEmpty ? _at.host : _title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                          Row(
                            spacing: 4,
                            children: [
                              Icon(
                                secure
                                    ? Icons.lock_rounded
                                    : Icons.lock_open_rounded,
                                size: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                                semanticLabel: secure
                                    ? 'Encrypted'
                                    : 'Not encrypted',
                              ),
                              Flexible(
                                child: Text(
                                  _at.host,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    FloatingIconButton(
                      icon: Icons.refresh_rounded,
                      label: 'Load again',
                      onTap: _reload,
                    ),
                    FloatingPanel(
                      radius: 24,
                      child: SizedBox.square(
                        dimension: 46,
                        child: _menu(context),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 3,
                child: _progress < 100
                    ? LinearProgressIndicator(value: _progress / 100)
                    : null,
              ),
              Expanded(
                child: _error == null
                    ? WebViewWidget(controller: _web)
                    : MessageView(
                        icon: Icons.cloud_off_rounded,
                        title: 'This page did not open',
                        message: _error!.description,
                        action: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: _openInBrowser,
                              child: const Text('Open in the browser'),
                            ),
                            FilledButton(
                              onPressed: _reload,
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: 'More',
    icon: const Icon(Icons.more_vert_rounded),
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      PopupMenuItem(
        value: () => openPastedLink(context, ref, _at).ignore(),
        child: const Text('Find this title in Hoshi'),
      ),
      PopupMenuItem(
        value: _openInBrowser,
        child: const Text('Open in the browser'),
      ),
      PopupMenuItem(
        value: () async {
          if (!await shareText('$_at') && context.mounted) {
            showMessage(context, 'Link copied');
          }
        },
        child: const Text('Share the link'),
      ),
      PopupMenuItem(
        value: () => _forget().ignore(),
        child: const Text('Sign out of all sites'),
      ),
    ],
  );
}
