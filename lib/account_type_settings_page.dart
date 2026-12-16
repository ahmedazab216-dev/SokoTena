import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_types.dart';

class AccountTypeSettingsPage extends StatefulWidget {
  const AccountTypeSettingsPage({super.key, required this.languageCode});

  final String languageCode;

  @override
  State<AccountTypeSettingsPage> createState() => _AccountTypeSettingsPageState();
}

class _AccountTypeSettingsPageState extends State<AccountTypeSettingsPage> {
  late Future<SokoAccountType> _accountTypeFuture;
  SokoAccountType? _selected;
  bool _saving = false;

  bool get _isArabic => widget.languageCode == 'ar';

  String _copy(String en, String sw, String fr, String ar) => switch (widget.languageCode) {
    'sw' => sw,
    'fr' => fr,
    'ar' => ar,
    _ => en,
  };

  @override
  void initState() {
    super.initState();
    _accountTypeFuture = _loadAccountType();
  }

  Future<SokoAccountType> _loadAccountType() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw StateError('Sign in to manage your account type.');
    final row = await Supabase.instance.client
        .from('profiles')
        .select('account_type')
        .eq('id', user.id)
        .single();
    final value = SokoAccountTypeValues.fromStorageValue(row['account_type']?.toString());
    final type = value ?? SokoAccountType.individual;
    _selected = type;
    return type;
  }

  Future<void> _save() async {
    final selected = _selected;
    if (selected == null || _saving) return;
    setState(() => _saving = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw StateError('Sign in to manage your account type.');
      final saved = await Supabase.instance.client
          .from('profiles')
          .update({'account_type': selected.storageValue})
          .eq('id', user.id)
          .select('account_type')
          .maybeSingle();
      if (saved == null || saved['account_type'] != selected.storageValue) {
        throw StateError('The account type was not saved.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_copy('Account type saved.', 'Aina ya akaunti imehifadhiwa.', 'Type de compte enregistré.', 'تم حفظ نوع الحساب.')),
      ));
      setState(() => _accountTypeFuture = Future.value(selected));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_copy('Could not save the account type. Please try again.', 'Aina ya akaunti haikuweza kuhifadhiwa. Jaribu tena.', 'Impossible d’enregistrer le type de compte. Réessayez.', 'تعذر حفظ نوع الحساب. حاول مرة أخرى.')),
      ));
      debugPrint('SokoLink account type settings save failed: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_copy('Account type', 'Aina ya akaunti', 'Type de compte', 'نوع الحساب')),
        ),
        body: FutureBuilder<SokoAccountType>(
          future: _accountTypeFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _copy(
                      'Could not load your account type. Make sure the account-type update is enabled, then try again.',
                      'Aina ya akaunti haikuweza kupakiwa. Hakikisha sasisho limewashwa, kisha ujaribu tena.',
                      'Impossible de charger votre type de compte. Vérifiez que la mise à jour est activée, puis réessayez.',
                      'تعذر تحميل نوع الحساب. تأكد من تفعيل تحديث الحساب ثم أعد المحاولة.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final selected = _selected ?? snapshot.data ?? SokoAccountType.individual;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  _copy(
                    'You can change your marketplace account type at any time.',
                    'Unaweza kubadilisha aina ya akaunti yako wakati wowote.',
                    'Vous pouvez modifier votre type de compte à tout moment.',
                    'يمكنك تغيير نوع حسابك في أي وقت.',
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                AccountTypeSelector(
                  value: selected,
                  languageCode: widget.languageCode,
                  onChanged: (value) {
                    if (!_saving) setState(() => _selected = value);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving || selected == snapshot.data ? null : _save,
                  child: Text(_saving
                      ? _copy('Saving...', 'Inahifadhi...', 'Enregistrement...', 'جارٍ الحفظ...')
                      : _copy('Save changes', 'Hifadhi mabadiliko', 'Enregistrer', 'حفظ التغيير')),
                ),
                const SizedBox(height: 12),
                Text(
                  _copy(
                    'Changing your account type does not grant seller or admin permissions. Seller approval remains a separate process.',
                    'Kubadilisha aina ya akaunti hakukupi ruhusa ya kuuza au kusimamia moja kwa moja. Uidhinishaji wa muuzaji ni mchakato tofauti.',
                    'Changer de type de compte ne donne pas automatiquement les droits de vente ou d’administration. L’approbation vendeur reste séparée.',
                    'تغيير نوع الحساب لا يمنح صلاحية البيع أو صلاحيات الإدارة تلقائياً. طلب اعتماد البائع منفصل.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
