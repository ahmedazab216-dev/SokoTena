import 'package:flutter/material.dart';

/// A user's marketplace intent. This is deliberately separate from
/// profiles.role, which remains the server-controlled authorization field.
enum SokoAccountType {
  individual,
  individualSeller,
  shopBusiness,
  wholesaleBuyer,
  wholesaleSeller,
}

extension SokoAccountTypeValues on SokoAccountType {
  String get storageValue => switch (this) {
    SokoAccountType.individual => 'individual',
    SokoAccountType.individualSeller => 'individual_seller',
    SokoAccountType.shopBusiness => 'shop_business',
    SokoAccountType.wholesaleBuyer => 'wholesale_buyer',
    SokoAccountType.wholesaleSeller => 'wholesale_seller',
  };

  static SokoAccountType? fromStorageValue(String? value) {
    for (final type in SokoAccountType.values) {
      if (type.storageValue == value) return type;
    }
    return null;
  }
}

/// Reusable localized selector for registration and account settings.
/// Selecting a seller-oriented type expresses intent only; it never grants
/// seller permissions or changes the authenticated profile role.
class AccountTypeSelector extends StatelessWidget {
  const AccountTypeSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.languageCode = 'en',
  });

  final SokoAccountType value;
  final ValueChanged<SokoAccountType> onChanged;
  final String languageCode;

  static const _copy = <String, Map<SokoAccountType, List<String>>>{
    'en': {
      SokoAccountType.individual: ['Individual', 'Buy for personal use and manage your own items.'],
      SokoAccountType.individualSeller: ['Individual seller', 'Sell personal or second-hand items.'],
      SokoAccountType.shopBusiness: ['Shop / Business', 'Manage a shop, business profile and inventory.'],
      SokoAccountType.wholesaleBuyer: ['Wholesale buyer', 'Find products and suppliers for bulk purchases.'],
      SokoAccountType.wholesaleSeller: ['Wholesale seller', 'Offer products and prices for bulk buyers.'],
    },
    'sw': {
      SokoAccountType.individual: ['Mtu binafsi', 'Nunua kwa matumizi binafsi na simamia bidhaa zako.'],
      SokoAccountType.individualSeller: ['Muuzaji binafsi', 'Uza bidhaa zako binafsi au zilizotumika.'],
      SokoAccountType.shopBusiness: ['Duka / Biashara', 'Simamia duka, wasifu wa biashara na bidhaa.'],
      SokoAccountType.wholesaleBuyer: ['Mnunuzi wa jumla', 'Tafuta bidhaa na wasambazaji wa manunuzi ya jumla.'],
      SokoAccountType.wholesaleSeller: ['Muuzaji wa jumla', 'Toa bidhaa na bei kwa wanunuzi wa jumla.'],
    },
    'fr': {
      SokoAccountType.individual: ['Particulier', 'Achetez pour vous-même et gérez vos articles.'],
      SokoAccountType.individualSeller: ['Vendeur particulier', 'Vendez vos articles personnels ou d’occasion.'],
      SokoAccountType.shopBusiness: ['Boutique / Entreprise', 'Gérez une boutique, un profil et un stock.'],
      SokoAccountType.wholesaleBuyer: ['Acheteur en gros', 'Trouvez des produits et fournisseurs en gros.'],
      SokoAccountType.wholesaleSeller: ['Vendeur en gros', 'Proposez des produits et tarifs de gros.'],
    },
    'ar': {
      SokoAccountType.individual: ['حساب فردي', 'للشراء الشخصي وإدارة أغراضك الخاصة.'],
      SokoAccountType.individualSeller: ['بائع فردي', 'لبيع أغراضك الشخصية أو المستعملة.'],
      SokoAccountType.shopBusiness: ['محل / شركة', 'لإدارة المحل وملف النشاط والمخزون.'],
      SokoAccountType.wholesaleBuyer: ['مشتري جملة', 'للبحث عن المنتجات والموردين والشراء بالجملة.'],
      SokoAccountType.wholesaleSeller: ['تاجر جملة', 'لعرض المنتجات وأسعار البيع بالجملة.'],
    },
  };

  @override
  Widget build(BuildContext context) {
    final language = _copy.containsKey(languageCode) ? languageCode : 'en';
    final labels = _copy[language]!;
    final isArabic = language == 'ar';
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final type in SokoAccountType.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: RadioListTile<SokoAccountType>(
                  value: type,
                  groupValue: value,
                  onChanged: (next) {
                    if (next != null) onChanged(next);
                  },
                  title: Text(labels[type]![0], style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(labels[type]![1]),
                  controlAffinity: isArabic ? ListTileControlAffinity.leading : ListTileControlAffinity.trailing,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            language == 'ar'
                ? 'اختيار نوع الحساب لا يمنح صلاحية البيع تلقائياً. يجب اعتماد صلاحية البائع بشكل منفصل.'
                : language == 'sw'
                    ? 'Kuchagua aina ya akaunti hakukupi ruhusa ya kuuza moja kwa moja. Uidhinishaji wa muuzaji ni tofauti.'
                    : language == 'fr'
                        ? 'Le choix du type de compte ne donne pas automatiquement le droit de vendre. L’accès vendeur doit être approuvé séparément.'
                        : 'Choosing an account type does not grant seller access. Seller permissions must be approved separately.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
