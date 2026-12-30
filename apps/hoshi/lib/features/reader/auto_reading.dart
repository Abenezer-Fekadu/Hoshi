import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether pages go by on their own. It stays on from one chapter to the next,
/// and ends with the reader.
final autoReadingProvider = NotifierProvider.autoDispose<AutoReading, bool>(
  AutoReading.new,
);

class AutoReading extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}
