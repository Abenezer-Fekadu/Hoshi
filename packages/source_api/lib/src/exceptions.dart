/// Something went wrong while asking a source for data.
///
/// [message] is written for the person using the app. [cause] carries the
/// technical detail for logs and extension authors.
class SourceException implements Exception {
  const SourceException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => cause == null ? message : '$message ($cause)';
}
