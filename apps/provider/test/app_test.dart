import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider_app/main.dart';
import 'package:ui_kit/ui_kit.dart';

class MemoryTokens implements TokenStore {
  String? token = 't';

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

void main() {
  testWidgets('signs up and then waits for approval', (tester) async {
    Map<String, Object?>? provider;
    final server = MockClient((request) async {
      http.Response reply(Object body) => http.Response(jsonEncode(body), 200);
      switch ('${request.method} ${request.url.path}') {
        case 'GET /v1/me':
          return reply({
            'user': {'id': 'u', 'phone': '+97455512345'},
          });
        case 'GET /v1/providers/me':
          return reply({'provider': provider});
        case 'PUT /v1/providers/me':
          provider = {...jsonDecode(request.body) as Map<String, Object?>, 'verified': false};
          return reply({'provider': provider});
      }
      return http.Response('{"error":"NOT_FOUND"}', 404);
    });
    final api = BreakdownApi(
      ApiClient(baseUrl: Uri.parse('https://api.test'), tokens: MemoryTokens(), client: server),
    );

    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [apiProvider.overrideWithValue(api)],
        child: const DriverApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('name')), 'Sam Driver');
    await tester.tap(find.text('Towing'));
    await tester.enterText(find.byKey(const Key('plate')), '999');
    await tester.ensureVisible(find.text('Submit for approval'));
    await tester.tap(find.text('Submit for approval'));
    await tester.pumpAndSettle();

    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(provider!['services'], ['tow']);
  });
}
