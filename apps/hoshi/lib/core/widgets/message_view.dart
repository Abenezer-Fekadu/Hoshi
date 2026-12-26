import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../backup/backup_service.dart';
import '../net/offline.dart';
import '../updates/update_service.dart';

/// The words to show for any error. Unexpected ones stay generic here and go
/// to the console in full.
String errorMessage(Object error) {
  final cause = switch (error) {
    SourceException(:final cause) || TrackerException(:final cause) => cause,
    _ => error,
  };
  if (cause is OfflineException) return offlineMessage;
  if (error is SourceException) return error.message;
  if (error is TrackerException) return error.message;
  if (error is UpdateException) return error.message;
  if (error is BackupException) return error.message;
  debugPrint('Unexpected error: $error');
  return 'Something went wrong. Please try again.';
}

/// Fills an area that has nothing to show, and says what to do about it.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  MessageView.error(Object error, {super.key, VoidCallback? onRetry})
    : icon = Icons.cloud_off_rounded,
      title = 'This could not be loaded',
      message = errorMessage(error),
      action = onRetry == null
          ? null
          : FilledButton(onPressed: onRetry, child: const Text('Try again'));

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32)
            .copyWith(bottom: 32 + MediaQuery.paddingOf(context).bottom),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: ShapeDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  shape: const StarBorder(
                    points: 8,
                    innerRadiusRatio: .82,
                    pointRounding: .5,
                    valleyRounding: .5,
                  ),
                ),
                child: Icon(icon, size: 36, color: theme.colorScheme.primary),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 24), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws an [AsyncValue]: [loading], an error with a retry button, or [data].
/// Data that is being refreshed stays on screen.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.loading = const Center(child: CircularProgressIndicator()),
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget loading;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncValue(:final error?, isLoading: false) => MessageView.error(
      error,
      onRetry: onRetry,
    ),
    AsyncValue(hasValue: true, :final value) => data(value as T),
    _ => loading,
  };
}

void showMessage(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  Duration? duration,
}) => showMessageOn(
  ScaffoldMessenger.of(context),
  message,
  action: action,
  duration: duration,
);

/// For after the widget that asked may have gone: the messenger stays.
void showMessageOn(
  ScaffoldMessengerState messenger,
  String message, {
  SnackBarAction? action,
  Duration? duration,
}) {
  final screen = MediaQuery.sizeOf(messenger.context);
  final side = math.max(16.0, (screen.width - 420) / 2);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: action == null ? TextAlign.center : TextAlign.start,
        ),
        action: action,
        duration: duration ?? const Duration(seconds: 4),
        persist: false,
        // Clear of the dock.
        margin: EdgeInsets.fromLTRB(side, 0, side, 96),
      ),
    );
}
