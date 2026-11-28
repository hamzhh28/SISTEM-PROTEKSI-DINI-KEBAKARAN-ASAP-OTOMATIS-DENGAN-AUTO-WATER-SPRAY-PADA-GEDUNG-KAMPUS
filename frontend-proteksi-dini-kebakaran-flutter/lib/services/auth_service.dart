import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'api_service.dart';

class AuthService {
  static SupabaseClient get _supabase =>
      Supabase.instance.client;

  static Session? get currentSession =>
      _supabase.auth.currentSession;

  static String? get currentUserId =>
      currentSession?.user.id;

  static String? get accessToken =>
      currentSession?.accessToken;

  static UserRole _parseRole(
      String? value,
      ) {
    switch ((value ?? '')
        .trim()
        .toLowerCase()) {
      case 'administrator':
      case 'admin':
        return UserRole.admin;

      case 'laboran':
      case 'laboran/penanggung jawab':
        return UserRole.laboran;

      default:
        throw Exception(
          'Hak akses akun tidak dikenali.',
        );
    }
  }

  static String _roleToApi(
      UserRole role,
      ) {
    return role == UserRole.admin
        ? 'administrator'
        : 'laboran';
  }

  static ManagedUser _managedUserFromJson(
      Map<String, dynamic> json,
      ) {
    return ManagedUser(
      id:
      (json['user_id'] ??
          json['id'] ??
          '')
          .toString(),

      name:
      (json['name'] ?? '-')
          .toString(),

      email:
      (json['email'] ?? '-')
          .toString(),

      role:
      _parseRole(
        json['role']?.toString(),
      ),

      active:
      json['active'] is bool
          ? json['active'] as bool
          : true,
    );
  }

  static Map<String, String>
  _authorizedHeaders() {
    final token = accessToken;

    if (token == null ||
        token.isEmpty) {
      throw Exception(
        'Sesi login tidak tersedia. Silakan login kembali.',
      );
    }

    return {
      'Authorization':
      'Bearer $token',
      'Content-Type':
      'application/json',
    };
  }

  static String _errorMessage(
      http.Response response,
      String fallback,
      ) {
    try {
      final body =
      jsonDecode(response.body);

      if (body is Map<String, dynamic> &&
          body['message'] != null) {
        return body['message']
            .toString();
      }
    } catch (_) {}

    return fallback;
  }

  static Future<ManagedUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      // Penting:
      // lakukan discovery ulang ketika pengguna login.
      // Jadi jika discovery saat startup gagal,
      // aplikasi masih dapat menemukan backend di sini.
      await ApiService.ensureBaseUrl(
        forceDiscovery: true,
      );

      await _supabase.auth
          .signInWithPassword(
        email: email.trim(),
        password: password,
      );

      return await fetchMyProfile();
    } on AuthException catch (e) {
      throw Exception(e.message);
    }
  }

  static Future<void> signOut() =>
      _supabase.auth.signOut();

  static Future<ManagedUser>
  fetchMyProfile() async {
    final apiBaseUrl =
    await ApiService.ensureBaseUrl();

    final response = await http
        .get(
      Uri.parse(
        '$apiBaseUrl/api/auth/profile',
      ),
      headers:
      _authorizedHeaders(),
    )
        .timeout(
      const Duration(seconds: 5),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(
          response,
          'Profil pengguna tidak dapat dimuat.',
        ),
      );
    }

    return _managedUserFromJson(
      jsonDecode(response.body)
      as Map<String, dynamic>,
    );
  }

  static Future<List<ManagedUser>>
  fetchUsers() async {
    final apiBaseUrl =
    await ApiService.ensureBaseUrl();

    final response = await http
        .get(
      Uri.parse(
        '$apiBaseUrl/api/admin/users',
      ),
      headers:
      _authorizedHeaders(),
    )
        .timeout(
      const Duration(seconds: 6),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(
          response,
          'Daftar pengguna tidak dapat dimuat.',
        ),
      );
    }

    final list =
    jsonDecode(response.body)
    as List<dynamic>;

    return list
        .map(
          (item) =>
          _managedUserFromJson(
            item
            as Map<String, dynamic>,
          ),
    )
        .toList();
  }

  static Future<ManagedUser>
  createUser({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required bool active,
  }) async {
    final apiBaseUrl =
    await ApiService.ensureBaseUrl();

    final response = await http
        .post(
      Uri.parse(
        '$apiBaseUrl/api/admin/users',
      ),
      headers:
      _authorizedHeaders(),
      body: jsonEncode({
        'name': name,
        'email': email,
        'password': password,
        'role': _roleToApi(role),
        'active': active,
      }),
    )
        .timeout(
      const Duration(seconds: 8),
    );

    if (response.statusCode != 201) {
      throw Exception(
        _errorMessage(
          response,
          'Pengguna gagal ditambahkan.',
        ),
      );
    }

    return _managedUserFromJson(
      jsonDecode(response.body)
      as Map<String, dynamic>,
    );
  }

  static Future<ManagedUser>
  updateUser(
      ManagedUser user,
      ) async {
    final apiBaseUrl =
    await ApiService.ensureBaseUrl();

    final response = await http
        .put(
      Uri.parse(
        '$apiBaseUrl/api/admin/users/${user.id}',
      ),
      headers:
      _authorizedHeaders(),
      body: jsonEncode({
        'name': user.name,
        'email': user.email,
        'role':
        _roleToApi(user.role),
        'active': user.active,
      }),
    )
        .timeout(
      const Duration(seconds: 8),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(
          response,
          'Data pengguna gagal diperbarui.',
        ),
      );
    }

    if (user.id == currentUserId) {
      await _supabase.auth
          .refreshSession();
    }

    return _managedUserFromJson(
      jsonDecode(response.body)
      as Map<String, dynamic>,
    );
  }

  static Future<void> deleteUser(
      String id,
      ) async {
    final apiBaseUrl =
    await ApiService.ensureBaseUrl();

    final response = await http
        .delete(
      Uri.parse(
        '$apiBaseUrl/api/admin/users/$id',
      ),
      headers:
      _authorizedHeaders(),
    )
        .timeout(
      const Duration(seconds: 8),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _errorMessage(
          response,
          'Akun gagal dihapus.',
        ),
      );
    }
  }
}