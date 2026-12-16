import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

class ListingQrDialog {
  static Future<void> show(
    BuildContext context, {
    required String productId,
    required String productName,
    String languageCode = 'en',
  }) async {
    final deepLink = 'sokolink://product/$productId';
    final lang = languageCode.toLowerCase();
    String t(String key) {
      const translations = <String, Map<String, String>>{
        'sw': {
          'Listing QR code': 'Msimbo wa QR wa tangazo',
          'Scan with a phone that has SokoLink installed to open this listing. This QR currently contains the app deep link; it is not a public web page.': 'Changanua kwa simu yenye SokoLink ili kufungua tangazo hili. QR hii ina kiungo cha programu; si ukurasa wa wavuti wa umma.',
          'Close': 'Funga',
          'Share link': 'Shiriki kiungo',
          'Open in SokoLink': 'Fungua kwenye SokoLink',
        },
        'fr': {
          'Listing QR code': 'Code QR de l’annonce',
          'Scan with a phone that has SokoLink installed to open this listing. This QR currently contains an app deep link, not a public web page.': 'Scannez avec un téléphone où SokoLink est installé pour ouvrir cette annonce. Ce QR contient un lien vers l’application, pas une page web publique.',
          'Close': 'Fermer',
          'Share link': 'Partager le lien',
          'Open in SokoLink': 'Ouvrir dans SokoLink',
        },
        'ar': {
          'Listing QR code': 'رمز QR للإعلان',
          'Scan with a phone that has SokoLink installed to open this listing. This QR currently contains an app deep link, not a public web page.': 'امسح الرمز بهاتف مثبت عليه SokoLink لفتح الإعلان. يحتوي هذا الرمز حالياً على رابط داخلي للتطبيق وليس صفحة ويب عامة.',
          'Close': 'إغلاق',
          'Share link': 'مشاركة الرابط',
          'Open in SokoLink': 'افتح في SokoLink',
        },
      };
      return translations[lang]?[key] ?? key;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t('Listing QR code')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(productName, textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: QrImageView(
                  data: deepLink,
                  version: QrVersions.auto,
                  size: 220,
                  backgroundColor: Colors.white,
                  semanticsLabel: 'SokoLink listing QR code',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t('Scan with a phone that has SokoLink installed to open this listing. This QR currently contains an app deep link, not a public web page.'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Close')),
          ),
          FilledButton.icon(
            onPressed: () async {
              await SharePlus.instance.share(ShareParams(
                title: 'SokoLink • $productName',
                text: '$productName\n${t('Open in SokoLink')}: $deepLink',
              ));
            },
            icon: const Icon(Icons.share_outlined),
            label: Text(t('Share link')),
          ),
        ],
      ),
    );
  }
}
