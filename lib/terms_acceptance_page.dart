import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TermsAcceptancePage extends StatefulWidget {
  final VoidCallback onAccepted;
  const TermsAcceptancePage({super.key, required this.onAccepted});

  @override
  State<TermsAcceptancePage> createState() => _TermsAcceptancePageState();
}

class _TermsAcceptancePageState extends State<TermsAcceptancePage> {
  late String _language;
  bool _checked = false;
  bool _saving = false;

  static const _copy = <String, Map<String, String>>{
    'en': {
      'title': 'Welcome to SokoLink',
      'subtitle': 'Please read and accept these terms before using the marketplace.',
      'warningTitle': 'Important payment safety warning',
      'warning': 'Never send money to a seller or buyer outside the official payment instructions shown inside SokoLink. Do not trust requests to pay a personal number or bank account shared in chat, by phone, or on social media. Check the recipient and amount carefully before paying.',
      'accuracyTitle': 'Your information must be true',
      'accuracy': 'You must provide accurate and current account, contact, location, product, price and order information. Keep your details updated. Do not impersonate another person or publish misleading descriptions, fake photos or false prices.',
      'marketTitle': 'Honest and lawful use',
      'market': 'Only list items you are legally allowed to sell. Do not post stolen, counterfeit, prohibited or illegal goods, or use SokoLink for fraud, harassment, threats or misleading activity. Treat other users respectfully.',
      'transactionsTitle': 'Understand transactions',
      'transactions': 'Check an item, seller, price, delivery terms and payment details before making a decision. Keep order discussions and evidence in the app where possible. SokoLink does not currently provide escrow or guarantee a private transfer, an item’s condition, or another user’s performance.',
      'reportsTitle': 'Safety and account action',
      'reports': 'Report suspicious listings, users or payment requests through the app. SokoLink may restrict or suspend accounts and remove content that violates these rules or applicable law.',
      'privacyTitle': 'Your account and data',
      'privacy': 'Use your own account and protect your sign-in details. Information you submit may be used to operate the marketplace, support orders, prevent abuse and contact you about your account, as described in the Privacy Policy.',
      'agree': 'I have read and agree to the SokoLink Terms of Use and acknowledge the payment safety warning.',
      'accept': 'Agree and continue',
      'exit': 'Decline and exit',
      'required': 'Please tick the agreement box to continue.',
      'saving': 'Saving…',
    },
    'sw': {
      'title': 'Karibu SokoLink',
      'subtitle': 'Tafadhali soma na ukubali masharti haya kabla ya kutumia soko.',
      'warningTitle': 'Tahadhari muhimu kuhusu malipo',
      'warning': 'Usitume pesa kwa mnunuzi au muuzaji nje ya maelekezo rasmi ya malipo yanayoonyeshwa ndani ya SokoLink. Usikubali ombi la kutuma pesa kwenye namba binafsi au akaunti ya benki iliyotumwa kwenye gumzo, simu au mitandao ya kijamii. Hakiki mpokeaji na kiasi kabla ya kulipa.',
      'accuracyTitle': 'Taarifa zako lazima ziwe sahihi',
      'accuracy': 'Weka taarifa sahihi na za sasa za akaunti, mawasiliano, eneo, bidhaa, bei na oda. Sasisha taarifa zako zinapobadilika. Usijifanye mtu mwingine wala kuweka maelezo, picha au bei za kupotosha.',
      'marketTitle': 'Matumizi ya haki na halali',
      'market': 'Tangazo bidhaa unazoruhusiwa kisheria kuuza pekee. Usitangaze bidhaa zilizoibwa, bandia, zilizopigwa marufuku au haramu. Usitumie SokoLink kwa ulaghai, vitisho, usumbufu au kupotosha wengine. Waheshimu watumiaji wengine.',
      'transactionsTitle': 'Elewa miamala',
      'transactions': 'Kagua bidhaa, muuzaji, bei, usafirishaji na maelezo ya malipo kabla ya kuamua. Hifadhi mawasiliano na ushahidi wa oda ndani ya programu inapowezekana. Kwa sasa SokoLink haitoi huduma ya escrow wala dhamana ya malipo ya moja kwa moja, hali ya bidhaa au utendaji wa mtumiaji mwingine.',
      'reportsTitle': 'Usalama na hatua za akaunti',
      'reports': 'Ripoti matangazo, watumiaji au maombi ya malipo yanayotiliwa shaka kupitia programu. SokoLink inaweza kuzuia akaunti au kuondoa maudhui yanayokiuka masharti haya au sheria.',
      'privacyTitle': 'Akaunti na data zako',
      'privacy': 'Tumia akaunti yako mwenyewe na linda taarifa zako za kuingia. Taarifa unazowasilisha zinaweza kutumika kuendesha soko, kusaidia oda, kuzuia matumizi mabaya na kuwasiliana nawe kuhusu akaunti yako, kama ilivyoelezwa kwenye Sera ya Faragha.',
      'agree': 'Nimesoma na kukubali Masharti ya Matumizi ya SokoLink na nimetambua tahadhari ya usalama wa malipo.',
      'accept': 'Kubali na endelea',
      'exit': 'Kataa na utoke',
      'required': 'Tafadhali weka alama kwenye kisanduku cha makubaliano ili kuendelea.',
      'saving': 'Inahifadhi…',
    },
    'fr': {
      'title': 'Bienvenue sur SokoLink',
      'subtitle': 'Veuillez lire et accepter ces conditions avant d’utiliser la marketplace.',
      'warningTitle': 'Avertissement important concernant les paiements',
      'warning': 'N’envoyez jamais d’argent à un vendeur ou à un acheteur en dehors des instructions de paiement officielles affichées dans SokoLink. Méfiez-vous des demandes de paiement vers un numéro personnel ou un compte bancaire communiqués dans une discussion, par téléphone ou sur les réseaux sociaux. Vérifiez soigneusement le bénéficiaire et le montant.',
      'accuracyTitle': 'Vos informations doivent être exactes',
      'accuracy': 'Vous devez fournir des informations exactes et à jour concernant votre compte, vos coordonnées, votre emplacement, vos produits, vos prix et vos commandes. Mettez-les à jour si nécessaire. N’usurpez pas l’identité d’autrui et ne publiez pas de descriptions, photos ou prix trompeurs.',
      'marketTitle': 'Utilisation honnête et légale',
      'market': 'Ne publiez que des articles que vous êtes légalement autorisé à vendre. Les biens volés, contrefaits, interdits ou illégaux, ainsi que la fraude, les menaces et le harcèlement sont interdits. Respectez les autres utilisateurs.',
      'transactionsTitle': 'Comprendre les transactions',
      'transactions': 'Vérifiez l’article, le vendeur, le prix, la livraison et les détails du paiement avant toute décision. Conservez si possible les échanges et preuves de commande dans l’application. SokoLink ne fournit actuellement ni séquestre ni garantie concernant un transfert privé, l’état d’un article ou le comportement d’un autre utilisateur.',
      'reportsTitle': 'Sécurité et mesures sur les comptes',
      'reports': 'Signalez dans l’application les annonces, utilisateurs ou demandes de paiement suspects. SokoLink peut limiter ou suspendre des comptes et supprimer les contenus contraires à ces règles ou à la loi applicable.',
      'privacyTitle': 'Votre compte et vos données',
      'privacy': 'Utilisez votre propre compte et protégez vos identifiants. Les informations fournies peuvent servir au fonctionnement de la marketplace, au suivi des commandes, à la prévention des abus et aux communications concernant votre compte, conformément à la Politique de confidentialité.',
      'agree': 'J’ai lu et j’accepte les Conditions d’utilisation de SokoLink et reconnais l’avertissement de sécurité relatif aux paiements.',
      'accept': 'Accepter et continuer',
      'exit': 'Refuser et quitter',
      'required': 'Veuillez cocher la case d’accord pour continuer.',
      'saving': 'Enregistrement…',
    },
    'ar': {
      'title': 'مرحباً بك في SokoLink',
      'subtitle': 'يرجى قراءة الشروط التالية والموافقة عليها قبل استخدام السوق.',
      'warningTitle': 'تحذير مهم بخصوص تحويل الأموال',
      'warning': 'لا تحوّل أموالاً إلى بائع أو مشترٍ خارج تعليمات الدفع الرسمية المعروضة داخل SokoLink. لا تثق في طلب تحويل الأموال إلى رقم هاتف أو حساب بنكي شخصي يُرسل إليك عبر المحادثة أو الهاتف أو وسائل التواصل الاجتماعي. تحقّق جيداً من اسم المستلم والمبلغ قبل الدفع.',
      'accuracyTitle': 'يجب أن تكون بياناتك صحيحة',
      'accuracy': 'يجب إدخال بيانات صحيحة ومحدّثة للحساب ووسائل الاتصال والموقع والمنتجات والأسعار والطلبات. حدّث بياناتك عند تغييرها. يُمنع انتحال شخصية الغير أو نشر أوصاف أو صور أو أسعار مضللة.',
      'marketTitle': 'الاستخدام النزيه والقانوني',
      'market': 'اعرض فقط المنتجات التي يسمح لك القانون ببيعها. يُمنع عرض المسروقات أو المنتجات المقلدة أو المحظورة أو غير القانونية، كما يُمنع الاحتيال والتهديد والتحرش وتضليل المستخدمين. تعامل باحترام مع الآخرين.',
      'transactionsTitle': 'افهم معاملاتك قبل إتمامها',
      'transactions': 'تحقّق من المنتج والبائع والسعر وشروط التوصيل وبيانات الدفع قبل اتخاذ القرار. احتفظ بالمحادثات وإثباتات الطلب داخل التطبيق قدر الإمكان. لا تقدم SokoLink حالياً خدمة ضمان أو وسيطاً لحفظ الأموال، ولا تضمن التحويلات الخاصة أو حالة المنتج أو التزام المستخدم الآخر.',
      'reportsTitle': 'السلامة وإجراءات الحساب',
      'reports': 'أبلغ من خلال التطبيق عن الإعلانات أو المستخدمين أو طلبات الدفع المشبوهة. يجوز لـ SokoLink تقييد الحسابات أو إيقافها وإزالة المحتوى المخالف لهذه القواعد أو للقانون المعمول به.',
      'privacyTitle': 'حسابك وبياناتك',
      'privacy': 'استخدم حسابك الشخصي واحمِ بيانات تسجيل الدخول. قد تُستخدم المعلومات التي تقدمها لتشغيل السوق ومتابعة الطلبات ومنع إساءة الاستخدام والتواصل معك بشأن حسابك، وفقاً لسياسة الخصوصية.',
      'agree': 'قرأت شروط استخدام SokoLink وأوافق عليها، وأقرّ بأنني فهمت تحذير سلامة تحويل الأموال.',
      'accept': 'أوافق وأتابع',
      'exit': 'أرفض وأخرج',
      'required': 'يرجى تحديد مربع الموافقة للمتابعة.',
      'saving': 'جارٍ الحفظ…',
    },
  };

