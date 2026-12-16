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
      final saved = await Supabase.instance.client.rpc(
        'set_my_account_type',
        params: {'p_account_type': selected.storageValue},
      );
      if (saved != selected.storageValue) {
        throw StateError('The account type was not saved.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_isArabic ? 'تم حفظ نوع الحساب.' : 'Account type saved.'),
      ));
      setState(() => _accountTypeFuture = Future.value(selected));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_isArabic
            ? 'تعذر حفظ نوع الحساب. حاول مرة أخرى.'
            : 'Could not save the account type. Please try again.'),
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
          title: Text(_isArabic ? 'نوع الحساب' : 'Account type'),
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
                    _isArabic
                        ? 'تعذر تحميل نوع الحساب. تأكد من تفعيل تحديث الحساب ثم أعد المحاولة.'
                        : 'Could not load your account type. Make sure the account-type update is enabled, then try again.',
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
                  _isArabic
                      ? 'يمكنك تغيير نوع حسابك في أي وقت.'
                      : 'You can change your marketplace account type at any time.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                AccountTypeSelector(
                  value: selected,
                  languageCode: widget.languageCode,
                  onChanged: (value) => setState(() => _selected = value),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _saving || selected == snapshot.data ? null : _save,
                  child: Text(_saving
                      ? (_isArabic ? 'جارٍ الحفظ...' : 'Saving...')
                      : (_isArabic ? 'حفظ التغيير' : 'Save changes')),
                ),
                const SizedBox(height: 12),
                Text(
                  _isArabic
                      ? 'تغيير نوع الحساب لا يمنح صلاحية البيع أو صلاحيات الإدارة تلقائياً. طلب اعتماد البائع منفصل.'
                      : 'Changing your account type does not grant seller or admin permissions. Seller approval remains a separate process.',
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
