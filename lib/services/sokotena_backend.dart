import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

class SokoTenaBackend {
  SokoTenaBackend._();
  static final instance = SokoTenaBackend._();
  SupabaseClient get _client => Supabase.instance.client;
  User? get currentUser => _client.auth.currentUser;
  bool get isSignedIn => currentUser != null;

  Future<void> requestPhoneCode(String phone) async => _client.auth.signInWithOtp(phone: phone.trim());
  Future<void> verifyPhoneCode({required String phone, required String code}) async {
    await _client.auth.verifyOTP(phone: phone.trim(), token: code.trim(), type: OtpType.sms);
  }
  Future<List<Map<String, dynamic>>> fetchActiveProducts() async {
    final rows = await _client.from('products').select().eq('is_active', true).order('created_at', ascending: false).range(0, 39);
    return List<Map<String, dynamic>>.from(rows);
  }
  Future<String> uploadProductPhoto(File file) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before uploading a product photo.');
    final ext = file.path.contains('.') ? file.path.split('.').last : 'jpg';
    final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('sokotena-products').upload(path, file);
    return _client.storage.from('sokotena-products').getPublicUrl(path);
  }
  Future<String> addProduct({required String name, required String category, required String description, required int priceTzs, required String location, required String emoji, String? imageUrl}) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before adding a product.');
    final row = await _client.from('products').insert({'seller_id': user.id, 'name': name.trim(), 'category': category, 'description': description.trim(), 'price_tzs': priceTzs, 'location': location.trim(), 'emoji': emoji, 'image_url': imageUrl}).select('id').single();
    return row['id'] as String;
  }
  Future<String> placeOrder({required String customerName, required String customerPhone, required String deliveryAddress, required List<Map<String, dynamic>> items}) async {
    if (!isSignedIn) throw StateError('Sign in before placing an online order.');
    final result = await _client.rpc('place_marketplace_order', params: {'p_customer_name': customerName.trim(), 'p_customer_phone': customerPhone.trim(), 'p_delivery_address': deliveryAddress.trim(), 'p_items': items});
    return result.toString();
  }
  Future<String> uploadOrderPhoto(File file) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before attaching order photos.');
    final ext = file.path.contains('.') ? file.path.split('.').last : 'jpg';
    final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('sokotena-order-photos').upload(path, file);
    return path;
  }
}
