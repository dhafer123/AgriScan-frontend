import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiService {
  // Auto-select base URL depending on platform. On Android emulators
  // `10.0.2.2` maps to the host machine's localhost.
  static String get baseUrl {
    if (kIsWeb) return 'http://127.0.0.1:8000/api';
    try {
      if (Platform.isAndroid) return 'http://10.0.2.2:8000/api';
    } catch (_) {
      // Platform may not be available in some environments; fall back below
    }
    return 'http://127.0.0.1:8000/api';
  }
  final storage = const FlutterSecureStorage();

  // Signup - Step 1
  Future<Map<String, dynamic>> signup({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/signup/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'full_name': fullName,
        'email': email,
        'password': password,
        'confirm_password': confirmPassword,
      }),
    );

    return _handleJsonResponse(response, fallbackMessage: 'Signup failed');
  }

  // Verify OTP - Step 2
  Future<Map<String, dynamic>> verifyOTP({
    required String email,
    required String otp,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/verify-otp/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'otp': otp}),
    );

    final data = _handleJsonResponse(response, fallbackMessage: 'OTP verification failed');
    await storage.write(key: 'access_token', value: data['access']);
    await storage.write(key: 'refresh_token', value: data['refresh']);
    return data;
  }

  // Resend OTP
  Future<Map<String, dynamic>> resendOTP(String email) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/resend-otp/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    return _handleJsonResponse(response, fallbackMessage: 'Failed to resend OTP');
  }

  // Login
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    final data = _handleJsonResponse(response, fallbackMessage: 'Login failed');
    await storage.write(key: 'access_token', value: data['access']);
    await storage.write(key: 'refresh_token', value: data['refresh']);
    return data;
  }

  // Get stored access token
  Future<String?> getAccessToken() async {
    return await storage.read(key: 'access_token');
  }

  // Logout
  Future<void> logout() async {
    await storage.delete(key: 'access_token');
    await storage.delete(key: 'refresh_token');
  }

  // Make authenticated requests
  Future<http.Response> getWithAuth(String endpoint) async {
    final token = await getAccessToken();
    return await http.get(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );
  }

  Future<http.Response> postWithAuth(String endpoint, Map<String, dynamic> body) async {
    final token = await getAccessToken();
    return await http.post(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
  }

  // Helper to decode JSON responses and provide clearer errors when the
  // server returns non-JSON (for example an HTML error page). Returns the
  // decoded JSON map on success, otherwise throws an Exception with useful
  // information including status code and raw body.
  Map<String, dynamic> _handleJsonResponse(http.Response response, {String? fallbackMessage}) {
    // Accept any 2xx as success
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) return decoded;
        // If the API returns a list or other, wrap it
        return {'data': decoded};
      } catch (e) {
        throw Exception('Failed to parse JSON response (status ${response.statusCode}): ${e.toString()}\nBody: ${response.body}');
      }
    }

    // Non-2xx: try to parse JSON error payload, otherwise include raw body
    try {
      final err = jsonDecode(response.body);
      if (err is Map<String, dynamic>) {
        // Prefer common fields
        if (err.containsKey('error')) throw Exception(err['error'].toString());
        if (err.containsKey('detail')) throw Exception(err['detail'].toString());
        return err;
      }
      throw Exception('$fallbackMessage (status ${response.statusCode}): $err');
    } catch (_) {
      // Response isn't JSON (often HTML). Return a helpful error.
      final snippet = response.body.length > 500 ? response.body.substring(0, 500) + '...' : response.body;
      throw Exception('${fallbackMessage ?? 'Request failed'} (status ${response.statusCode}).\nResponse body (truncated):\n$snippet');
    }
  }
}
