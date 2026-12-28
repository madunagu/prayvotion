import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_providers.dart';
import 'auth_session.dart';

/// Single app-wide session. Created once; screens read `state` and the
/// router uses it as a [Listenable] for auth redirects.
final authSessionProvider = Provider<AuthSession>((ref) {
  final session = AuthSession(ref.watch(apiClientProvider));
  ref.onDispose(session.dispose);
  return session;
});
