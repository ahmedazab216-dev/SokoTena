import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// User-initiated speech recognition for the marketplace search field.
class VoiceSearchButton extends StatefulWidget {
  const VoiceSearchButton({super.key, required this.languageCode, required this.onText});
  final String languageCode;
  final ValueChanged<String> onText;

  @override
  State<VoiceSearchButton> createState() => _VoiceSearchButtonState();
}

class _VoiceSearchButtonState extends State<VoiceSearchButton> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _available = false;
  bool _listening = false;
  bool _initializing = false;
  bool _receivedWords = false;

  String get _languagePrefix => switch (widget.languageCode) {
    'ar' => 'ar',
    'sw' => 'sw',
    'fr' => 'fr',
    _ => 'en',
  };

  String _message(String english) {
    const translations = <String, Map<String, String>>{
      'Voice search is not available. Check that a speech recognition service is installed and enabled on your phone.': {
        'ar': 'البحث الصوتي غير متاح. تأكد من تثبيت وتفعيل خدمة التعرّف على الكلام في هاتفك.',
        'sw': 'Utafutaji wa sauti haupatikani. Hakikisha huduma ya utambuzi wa sauti imewekwa na kuwashwa kwenye simu.',
        'fr': 'La recherche vocale est indisponible. Vérifiez qu’un service de reconnaissance vocale est installé et activé sur votre téléphone.',
      },
      'No speech was detected. Tap the microphone and try again.': {
        'ar': 'لم يتم التقاط صوت. اضغط على الميكروفون وحاول مرة أخرى.',
        'sw': 'Hakuna sauti iliyosikika. Gusa maikrofoni ujaribu tena.',
        'fr': 'Aucune voix détectée. Touchez le microphone et réessayez.',
      },
      'Listening… speak now': {
        'ar': 'أستمع الآن… تفضل بالكلام',
        'sw': 'Ninasikiliza… ongea sasa',
        'fr': 'Écoute en cours… parlez maintenant',
      },
      'Stop voice search': {
        'ar': 'إيقاف البحث الصوتي',
        'sw': 'Simamisha utafutaji wa sauti',
        'fr': 'Arrêter la recherche vocale',
      },
      'Search by voice': {
        'ar': 'البحث بالصوت',
        'sw': 'Tafuta kwa sauti',
        'fr': 'Rechercher par la voix',
      },
    };
    return translations[english]?[widget.languageCode] ?? english;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(_message(message)),
        duration: const Duration(seconds: 3),
      ));
  }

  Future<void> _toggle() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      if (!_receivedWords) _showMessage('No speech was detected. Tap the microphone and try again.');
      return;
    }
    if (_initializing) return;
    setState(() {
      _initializing = true;
      _receivedWords = false;
    });

    try {
      _available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() {
            _listening = status == 'listening';
            if (status == 'done' || status == 'notListening') {
              _initializing = false;
            }
          });
          if ((status == 'done' || status == 'notListening') && !_receivedWords) {
            _showMessage('No speech was detected. Tap the microphone and try again.');
          }
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _initializing = false;
          });
          _showMessage('Voice search: ${error.errorMsg}');
        },
      );

      if (!_available) {
        _showMessage('Voice search is not available. Check that a speech recognition service is installed and enabled on your phone.');
        return;
      }

      // Prefer the selected app language, but let Android use its system
      // default when that language pack is not installed on the device.
      final locales = await _speech.locales();
      final matchingLocales = locales
          .where((item) => item.localeId.toLowerCase().startsWith(_languagePrefix))
          .toList();
      final localeId = matchingLocales.isEmpty ? null : matchingLocales.first.localeId;

      await _speech.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 5),
        partialResults: true,
        cancelOnError: false,
        listenMode: stt.ListenMode.search,
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) {
            _receivedWords = true;
            widget.onText(words);
          }
          if (result.finalResult && mounted) {
            setState(() => _listening = false);
          }
        },
      );
      if (mounted && _speech.isListening) {
        setState(() => _listening = true);
        _showMessage('Listening… speak now');
      }
    } catch (error) {
      _showMessage('Could not start voice search: $error');
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: _listening ? _message('Stop voice search') : _message('Search by voice'),
    onPressed: _initializing ? null : _toggle,
    style: IconButton.styleFrom(
      backgroundColor: _listening ? const Color(0xFFB3261E) : const Color(0xFFFFE9A6),
      foregroundColor: _listening ? Colors.white : const Color(0xFF9C241D),
    ),
    icon: _initializing
        ? const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth: 2))
        : Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
  );
}
