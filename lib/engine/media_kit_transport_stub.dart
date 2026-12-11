import 'transport.dart';
import '../sources/source.dart';

/// Web stub for MediaKitTransport (mpv via media_kit is not available on web).
class MediaKitTransport implements Transport {
  @override
  Stream<bool> get playing => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Stream<bool> get buffering => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Stream<void> get completed => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Stream<String> get errors => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Stream<int> get positionMs => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  int get durationMs => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  int get currentPositionMs => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  bool get supportsEq => false;

  @override
  bool canPlay(Playable p) => false;

  @override
  Future<void> open(Playable p, {int startMs = 0}) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> play() => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> pause() => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> seek(int ms) => throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> setSpeed(double speed) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> setVolume(double volume) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> setEq(bool enabled, List<double> gainsDb) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  bool get supportsSpatial => false;

  @override
  Future<void> setSpatial(bool on) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  bool get supportsMixFilter => false;

  @override
  Future<void> setMixChain(bool on) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> setMixFilter(double highpassHz, double lowpassHz) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> setProtection(bool on) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<List<AudioOutput>> outputs() =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> setOutput(String id) =>
      throw UnsupportedError('MediaKitTransport not available on web');

  @override
  Future<void> dispose() => Future.value();
}