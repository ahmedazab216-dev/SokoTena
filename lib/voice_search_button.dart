import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Short, user-initiated voice search. Recognition is provided by the device;
/// the transcript is inserted into the existing marketplace search field.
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

  String get _localePrefix => switch (widget.languageCode) {
    'ar' => 'ar',
    'sw' => 'sw',
    'fr' => 'fr',
    _ => 'en',
  };

  Future<void> _toggle() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (_initializing) return;
    setState(() => _initializing = true);
    try {
      _available = await _speech.initialize(
        onStatus: (status) { if (mounted) setState(() => _listening = status == 'listening'); },
        onError: (error) {
          if (mounted) {
            setState(() { _listening = false; _initializing = false; });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Voice search: ${error.errorMsg}')),
            );
          }
        },
      );
      if (!_available) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speech recognition is unavailable. Check microphone permission and the phone speech service.')),
        );
        return;
      }
      final locales = await _speech.locales();
      final matches = locales.where((item) => item.localeId.toLowerCase().startsWith(_localePrefix)).toList();
      final localeId = matches.isEmpty ? null : matches.first.localeId;
      await _speech.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 12),
        pauseFor: const Duration(seconds: 3),
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) widget.onText(words);
          if (result.finalResult && mounted) setState(() => _listening = false);
        },
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start voice search: $error')),
      );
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
    tooltip: _listening ? 'Stop voice search' : 'Search by voice',
    onPressed: _initializing ? null : _toggle,
    style: IconButton.styleFrom(
      backgroundColor: _listening ? const Color(0xFFB3261E) : const Color(0xFFFFE9A6),
      foregroundColor: _listening ? Colors.white : const Color(0xFF9C241D),
    ),
    icon: _initializing
      ? const SizedBox(width:19,height:19,child:CircularProgressIndicator(strokeWidth:2))
      : Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
  );
}
