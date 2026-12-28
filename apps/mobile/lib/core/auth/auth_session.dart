import 'package:flutter/foundation.dart';

import '../api/api_client.dart';

/// Session bootstrap state. `unknown` (restoring a stored token) must not
/// flash protected screens before the router guard redirects.
enum AuthStatus { unknown, guest, authenticated }

@immutable
class AuthState {
  const AuthState({required this.status, this.user});

  const AuthState.unknown() : status = AuthStatus.unknown, user = null;
  const AuthState.guest() : status = AuthStatus.guest, user = null;
  const AuthState.authenticated(this.user) : status = AuthStatus.authenticated;

  final AuthStatus status;

  /// `UserResource` payload (`id`, `name`, `email`, `roles`) when signed in.
  final Map<String, dynamic>? user;

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isGuest => status == AuthStatus.guest;

  String? get userName => user?['name']?.toString();
  String? get userEmail => user?['email']?.toString();
  String? get userId => user?['id']?.toString();
}

/// Owns the Sanctum session for the whole app. Tokens live in secure
/// storage behind [ApiClient]; this object only tracks who is signed in so
/// the router guard and screens react without polling.
class AuthSession extends ChangeNotifier {
  AuthSession(this._api);

  final ApiClient _api;
  AuthState _state = const AuthState.unknown();
  bool _bootstrapped = false;

  AuthState get state => _state;
  bool get isAuthenticated => _state.isAuthenticated;

  void _set(AuthState next) {
    _state = next;
    notifyListeners();
  }

  /// Restore a stored token (if any) and validate it against `GET /me`.
  /// Safe to call more than once; later calls are no-ops.
  Future<void> bootstrap() async {
    if (_bootstrapped) return;
    _bootstrapped = true;
    try {
      await _api.loadToken();
    } catch (_) {
      // Secure storage unavailable (e.g. desktop test host): treat as guest.
    }
    if (!_api.hasToken) {
      _set(const AuthState.guest());
      return;
    }
    try {
      _set(AuthState.authenticated(await _api.me()));
    } catch (_) {
      _set(const AuthState.guest());
    }
  }

  Map<String, dynamic>? _userFromEnvelope(Map<String, dynamic> envelope) {
    final user = (envelope['data'] as Map?)?['user'];
    return user is Map ? user.cast<String, dynamic>() : null;
  }

  Future<void> login(String email, String password) async {
    final envelope = await _api.login(email.trim(), password);
    _set(AuthState.authenticated(_userFromEnvelope(envelope) ?? const {}));
  }

  Future<void> register(String name, String email, String password) async {
    final envelope = await _api.register(name.trim(), email.trim(), password);
    _set(AuthState.authenticated(_userFromEnvelope(envelope) ?? const {}));
  }

  void continueAsGuest() => _set(const AuthState.guest());

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (_) {
      // Local sign-out proceeds even if the server call fails.
    }
    _set(const AuthState.guest());
  }
}
