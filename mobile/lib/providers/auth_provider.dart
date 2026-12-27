import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_service.dart';

const String _googleClientId =
    '461901972919-ksel87duptinf6ojk8g1sdmtfm75ggdl.apps.googleusercontent.com';

class TwoFactorRequiredException implements Exception {
  final String userId;
  const TwoFactorRequiredException(this.userId);

  @override
  String toString() => 'Two-factor authentication required';
}

class AuthProvider extends ChangeNotifier {
  UserModel? _user;
  String? _token;
  bool _loading = false;

  UserModel? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  bool get loading => _loading;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    if (_token != null && _token!.isNotEmpty) {
      await fetchProfile();
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    _loading = true;
    notifyListeners();
    try {
      final data = await ApiService.post('/users/login', {
        'email': email.trim(),
        'password': password,
      }, auth: false);

      if (data['twoFactorRequired'] == true && data['userId'] != null) {
        throw TwoFactorRequiredException(data['userId'].toString());
      }

      _token = data['token']?.toString();
      if (_token != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
      }
      _user = UserModel.fromJson(data);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> register(String fullName, String email, String password) async {
    _loading = true;
    notifyListeners();
    try {
      final data = await ApiService.post('/users/register', {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
      }, auth: false);

      _token = data['token']?.toString();
      if (_token != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
      }
      _user = UserModel.fromJson(data);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<bool> loginWithGoogle() async {
    _loading = true;
    notifyListeners();
    try {
      final googleSignIn = GoogleSignIn(
        scopes: ['email', 'profile'],
        clientId: kIsWeb ? _googleClientId : null,
        serverClientId: kIsWeb ? null : _googleClientId,
      );
      final account = await googleSignIn.signIn();
      if (account == null) {
        return false; // User cancelled
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) && (accessToken == null || accessToken.isEmpty)) {
        throw Exception('Google Sign-In did not return a valid token.');
      }

      final data = await ApiService.post('/users/google', {
        if (idToken != null && idToken.isNotEmpty) 'credential': idToken,
        if (accessToken != null && accessToken.isNotEmpty) 'accessToken': accessToken,
      }, auth: false);

      if (data['twoFactorRequired'] == true && data['userId'] != null) {
        throw TwoFactorRequiredException(data['userId'].toString());
      }

      _token = data['token']?.toString();
      if (_token != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
      }
      _user = UserModel.fromJson(data);
      return true;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> verify2FA(String userId, String code) async {
    _loading = true;
    notifyListeners();
    try {
      final data = await ApiService.post('/users/verify-2fa', {
        'userId': userId,
        'token': code.trim(),
      }, auth: false);

      _token = data['token']?.toString();
      if (_token != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
      }
      _user = UserModel.fromJson(data);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> fetchProfile() async {
    try {
      final data = await ApiService.get('/users/profile');
      if (data is Map<String, dynamic>) {
        _user = UserModel.fromJson(data);
        notifyListeners();
      }
    } catch (_) {
      await logout();
    }
  }

  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? address,
    String? telegram,
    String? image,
  }) async {
    _loading = true;
    notifyListeners();
    try {
      final payload = <String, dynamic>{};
      if (fullName != null) payload['name'] = fullName.trim();
      if (phone != null) payload['phone'] = phone.trim();
      if (address != null) payload['address'] = address.trim();
      if (telegram != null) payload['telegram'] = telegram.trim();
      if (image != null) payload['image'] = image.trim();
      final data = await ApiService.put('/users/profile', payload);
      if (data is Map<String, dynamic>) {
        _user = UserModel.fromJson(data);
      }
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<String> uploadAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    final data = await ApiService.uploadBytes(
      '/upload',
      fieldName: 'images',
      bytes: bytes,
      filename: filename,
    );
    String url = '';
    if (data is Map && data['urls'] is List && (data['urls'] as List).isNotEmpty) {
      url = data['urls'][0].toString();
    }
    if (url.isEmpty) {
      throw ApiException('Upload did not return an image URL.', 500);
    }
    await updateProfile(image: url);
    return url;
  }

  Future<void> logout() async {
    if (_token != null && _token!.isNotEmpty) {
      try {
        await ApiService.post('/users/logout', {});
      } catch (_) {}
    }
    _user = null;
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    notifyListeners();
  }
}
