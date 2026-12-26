import 'package:supabase_flutter/supabase_flutter.dart';

/// Short-lived, per-user cache for the profile role used across home and
/// seller/owner screens. Concurrent lookups for the same user share one call.
class ProfileRoleCache {
  ProfileRoleCache._();

  static const Duration _ttl = Duration(seconds: 60);
  static final Map<String, String> _values = <String, String>{};
  static final Map<String, DateTime> _loadedAt = <String, DateTime>{};
  static final Map<String, Future<String>> _pending = <String, Future<String>>{};

  static Future<String> getCurrentRole({bool forceRefresh = false}) async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return 'customer';
    final userId = user.id;
    final now = DateTime.now();

    if (!forceRefresh &&
        _values.containsKey(userId) &&
        _loadedAt[userId] != null &&
        now.difference(_loadedAt[userId]!) < _ttl) {
      return _values[userId]!;
    }
    if (!forceRefresh && _pending[userId] != null) {
      return _pending[userId]!;
    }

    final request = client.from('profiles')
        .select('role')
        .eq('id', userId)
        .maybeSingle()
        .then((profile) => (profile?['role'] ?? 'customer').toString());
    _pending[userId] = request;
    try {
      final role = await request;
      if (client.auth.currentUser?.id == userId) {
        _values[userId] = role;
        _loadedAt[userId] = DateTime.now();
      }
      return role;
    } catch (_) {
      // Do not cache failures: a transient network error must not lock a user
      // into the fallback role for the full cache window.
      _values.remove(userId);
      _loadedAt.remove(userId);
      return 'customer';
    } finally {
      if (identical(_pending[userId], request)) _pending.remove(userId);
    }
  }

  static void invalidate([String? userId]) {
    if (userId == null) {
      _values.clear();
      _loadedAt.clear();
      _pending.clear();
      return;
    }
    _values.remove(userId);
    _loadedAt.remove(userId);
    _pending.remove(userId);
  }
}
