import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  Future<bool> initialize() async {
    _ready = await _speech.initialize(
      onStatus: (_) {},
      onError: (_) {},
    );
    await _tts.setSpeechRate(0.46);
    await _tts.setVolume(1.0);
    return _ready;
  }

  Future<String?> listen({required String localeId}) async {
    if (!_ready) await initialize();
    if (!_ready) return null;

    String? recognized;
    await _speech.listen(
      localeId: localeId,
      listenFor: const Duration(seconds: 12),
      pauseFor: const Duration(seconds: 3),
      onResult: (result) {
        if (result.finalResult) recognized = result.recognizedWords;
      },
    );
    // The speech plugin completes asynchronously; wait for recognition to stop.
    await Future<void>.delayed(const Duration(seconds: 13));
    if (_speech.isListening) await _speech.stop();
    return recognized;
  }

  Future<void> speak(String text, {required bool arabic}) async {
    await _tts.stop();
    await _tts.setLanguage(arabic ? 'ar-SA' : 'en-US');
    await _tts.speak(text);
  }

  Future<void> stop() async {
    await _speech.stop();
    await _tts.stop();
  }

  bool get isListening => _speech.isListening;

  Future<String?> listenQuick({
    required String localeId,
    int seconds = 6,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!_ready) await initialize();
    if (!_ready) return null;
    String? text;
    await _speech.listen(
      localeId: localeId,
      listenFor: Duration(seconds: seconds),
      pauseFor: const Duration(seconds: 2),
      onResult: (r) {
        text = r.recognizedWords;
      },
    );
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final end = DateTime.now().add(Duration(seconds: seconds + 1));
    while (_speech.isListening && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (_speech.isListening) await _speech.stop();
    return text;
  }
}
