import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Advisory, on-device listing-photo checks. Findings never auto-reject a listing.
class ListingQualityAssistant {
  static const _copy = <String, Map<String, String>>{
    'en': {
      'few': 'Add 2–3 different angles if possible; listings with more useful photos are easier to assess.',
      'unreadable': 'Photo {n} could not be inspected by this checker. If it displays correctly, you can still publish it.',
      'small': 'Photo {n} has low resolution. Use the original image rather than a screenshot or thumbnail.',
      'dark': 'Photo {n} looks too dark. Retake it in brighter, even light.',
      'blur': 'Photo {n} may be out of focus. Retake it with the item steady and in focus.',
      'duplicate': 'Photo {n} looks very similar to another photo. Replace it with a different angle.',
    },
    'sw': {
      'few': 'Ikiwezekana ongeza picha 2–3 kutoka pembe tofauti ili mnunuzi aweze kukagua bidhaa vizuri.',
      'unreadable': 'Picha {n} haikuweza kukaguliwa na mfumo huu. Ikiwa inaonekana vizuri, bado unaweza kuitangaza.',
      'small': 'Picha {n} ina ubora mdogo. Tumia picha asili badala ya picha ndogo au picha ya skrini.',
      'dark': 'Picha {n} inaonekana giza sana. Piga tena kwenye mwanga mzuri.',
      'blur': 'Picha {n} inaweza kuwa haiko wazi. Hakikisha bidhaa imetulia na imelenga vizuri.',
      'duplicate': 'Picha {n} inafanana sana na picha nyingine. Badilisha kwa pembe tofauti.',
    },
    'ar': {
      'few': 'يفضل إضافة صورتين أو ثلاث من زوايا مختلفة حتى يستطيع المشتري تقييم السلعة.',
      'unreadable': 'تعذر على أداة الفحص قراءة الصورة {n}. إذا كانت تظهر بشكل صحيح، يمكنك متابعة النشر.',
      'small': 'دقة الصورة {n} منخفضة. استخدم الصورة الأصلية بدلاً من صورة مصغرة أو لقطة شاشة.',
      'dark': 'الصورة {n} مظلمة أكثر من اللازم. أعد التصوير في إضاءة جيدة ومتوازنة.',
      'blur': 'قد تكون الصورة {n} غير واضحة. ثبّت السلعة واضبط التركيز ثم أعد التصوير.',
      'duplicate': 'الصورة {n} تشبه صورة أخرى كثيراً. استبدلها بصورة من زاوية مختلفة.',
    },
    'fr': {
      'few': 'Ajoutez si possible 2 à 3 angles différents pour mieux présenter l’article.',
      'unreadable': 'La photo {n} n’a pas pu être analysée par cet outil. Si elle s’affiche correctement, vous pouvez quand même publier l’annonce.',
      'small': 'La résolution de la photo {n} est faible. Utilisez l’image originale.',
      'dark': 'La photo {n} semble trop sombre. Reprenez-la avec un éclairage uniforme.',
      'blur': 'La photo {n} semble floue. Stabilisez l’article et refaites la mise au point.',
      'duplicate': 'La photo {n} ressemble beaucoup à une autre. Remplacez-la par un angle différent.',
    },
  };

  static String _message(String language, String key, int index) {
    final copy = _copy[language] ?? _copy['en']!;
    return copy[key]!.replaceAll('{n}', index.toString());
  }

  static double _luma(img.Pixel pixel) =>
      0.2126 * pixel.r.toDouble() +
      0.7152 * pixel.g.toDouble() +
      0.0722 * pixel.b.toDouble();

  static List<bool> _averageHash(img.Image image) {
    final values = <double>[];
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final px = ((x + 0.5) * image.width / 8).floor().clamp(0, image.width - 1).toInt();
        final py = ((y + 0.5) * image.height / 8).floor().clamp(0, image.height - 1).toInt();
        values.add(_luma(image.getPixel(px, py)));
      }
    }
    final mean = values.reduce((a, b) => a + b) / values.length;
    return values.map((value) => value >= mean).toList(growable: false);
  }

  static int _hashDistance(List<bool> a, List<bool> b) {
    var distance = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) distance++;
    }
    return distance;
  }

  static (double, double) _brightnessAndSharpness(img.Image image) {
    final stepX = math.max(1, image.width ~/ 128).toInt();
    final stepY = math.max(1, image.height ~/ 128).toInt();
    var sum = 0.0;
    var count = 0;
    for (var y = 0; y < image.height; y += stepY) {
      for (var x = 0; x < image.width; x += stepX) {
        sum += _luma(image.getPixel(x, y));
        count++;
      }
    }
    final brightness = sum / math.max(1, count);

    final laplacians = <double>[];
    for (var y = 1; y < image.height - 1; y += stepY) {
      for (var x = 1; x < image.width - 1; x += stepX) {
        final center = _luma(image.getPixel(x, y));
        final laplace = _luma(image.getPixel(x - 1, y)) +
            _luma(image.getPixel(x + 1, y)) +
            _luma(image.getPixel(x, y - 1)) +
            _luma(image.getPixel(x, y + 1)) -
            4 * center;
        laplacians.add(laplace);
      }
    }
    if (laplacians.isEmpty) return (brightness, 0);
    final mean = laplacians.reduce((a, b) => a + b) / laplacians.length;
    final variance = laplacians
        .map((value) => (value - mean) * (value - mean))
        .reduce((a, b) => a + b) / laplacians.length;
    return (brightness, variance);
  }

  /// Returns localized advisory messages. It never changes or rejects seller media.
  static List<String> inspectImages(
    List<Uint8List> imageBytes, {
    String languageCode = 'en',
  }) {
    final language = _copy.containsKey(languageCode) ? languageCode : 'en';
    final findings = <String>[];
    if (imageBytes.length < 3) findings.add(_message(language, 'few', 0));

    final hashes = <List<bool>>[];
    for (var i = 0; i < imageBytes.length; i++) {
      final decoded = img.decodeImage(imageBytes[i]);
      if (decoded == null) {
        findings.add(_message(language, 'unreadable', i + 1));
        continue;
      }
      if (decoded.width < 480 || decoded.height < 480) {
        findings.add(_message(language, 'small', i + 1));
      }
      final (brightness, sharpness) = _brightnessAndSharpness(decoded);
      if (brightness < 42) findings.add(_message(language, 'dark', i + 1));
      if (sharpness < 18) findings.add(_message(language, 'blur', i + 1));

      final hash = _averageHash(decoded);
      if (hashes.any((previous) => _hashDistance(previous, hash) <= 3)) {
        findings.add(_message(language, 'duplicate', i + 1));
      }
      hashes.add(hash);
    }
    return List<String>.unmodifiable(findings);
  }
}
