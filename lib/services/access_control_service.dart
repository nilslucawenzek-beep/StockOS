import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/access_context.dart';

class AccessControlService {
  AccessControlService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<AccessContext> loadCurrentAccessContext() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw const AuthException('Kein Benutzer angemeldet.');
    }

    final response = await _client.rpc('my_access_context');

    if (response == null) {
      throw Exception('Die Berechtigungen konnten nicht geladen werden.');
    }

    return AccessContext.fromMap(Map<String, dynamic>.from(response));
  }

  Future<bool> hasPermission(String permission, {String? storeId}) async {
    final response = await _client.rpc(
      'has_permission',
      params: {'requested_permission': permission, 'requested_store': storeId},
    );

    return response == true;
  }
}
