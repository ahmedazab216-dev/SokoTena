class ConditionChecklist {
  static const List<String> _conditionValues = [
    'New',
    'Used - Like new',
    'Used - Excellent condition',
    'Used - Good condition',
    'Used - Fair condition',
    'Needs repair',
    'For parts / not working',
  ];

  static const Map<String, Map<String, String>> _conditionLabels = {
    'en': {
      'New': 'New',
      'Used - Like new': 'Used — Like new',
      'Used - Excellent condition': 'Used — Excellent',
      'Used - Good condition': 'Used — Good',
      'Used - Fair condition': 'Used — Fair',
      'Needs repair': 'Needs repair',
      'For parts / not working': 'For parts / not working',
    },
    'sw': {
      'New': 'Mpya',
      'Used - Like new': 'Imetumika — kama mpya',
      'Used - Excellent condition': 'Imetumika — hali bora sana',
      'Used - Good condition': 'Imetumika — hali nzuri',
      'Used - Fair condition': 'Imetumika — hali ya wastani',
      'Needs repair': 'Inahitaji matengenezo',
      'For parts / not working': 'Kwa vipuri / haifanyi kazi',
    },
    'fr': {
      'New': 'Neuf',
      'Used - Like new': 'Occasion — comme neuf',
      'Used - Excellent condition': 'Occasion — excellent état',
      'Used - Good condition': 'Occasion — bon état',
      'Used - Fair condition': 'Occasion — état correct',
      'Needs repair': 'À réparer',
      'For parts / not working': 'Pour pièces / hors service',
    },
    'ar': {
      'New': 'جديد',
      'Used - Like new': 'مستعمل — كالجديد',
      'Used - Excellent condition': 'مستعمل — ممتاز',
      'Used - Good condition': 'مستعمل — جيد',
      'Used - Fair condition': 'مستعمل — مقبول',
      'Needs repair': 'يحتاج إلى إصلاح',
      'For parts / not working': 'للقطع / لا يعمل',
    },
  };

  /// Convert historic listing/draft labels into the current canonical values.
  /// Unknown legacy values remain readable by mapping to the neutral used grade.
  static String canonicalCondition(String raw) {
    final value = raw.trim().toLowerCase().replaceAll('_', ' ').replaceAll(RegExp(r'\\s+'), ' ');
    if (value == 'new' || value == 'brand new') return 'New';
    if (value.contains('like new')) return 'Used - Like new';
    if (value.contains('excellent')) return 'Used - Excellent condition';
    if (value.contains('fair') || value == 'acceptable') return 'Used - Fair condition';
    if (value.contains('repair') || value.contains('needs fixing')) return 'Needs repair';
    if (value.contains('parts') || value.contains('not working') || value == 'broken') return 'For parts / not working';
    if (value.contains('good') || value == 'used' || value == 'second hand' || value == 'pre-owned') return 'Used - Good condition';
    return 'Used - Good condition';
  }

  /// Canonical values are persisted; labels are localized for display.
  static List<Map<String, String>> conditionOptions(String languageCode) {
    final language = _conditionLabels.containsKey(languageCode) ? languageCode : 'en';
    return List<Map<String, String>>.unmodifiable(_conditionValues.map((value) => {
      'value': value,
      'label': _conditionLabels[language]![value]!,
    }));
  }


  static const Map<String, Map<String, String>> _defectCopy = {
    'en': {
      'label': 'Known defects / missing parts (if any)',
      'hint': 'Describe scratches, faults, repairs or missing accessories',
      'required': 'Please describe the known defects or faults for this condition grade.',
    },
    'sw': {
      'label': 'Kasoro / sehemu zinazokosekana (ikiwa zipo)',
      'hint': 'Eleza mikwaruzo, hitilafu, matengenezo au vifaa vinavyokosekana',
      'required': 'Tafadhali eleza kasoro au hitilafu zinazojulikana kwa hali hii ya bidhaa.',
    },
    'fr': {
      'label': 'Défauts connus / pièces manquantes (le cas échéant)',
      'hint': 'Décrivez les rayures, pannes, réparations ou accessoires manquants',
      'required': 'Veuillez décrire les défauts ou pannes connus pour cet état.',
    },
    'ar': {
      'label': 'العيوب المعروفة / الأجزاء المفقودة (إن وجدت)',
      'hint': 'اذكر الخدوش أو الأعطال أو الإصلاحات أو الملحقات الناقصة',
      'required': 'يرجى توضيح العيوب أو الأعطال المعروفة لهذه الدرجة من الحالة.',
    },
  };

  static String defectFieldLabel(String languageCode) =>
      (_defectCopy[languageCode] ?? _defectCopy['en']!)['label']!;
  static String defectFieldHint(String languageCode) =>
      (_defectCopy[languageCode] ?? _defectCopy['en']!)['hint']!;
  static String defectRequiredMessage(String languageCode) =>
      (_defectCopy[languageCode] ?? _defectCopy['en']!)['required']!;

  static bool requiresDefectDisclosure(String condition) =>
      condition == 'Used - Fair condition' ||
      condition == 'Needs repair' ||
      condition == 'For parts / not working';

  static const Map<String, Map<String, List<String>>> _labels = {
    'phones': {
      'en': ['Screen and touch tested', 'Cameras tested', 'Charging tested', 'Buttons and speakers tested'],
      'sw': ['Skrini na mguso vimejaribiwa', 'Kamera zimejaribiwa', 'Kuchaji kumejaribiwa', 'Vitufe na spika vimejaribiwa'],
      'fr': ['Écran et tactile testés', 'Caméras testées', 'Recharge testée', 'Boutons et haut-parleurs testés'],
      'ar': ['تم اختبار الشاشة واللمس', 'تم اختبار الكاميرات', 'تم اختبار الشحن', 'تم اختبار الأزرار ومكبرات الصوت'],
    },
    'tv': {
      'en': ['Screen checked for lines or cracks', 'Picture and sound tested', 'Remote included or noted', 'Ports and connections tested'],
      'sw': ['Skrini imekaguliwa nyufa au mistari', 'Picha na sauti vimejaribiwa', 'Remote imejumuishwa au imeelezwa', 'Viunganishi vimejaribiwa'],
      'fr': ['Écran vérifié (lignes ou fissures)', 'Image et son testés', 'Télécommande incluse ou signalée', 'Ports et connexions testés'],
      'ar': ['تم فحص الشاشة من الخطوط أو الكسور', 'تم اختبار الصورة والصوت', 'تم توضيح وجود جهاز التحكم', 'تم اختبار المنافذ والتوصيلات'],
    },
    'furniture': {
      'en': ['Frame and legs checked', 'Drawers and doors tested', 'Scratches or stains shown in photos', 'No major wobble or damage'],
      'sw': ['Fremu na miguu vimekaguliwa', 'Droo na milango vimejaribiwa', 'Mikwaruzo au madoa yanaonekana kwenye picha', 'Hakuna kuyumba au uharibifu mkubwa'],
      'fr': ['Cadre et pieds vérifiés', 'Tiroirs et portes testés', 'Rayures ou taches visibles en photo', 'Pas de défaut majeur ni instabilité'],
      'ar': ['تم فحص الهيكل والأرجل', 'تم اختبار الأدراج والأبواب', 'الخدوش أو البقع ظاهرة في الصور', 'لا يوجد تلف كبير أو عدم ثبات'],
    },
    'appliances': {
      'en': ['Power-on test completed', 'Main functions tested', 'Cable and accessories checked', 'Noise, leaks or faults disclosed'],
      'sw': ['Kifaa kimewashwa na kujaribiwa', 'Kazi kuu zimejaribiwa', 'Waya na vifaa vimekaguliwa', 'Kelele, uvujaji au hitilafu zimeelezwa'],
      'fr': ['Mise sous tension testée', 'Fonctions principales testées', 'Câble et accessoires vérifiés', 'Bruit, fuite ou défaut signalé'],
      'ar': ['تم اختبار تشغيل الجهاز', 'تم اختبار الوظائف الأساسية', 'تم فحص الكابل والملحقات', 'تم توضيح أي ضوضاء أو تسريب أو عطل'],
    },
    'general': {
      'en': ['Item cleaned and inspected', 'All included parts shown', 'Visible wear disclosed in photos', 'Known faults clearly described'],
      'sw': ['Bidhaa imesafishwa na kukaguliwa', 'Sehemu zote zilizopo zimeonyeshwa', 'Matumizi yanaonekana kwenye picha', 'Hitilafu zinazojulikana zimeelezwa'],
      'fr': ['Article nettoyé et inspecté', 'Toutes les pièces incluses montrées', 'Usure visible indiquée en photo', 'Défauts connus clairement décrits'],
      'ar': ['تم تنظيف السلعة وفحصها', 'تم إظهار جميع الأجزاء المرفقة', 'آثار الاستخدام ظاهرة في الصور', 'تم توضيح العيوب المعروفة'],
    },
  };

  static String _group(String category) {
    final value = category.toLowerCase();
    if (value.contains('phone') || value.contains('tablet') || value.contains('computer') || value.contains('laptop')) return 'phones';
    if (value.contains('tv') || value.contains('television')) return 'tv';
    if (value.contains('furniture') || value.contains('home')) return 'furniture';
    if (value.contains('appliance') || value.contains('electronic')) return 'appliances';
    return 'general';
  }

  static List<String> prompts({required String category, required String languageCode}) {
    final group = _group(category);
    final language = _labels[group]!.containsKey(languageCode) ? languageCode : 'en';
    return List<String>.unmodifiable(_labels[group]![language]!);
  }

  static String disclosure(List<String> checks, {required String languageCode}) {
    if (checks.isEmpty) return '';
    final labels = {
      'en': 'Seller-reported checks (not independently verified):',
      'sw': 'Ukaguzi ulioripotiwa na muuzaji (haujathibitishwa):',
      'fr': 'Contrôles déclarés par le vendeur (non vérifiés indépendamment) :',
      'ar': 'فحوصات أبلغ عنها البائع (غير مؤكدة بشكل مستقل):',
    };
    final language = labels.containsKey(languageCode) ? languageCode : 'en';
    return '${labels[language]} ${checks.join(' • ')}';
  }
}
