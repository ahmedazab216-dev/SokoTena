import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

class ListingPendingModerationException implements Exception {
  ListingPendingModerationException(this.productId, this.reason);
  final String productId;
  final String reason;

  @override
  String toString() =>
      'Your listing was saved securely but is not visible yet. It is awaiting SokoLink safety review. You do not need to submit it again. Reference: $productId. $reason';
}

class SokoTenaBackend {
  SokoTenaBackend._();
  static final instance = SokoTenaBackend._();
  SupabaseClient get _client => Supabase.instance.client;
  User? get currentUser => _client.auth.currentUser;
  bool get isSignedIn => currentUser != null;

  Future<List<Map<String, dynamic>>> fetchActiveProducts() async {
    final rows = await _client.from('products').select().eq('is_active', true).order('created_at', ascending: false).range(0, 39);
    return List<Map<String, dynamic>>.from(rows);
  }
  Future<String> uploadProductPhoto(File file) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before uploading a product photo.');
    final profile = await _client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    final isOwner = (profile?['role'] ?? '').toString() == 'owner';
    final extension = file.path.contains('.') ? file.path.split('.').last.toLowerCase() : 'jpg';
    final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';

    // The trusted owner can publish immediately. Every other account uploads
    // into the private staging bucket until server-side moderation approves it.
    if (isOwner) {
      await _client.storage.from('sokotena-products').upload(path, file);
      return _client.storage.from('sokotena-products').getPublicUrl(path);
    }

    final prepared = await _client.functions.invoke(
      'sokolink-listing-media',
      body: {'mode': 'prepare'},
    );
    if (prepared.status < 200 || prepared.status >= 300) {
      throw StateError('Private listing photo storage is unavailable. Please try again later.');
    }
    await _client.storage.from('sokotena-product-staging').upload(path, file);
    return 'sokolink-staging://$path';
  }
  Future<String> addProduct({
    required String name,
    required String category,
    required String description,
    required int priceTzs,
    required String location,
    required String emoji,
    required String imageUrl,
    String videoUrl = '',
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Sign in before adding a product.');
    if (imageUrl.trim().isEmpty) {
      throw ArgumentError('At least one listing photo is required.');
    }
    final row = await _client.from('products').insert({
      'seller_id': user.id,
      'name': name.trim(),
      'category': category,
      'description': description.trim(),
      'price_tzs': priceTzs,
      'price_amount': priceTzs,
      'location': location.trim(),
      'emoji': emoji,
      'image_url': imageUrl,
      'image_urls': [imageUrl],
      'video_url': videoUrl.trim().isEmpty ? null : videoUrl.trim(),
      'is_active': false,
    }).select('id').single();
    final productId = row['id'].toString();
    // Resolve the role from the protected profile row; never trust a client flag.
    final profile = await _client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    if ((profile?['role'] ?? '').toString() == 'owner') {
      // The owner can publish directly without depending on OpenAI credits.
      // The database trigger independently verifies the same owner role.
      await _client.from('products').update({
        'moderation_status': 'approved',
        'moderation_reason': null,
        'moderation_reviewed_at': DateTime.now().toUtc().toIso8601String(),
        'is_active': true,
      }).eq('id', productId);
      return productId;
    }
    try {
      final moderation = await _client.functions.invoke('sokolink-marketplace-ai', body: {
        'mode': 'listing_moderate',
        'product_id': productId,
        'language': 'en',
      });
      final result = moderation.data is Map
          ? Map<String, dynamic>.from(moderation.data as Map)
          : <String, dynamic>{};
      final status = (result['moderation_status'] ?? '').toString();
      final reason = (result['reason'] ?? result['error'] ?? '').toString();
      if (result['approved'] == true && status == 'approved') return productId;
      if (status == 'rejected') {
        throw StateError('The listing was not approved: ${reason.isEmpty ? 'It does not meet marketplace rules.' : reason}');
      }
      throw ListingPendingModerationException(
        productId,
        reason.isEmpty ? 'A moderator will review it before it appears to buyers.' : reason,
      );
    } on FunctionException catch (error) {
      // The product row was already inserted with moderation_status=pending and
      // is_active=false. A transient AI outage must never look like a failed
      // insert or invite the seller to submit a duplicate listing.
      if (error.status >= 500) {
        throw ListingPendingModerationException(
          productId,
          'Automatic review is temporarily unavailable. Your listing remains hidden until review completes.',
        );
      }
      rethrow;
    }
  }
  Future<String> placeOrder({
    required String customerName,
    required String customerPhone,
    required String deliveryAddress,
    required List<Map<String, dynamic>> items,
    required String paymentMethod,
    required String paymentReference,
  }) async {
    if (!isSignedIn) throw StateError('Sign in before placing an online order.');
    const allowedMethods = {'nmb_bank', 'vodacom_lipa', 'mixx_by_yas'};
    if (!allowedMethods.contains(paymentMethod)) {
      throw ArgumentError.value(paymentMethod, 'paymentMethod', 'Unsupported payment method.');
    }
    final reference = paymentReference.trim();
    if (reference.isEmpty || reference.length > 160) {
      throw ArgumentError.value(paymentReference, 'paymentReference', 'Enter a valid payment transaction reference.');
    }
    final result = await _client.rpc('place_marketplace_order', params: {
      'p_customer_name': customerName.trim(),
      'p_customer_phone': customerPhone.trim(),
      'p_delivery_address': deliveryAddress.trim(),
      'p_items': items,
      'p_payment_method': paymentMethod,
      'p_payment_reference': reference,
    });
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
