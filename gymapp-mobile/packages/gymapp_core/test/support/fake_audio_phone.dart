import 'dart:async';

import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

/// The phone's audio player: "plays" any file that is not marked broken, and says so.
class FakeAudioPhone extends JustAudioPlatform {
  final players = <String, _FakePlayer>{};

  /// Files whose sound cannot be read, by what they hold.
  bool Function(String path) isBroken = (_) => false;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async => players[request.id] = _FakePlayer(request.id, this);

  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest request) async => DisposePlayerResponse();

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(DisposeAllPlayersRequest request) async => DisposeAllPlayersResponse();

  _FakePlayer? get _last => players.values.lastOrNull;
  bool get isPlaying => _last?.isPlaying ?? false;
  Duration? get position => _last?.position;

  /// The recording reaches its end.
  void finish() => _last!.say(ProcessingStateMessage.completed, at: const Duration(seconds: 42));
}

class _FakePlayer extends AudioPlayerPlatform {
  final FakeAudioPhone _phone;
  final _events = StreamController<PlaybackEventMessage>.broadcast();
  bool isPlaying = false;
  Duration position = Duration.zero;

  _FakePlayer(super.id, this._phone);

  void say(ProcessingStateMessage state, {Duration? at}) {
    position = at ?? position;
    _events.add(PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime.now(),
      updatePosition: position,
      bufferedPosition: position,
      duration: const Duration(seconds: 42),
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
    ));
  }

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    final source = request.audioSourceMessage as UriAudioSourceMessage;
    if (_phone.isBroken(Uri.parse(source.uri).toFilePath())) throw Exception('not a sound');
    say(ProcessingStateMessage.ready, at: request.initialPosition ?? Duration.zero);
    return LoadResponse(duration: const Duration(seconds: 42));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    isPlaying = true;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    isPlaying = false;
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    say(ProcessingStateMessage.ready, at: request.position ?? Duration.zero);
    return SeekResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async => SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async => SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest request) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async => SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest request) async => SetShuffleModeResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async => DisposeResponse();
}
