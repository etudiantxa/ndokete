import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/web_safe_storage.dart';
import '../../../../core/storage/hive_service.dart';

class AuthRemoteDatasource {
  final ApiClient _client;
  final _storage = WebSafeStorage();

  AuthRemoteDatasource(this._client);

  Future<Map<String, dynamic>> login(String identifier, String password) async {
    try {
      final response = await _client.post('/auth/login', data: {
        'identifier': identifier,
        'password': password,
      });
      
      // DEBUG: Afficher la réponse complète dans la console web (uniquement en mode Debug)
      if (kIsWeb && kDebugMode) {
        print('=== LOGIN RESPONSE ===');
        print('Status: ${response.statusCode}');
        print('=====================');
      }
      
      final data = response.data as Map<String, dynamic>;
      
      // Vérifier la structure de la réponse
      if (data['success'] != true) {
        throw Exception('Réponse API invalide: ${data['message']}');
      }
      
      final responseData = data['data'];
      if (responseData == null || responseData['accessToken'] == null) {
        throw Exception('Tokens manquants dans la réponse');
      }
      
      // Stocker les tokens de manière sécurisée
      await _saveTokens(
        responseData['accessToken'] as String,
        responseData['refreshToken'] as String,
      );
      return (responseData['user'] as Map<String, dynamic>?) ?? {};
    } catch (e) {
      if (kIsWeb && kDebugMode) {
        print('=== LOGIN ERROR ===');
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String phone,
    required String password,
    required String role,
    String? firstName,
    String? lastName,
    String? address,
    String? businessName,
    String? specialty,
    String? quarter,
  }) async {
    final response = await _client.post('/auth/register', data: {
      'email': email,
      'phone': phone,
      'password': password,
      'role': role,
      if (firstName != null) 'firstName': firstName,
      if (lastName != null) 'lastName': lastName,
      if (address != null) 'address': address,
      if (businessName != null) 'businessName': businessName,
      if (specialty != null) 'specialty': specialty,
      if (quarter != null) 'quarter': quarter,
    });
    final data = response.data as Map<String, dynamic>;
    await _saveTokens(
      data['data']['accessToken'] as String,
      data['data']['refreshToken'] as String,
    );
    return (data['data']['user'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _client.get('/users/me');
    final rawData = (response.data as Map)['data'];
    return rawData is Map ? Map<String, dynamic>.from(rawData) : <String, dynamic>{};
  }

  Future<void> logout() async {
    final refreshToken = await _storage.read(key: 'refresh_token');
    try {
      await _client.post('/auth/logout', data: {'refreshToken': refreshToken});
    } catch (_) {}
    await _storage.deleteAll();
    try {
      if (Hive.isBoxOpen(HiveService.userBox)) await Hive.box(HiveService.userBox).clear();
      if (Hive.isBoxOpen(HiveService.ordersBox)) await Hive.box(HiveService.ordersBox).clear();
      if (Hive.isBoxOpen(HiveService.customersBox)) await Hive.box(HiveService.customersBox).clear();
      if (Hive.isBoxOpen(HiveService.stockBox)) await Hive.box(HiveService.stockBox).clear();
      if (Hive.isBoxOpen(HiveService.transactionsBox)) await Hive.box(HiveService.transactionsBox).clear();
    } catch (_) {}
  }

  Future<bool> isLoggedIn() async {
    try {
      final token = await _storage.read(key: 'access_token').timeout(
        const Duration(seconds: 2),
        onTimeout: () => null,
      );
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _saveTokens(String accessToken, String refreshToken) async {
    await _storage.write(key: 'access_token', value: accessToken);
    await _storage.write(key: 'refresh_token', value: refreshToken);
  }
}
