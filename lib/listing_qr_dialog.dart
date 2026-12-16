import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

class ListingQrDialog {
  static Future<void> show(
    BuildContext context, {
    required String productId,
    required String productName,
  }) async {
    final deepLink = 'sokolink://product/$productId';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Listing QR code'),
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
              const Text(
                'Scan with a phone that has SokoLink installed to open this listing. '
                'This QR currently contains the app deep link; it is not a public web page.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await SharePlus.instance.share(ShareParams(
                title: 'SokoLink • $productName',
                text: '$productName\nOpen in SokoLink: $deepLink',
              ));
            },
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share link'),
          ),
        ],
      ),
    );
  }
}
