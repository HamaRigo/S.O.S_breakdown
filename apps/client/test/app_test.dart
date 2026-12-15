import 'dart:convert';

import 'package:client_app/main.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

class MemoryTokens implements TokenStore {
  String? token;

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

void main() {
  testWidgets('logs in and adds a car', (tester) async {
    final cars = <Map<String, Object?>>[];
    final tokens = MemoryTokens();
    final server = MockClient((request) async {
      http.Response reply(Object body, [int status = 200]) =>
          http.Response(jsonEncode(body), status);
      switch ('${request.method} ${request.url.path}') {
        case 'POST /v1/auth/otp/request':
          return reply({'ok': true});
        case 'POST /v1/auth/otp/verify':
          return reply({
            'token': 't',
            'user': {'id': 'u', 'phone': '+97455512345'},
          });
        case 'GET /v1/me/vehicles':
          return reply({'items': cars, 'nextOffset': null});
        case 'POST /v1/me/vehicles':
          cars.add({'id': '1', ...jsonDecode(request.body) as Map<String, Object?>});
          return reply(cars.last, 201);
      }
      return reply({'error': 'NOT_FOUND'}, 404);
    });
    final api = BreakdownApi(
      ApiClient(baseUrl: Uri.parse('https://api.test'), tokens: tokens, client: server),
    );

    await tester.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: [apiProvider.overrideWithValue(api)],
        child: const ClientApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('phone')), '+974 5551 2345');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('code')), '123456');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(tokens.token, 't');

    await tester.tap(find.text('My cars'));
    await tester.pumpAndSettle();
    expect(find.text('No cars yet'), findsOneWidget);

    await tester.tap(find.byTooltip('Add car'));
    await tester.pumpAndSettle();
    for (final (key, value) in [
      ('make', 'Toyota'),
      ('model', 'Hilux'),
      ('colour', 'White'),
      ('plate', '12345'),
    ]) {
      await tester.enterText(find.byKey(Key(key)), value);
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Toyota Hilux'), findsOneWidget);
  });
}
