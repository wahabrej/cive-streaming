import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';

class AuthUser {
  const AuthUser({required this.id, required this.email});

  final String id;
  final String email;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(id: json['id'] as String, email: json['email'] as String);
  }
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AuthRepository {
  Future<AuthUser?> restoreSession();
  Future<AuthUser> signIn(String email, String password);
  Future<AuthUser> register(String email, String password);
  Future<void> signOut();
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required ApiClient apiClient,
    required FlutterSecureStorage storage,
  }) : _apiClient = apiClient,
       _storage = storage;

  final ApiClient _apiClient;
  final FlutterSecureStorage _storage;

  @override
  Future<AuthUser?> restoreSession() async {
    final token = await _storage.read(key: ApiClient.tokenKey);
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/auth/me',
      );
      return AuthUser.fromJson(response.data!);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await signOut();
        return null;
      }
      throw _toAuthException(error);
    }
  }

  @override
  Future<AuthUser> signIn(String email, String password) {
    return _authenticate('/auth/login', email, password);
  }

  @override
  Future<AuthUser> register(String email, String password) {
    return _authenticate('/auth/register', email, password);
  }

  Future<AuthUser> _authenticate(
    String path,
    String email,
    String password,
  ) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        path,
        data: {'email': email, 'password': password},
      );
      final data = response.data!;
      await _storage.write(
        key: ApiClient.tokenKey,
        value: data['access_token'] as String,
      );
      return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (error) {
      throw _toAuthException(error);
    }
  }

  AuthException _toAuthException(DioException error) {
    final response = error.response;
    final detail = response?.data is Map<String, dynamic>
        ? (response!.data as Map<String, dynamic>)['detail']
        : null;
    if (detail is String) return AuthException(detail);
    if (detail is List && detail.isNotEmpty) {
      final firstError = detail.first;
      if (firstError is Map<String, dynamic> && firstError['msg'] is String) {
        return AuthException(firstError['msg'] as String);
      }
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.connectionError) {
      return const AuthException(
        'Could not connect to the server. Check your network and API URL.',
      );
    }
    return const AuthException('Something went wrong. Please try again.');
  }

  @override
  Future<void> signOut() => _storage.delete(key: ApiClient.tokenKey);
}
