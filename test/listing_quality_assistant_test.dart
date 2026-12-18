import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sokotena/listing_quality_assistant.dart';

Uint8List _png({required int width, required int height, required int gray, bool pattern = false}) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final value = pattern && ((x ~/ 8 + y ~/ 8).isEven) ? 230 : gray;
      image.setPixelRgb(x, y, value, value, value);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('ListingQualityAssistant', () {
    test('gives actionable advice when fewer than three photos are supplied', () {
      final findings = ListingQualityAssistant.inspectImages(
        [_png(width: 640, height: 640, gray: 150, pattern: true)],
      );
      expect(findings.any((finding) => finding.contains('2–3')), isTrue);
    });

    test('detects dark and low-resolution photos', () {
      final findings = ListingQualityAssistant.inspectImages(
        [_png(width: 240, height: 240, gray: 10)],
      );
      expect(findings.any((finding) => finding.contains('low resolution')), isTrue);
      expect(findings.any((finding) => finding.contains('too dark')), isTrue);
    });

    test('detects duplicate images and localizes Arabic guidance', () {
      final photo = _png(width: 640, height: 640, gray: 150, pattern: true);
      final findings = ListingQualityAssistant.inspectImages(
        [photo, photo],
        languageCode: 'ar',
      );
      expect(findings.any((finding) => finding.contains('تشبه صورة أخرى')), isTrue);
    });

    test('does not reject unreadable images and reports them as advice', () {
      final findings = ListingQualityAssistant.inspectImages(
        [Uint8List.fromList([1, 2, 3])],
        languageCode: 'sw',
      );
      expect(findings.any((finding) => finding.contains('haikuweza kukaguliwa')), isTrue);
    });
  });
}
