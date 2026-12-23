import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum SpeechAvailability {
  ready,
  microphonePermissionDenied,
  recognitionUnavailable,
}

enum SpeechTranscriptionFailure {
  microphonePermissionDenied,
  noSpeech,
  unavailable,
  network,
  failed,
}

class SpeechTranscriptionService {
  SpeechTranscriptionService({SpeechToText? speechToText})
    : _speechToText = speechToText ?? SpeechToText();

  final SpeechToText _speechToText;
  bool _isInitialized = false;

  bool get isListening => _speechToText.isListening;

  Future<SpeechAvailability> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<SpeechTranscriptionFailure> onError,
  }) async {
    final available = await _speechToText.initialize(
      onStatus: onStatus,
      onError: (error) => onError(_mapError(error)),
    );
    if (!available) {
      return await _speechToText.hasPermission
          ? SpeechAvailability.recognitionUnavailable
          : SpeechAvailability.microphonePermissionDenied;
    }

    _isInitialized = true;
    return SpeechAvailability.ready;
  }

  Future<void> startListening({required SpeechResultListener onResult}) async {
    if (!_isInitialized) {
      throw StateError('Speech recognition has not been initialized.');
    }
    if (_speechToText.isListening) return;

    await _speechToText.listen(
      onResult: onResult,
      listenOptions: SpeechListenOptions(
        cancelOnError: true,
        partialResults: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 5),
        listenFor: const Duration(minutes: 2),
      ),
    );
  }

  Future<void> stopListening() async {
    if (_isInitialized && _speechToText.isListening) {
      await _speechToText.stop();
    }
  }

  Future<void> cancel() async {
    if (_isInitialized && _speechToText.isListening) {
      await _speechToText.cancel();
    }
  }

  SpeechTranscriptionFailure _mapError(SpeechRecognitionError error) {
    final message = error.errorMsg.toLowerCase();
    if (message.contains('permission') || message.contains('not_allowed')) {
      return SpeechTranscriptionFailure.microphonePermissionDenied;
    }
    if (message.contains('no_match') || message.contains('no match')) {
      return SpeechTranscriptionFailure.noSpeech;
    }
    if (message.contains('unavailable') || message.contains('not_available')) {
      return SpeechTranscriptionFailure.unavailable;
    }
    if (message.contains('network') ||
        message.contains('timeout') ||
        message.contains('connection')) {
      return SpeechTranscriptionFailure.network;
    }
    return SpeechTranscriptionFailure.failed;
  }
}
