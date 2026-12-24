/// Something went wrong while talking to a catalogue or tracker.
///
/// [message] is written for the person using the app.
class TrackerException implements Exception {
  const TrackerException(
    this.message, {
    this.cause,
    this.signedOut = false,
    this.temporary = false,
  });

  final String message;
  final Object? cause;

  /// The service no longer accepts the sign-in, so a new one is needed.
  final bool signedOut;

  /// The same request may well succeed later.
  final bool temporary;

  @override
  String toString() => cause == null ? message : '$message ($cause)';
}
