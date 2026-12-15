import 'package:core/core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

class MemoryTokens implements TokenStore {
  MemoryTokens([this.token]);
  String? token;

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

BreakdownApi api(MemoryTokens tokens, Future<http.Response> Function(http.Request) handler) =>
    BreakdownApi(
      ApiClient(
        baseUrl: Uri.parse('https://api.test'),
        tokens: tokens,
        client: MockClient(handler),
      ),
    );

void main() {
  test('forgets a token the server rejects', () async {
    final tokens = MemoryTokens('old');
    final user = await api(
      tokens,
      (_) async => http.Response('{"error":"UNAUTHORIZED"}', 401),
    ).currentUser();

    expect(user, isNull);
    expect(tokens.token, isNull);
  });

  test('keeps the token when a login code is wrong', () async {
    final tokens = MemoryTokens('kept');
    final call = api(
      tokens,
      (_) async => http.Response('{"error":"INVALID_CODE"}', 401),
    ).verifyCode('+97455512345', '000000', lang: 'en');

    await expectLater(
      call,
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_CODE')),
    );
    expect(tokens.token, 'kept');
  });

  test('reports an unreachable server as NETWORK', () async {
    final call = api(
      MemoryTokens(),
      (_) async => throw http.ClientException('offline'),
    ).requestCode('+97455512345');

    await expectLater(call, throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NETWORK')));
  });

  test('follows every page of a list', () async {
    final result = await api(MemoryTokens('t'), (request) async {
      final offset = request.url.queryParameters['offset'];
      final next = offset == '0' ? 1 : null;
      return http.Response(
        '{"items":[{"id":"$offset","name":"n","phone":"+1"}],"nextOffset":$next}',
        200,
      );
    }).emergencyContacts();

    expect(result.map((c) => c.id), ['0', '1']);
  });
}
