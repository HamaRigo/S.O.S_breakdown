import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureTokenStore implements TokenStore {
  static const _key = 'token';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Set with `--dart-define=API_URL=...`. The default is a local `pnpm dev` backend.
const _apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8787');

final apiProvider = Provider<BreakdownApi>(
  (ref) => BreakdownApi(ApiClient(baseUrl: Uri.parse(_apiUrl), tokens: SecureTokenStore())),
);

final sessionProvider = AsyncNotifierProvider<Session, User?>(Session.new);

/// Who is logged in.
class Session extends AsyncNotifier<User?> {
  @override
  Future<User?> build() {
    final api = ref.watch(apiProvider);
    api.client.onUnauthorized = () => state = const AsyncData(null);
    return api.currentUser();
  }

  Future<void> verify(String phone, String code, String lang) async {
    state = AsyncData(await ref.read(apiProvider).verifyCode(phone, code, lang: lang));
  }

  Future<void> signOut() async {
    await ref.read(apiProvider).signOut();
    state = const AsyncData(null);
  }
}

/// Riverpod retries failed requests by itself unless told not to. Screens offer a button instead.
Duration? noRetry(int retryCount, Object error) => null;
