import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../models/models.dart';

/// Holds the signed-in user and JWT; drives the router's auth redirects.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this.api) {
    api.onUnauthorized = () {
      if (isSignedIn) signOut(expired: true);
    };
  }

  final ApiClient api;

  static const _tokenKey = 'jwt_token';
  static const _userKey = 'current_user';

  AppUser? _user;
  String? _token;

  /// Set when the session ended because the token expired, so the login
  /// screen can explain why the user was signed out.
  bool sessionExpired = false;

  AppUser? get user => _user;
  bool get isSignedIn => _token != null;

  /// Restore a saved session (no network) and validate it in the background.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    final rawUser = prefs.getString(_userKey);
    if (rawUser != null) {
      try {
        _user = AppUser.fromJson(jsonDecode(rawUser) as Map<String, dynamic>);
      } catch (_) {}
    }
    api.token = _token;
    if (_token != null) {
      // Fire and forget: a 401 triggers onUnauthorized -> signOut.
      refreshProfile().catchError((_) {});
    }
  }

  Future<void> refreshProfile() async {
    final res = await api.get('/auth/me');
    await _saveUser(AppUser.fromJson(res['user'] as Map<String, dynamic>));
  }

  Future<void> signIn(String email, String password) async {
    final res = await api.post('/auth/login', {'email': email.trim().toLowerCase(), 'password': password});
    await _startSession(res);
  }

  Future<void> signUp(String email, String password, {String? displayName}) async {
    final res = await api.post('/auth/signup', {
      'email': email.trim().toLowerCase(),
      'password': password,
      if (displayName != null && displayName.trim().isNotEmpty) 'display_name': displayName.trim(),
    });
    await _startSession(res);
  }

  Future<void> updateDisplayName(String name) async {
    final res = await api.patch('/auth/me', {'display_name': name});
    await _saveUser(AppUser.fromJson(res['user'] as Map<String, dynamic>));
  }

  Future<void> signOut({bool expired = false}) async {
    _token = null;
    _user = null;
    api.token = null;
    sessionExpired = expired;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    notifyListeners();
  }

  Future<void> _startSession(Map<String, dynamic> res) async {
    _token = res['token'] as String;
    api.token = _token;
    sessionExpired = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, _token!);
    await _saveUser(AppUser.fromJson(res['user'] as Map<String, dynamic>));
  }

  Future<void> _saveUser(AppUser user) async {
    _user = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
    notifyListeners();
  }
}