  @override
  void initState() {
    super.initState();
    final systemLanguage = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    _language = _copy.containsKey(systemLanguage) ? systemLanguage : 'en';
  }

  String _t(String key) => _copy[_language]![key]!;

  Future<void> _accept() async {
    if (!_checked || _saving) return;
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('sokolink_terms_accepted_v1', true);
      await prefs.setString('sokolink_terms_accepted_at', DateTime.now().toUtc().toIso8601String());
      if (mounted) widget.onAccepted();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your agreement. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _language == 'ar';
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFE8EBDD),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Row(
                  children: [
                    const Icon(Icons.shield_moon_rounded, color: Color(0xFF0B5D1E), size: 30),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_t('title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF102544)))),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(_t('subtitle'), style: const TextStyle(color: Color(0xFF42536A))),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                children: [
                  for (final item in const [('en', 'English'), ('sw', 'Kiswahili'), ('fr', 'Français'), ('ar', 'العربية')])
                    ChoiceChip(
                      label: Text(item.$2),
                      selected: _language == item.$1,
                      onSelected: (_) => setState(() => _language = item.$1),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  children: [
                    _section(_t('warningTitle'), _t('warning'), warning: true),
                    _section(_t('accuracyTitle'), _t('accuracy')),
                    _section(_t('marketTitle'), _t('market')),
                    _section(_t('transactionsTitle'), _t('transactions')),
                    _section(_t('reportsTitle'), _t('reports')),
                    _section(_t('privacyTitle'), _t('privacy')),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x16000000), blurRadius: 12, offset: Offset(0, -3))]),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheckboxListTile(
                      value: _checked,
                      onChanged: (value) => setState(() => _checked = value ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      title: Text(_t('agree'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _checked && !_saving ? _accept : null,
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0B5D1E), padding: const EdgeInsets.symmetric(vertical: 15)),
                        child: Text(_saving ? _t('saving') : _t('accept'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : () => SystemNavigator.pop(),
                      child: Text(_t('exit'), style: const TextStyle(color: Color(0xFF8B2635))),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, String body, {bool warning = false}) => Card(
    color: warning ? const Color(0xFFFFF2D7) : Colors.white,
    elevation: 1,
    margin: const EdgeInsets.only(bottom: 9),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: warning ? const Color(0xFF8A3B00) : const Color(0xFF102544))),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(height: 1.45, color: Color(0xFF29384A))),
        ],
      ),
    ),
  );
}
