/// Lightweight on-device safety signals. These are warnings, not proof of fraud.
/// The app never auto-bans users or removes listings based on these heuristics.
class MarketplaceSafetyScanner {
  static List<String> scanText(String input) {
    final text = input.toLowerCase();
    final findings = <String>[];
    final patterns = <String, List<String>>{
      'Advance-payment pressure': [
        r'pay (?:a )?(?:deposit|advance|fee) before',
        r'send (?:the )?(?:deposit|advance payment) first',
        r'payment before viewing',
        r'lipa kwanza', r'lipa kabla ya kuona', r'tuma hela kwanza',
        r'ادفع مقدم', r'ادفع قبل المعاينة', r'رسوم قبل الاستلام',
        r'payer avant de voir', r'acompte avant visite',
      ],
      'Requests for secret codes or credentials': [
        r'send (?:me )?(?:your )?(?:otp|verification code|pin|password)',
        r'share (?:your )?(?:otp|pin|password)',
        r'tuma (?:otp|namba ya siri|nenosiri)',
        r'أرسل (?:رمز التحقق|كلمة المرور|الرقم السري)',
        r'envoyez (?:votre )?(?:code|mot de passe)',
      ],
      'Off-platform payment pressure': [
        r'pay outside (?:the )?app', r'pay me directly',
        r'tuma kwa namba yangu binafsi', r'lipa nje ya programu',
        r'حوّل خارج التطبيق', r'virement en dehors de',
      ],
      'Urgency or impersonation signals': [
        r'account will be blocked', r'official support needs your code',
        r'akaunti itafungwa', r'tuma code ya uthibitisho',
        r'سيتم إغلاق حسابك', r'الدعم الرسمي يحتاج الرمز',
      ],
    };
    for (final entry in patterns.entries) {
      if (entry.value.any((pattern) => RegExp(pattern, caseSensitive: false).hasMatch(text))) {
        findings.add(entry.key);
      }
    }
    return findings;
  }

  static List<String> scanListing({required String title, required String description}) {
    final findings = scanText('$title\n$description');
    if (RegExp(r'\b(guaranteed profit|double your money|investment return)\b', caseSensitive: false)
        .hasMatch('$title $description')) {
      findings.add('Unrealistic profit or investment claim');
    }
    return findings;
  }
}
