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

/// Just enough of the backend for the provider app.
class FakeServer {
  Map<String, Object?>? provider;
  bool online = false;
  String? status;
  final actions = <Map<String, Object?>>[];
  var positions = 0;
  bool paid = false;
  final ratings = <Object?>[];

  static const _next = {
    'accept': 'on_the_way',
    'arrived': 'arrived',
    'start': 'in_service',
    'complete': 'completed',
  };

  Future<http.Response> handle(http.Request r) async {
    http.Response reply(Object body) => http.Response(jsonEncode(body), 200);
    final open =
        status != null && status != 'cancelled_by_client' && !(status == 'completed' && paid);
    switch ('${r.method} ${r.url.path}') {
      case 'GET /v1/me':
        return reply({
          'user': {'id': 'u', 'phone': '+97455512345'},
        });
      case 'GET /v1/providers/me':
        return reply({'provider': provider});
      case 'PUT /v1/providers/me':
        provider = {...jsonDecode(r.body) as Map<String, Object?>, 'verified': false};
        return reply({'provider': provider});
      case 'GET /v1/providers/me/current':
        return reply({'online': online, 'jobId': open ? 'abcd1234' : null});
      case 'POST /v1/providers/me/online':
        online = (jsonDecode(r.body) as Map<String, Object?>)['online']! as bool;
        return reply({'online': online});
      case 'POST /v1/providers/me/location':
        positions++;
        return reply({'online': online});
      case 'GET /v1/jobs/abcd1234':
        return reply({
          'job': {
            'id': 'abcd1234',
            'status': status,
            'service': 'battery',
            'sos': true,
            'finalPrice': status == 'completed' ? 15000 : null,
            'paid': paid,
            'pickup': {'lat': 25.01, 'lng': 51.0},
            'offerExpiresAt': status == 'offered'
                ? DateTime.now().add(const Duration(seconds: 20)).millisecondsSinceEpoch
                : null,
            'vehicle': {'make': 'Toyota', 'model': 'Camry', 'colour': 'Silver'},
          },
          'other': status == 'offered' ? null : {'name': 'Jordan', 'phone': '+97412345678'},
        });
      case 'POST /v1/jobs/abcd1234/payment':
        paid = (jsonDecode(r.body) as Map<String, Object?>)['amount'] == 15000;
        return reply({'paid': paid});
      case 'POST /v1/jobs/abcd1234/rating':
        ratings.add(jsonDecode(r.body));
        return reply({});
      case 'POST /v1/jobs/abcd1234/actions':
        final body = jsonDecode(r.body) as Map<String, Object?>;
        actions.add(body);
        status = _next[body['action']];
        return reply({'job': <String, Object?>{}});
    }
    return http.Response('{"error":"NOT_FOUND"}', 404);
  }
}

Widget app(FakeServer server, List<Uri> opened) => ProviderScope(
  retry: noRetry,
  overrides: [
    apiProvider.overrideWithValue(
      BreakdownApi(
        ApiClient(
          baseUrl: Uri.parse('https://api.test'),
          tokens: MemoryTokens(),
          client: MockClient(server.handle),
        ),
      ),
    ),
    locationProvider.overrideWithValue(() async => (lat: 25.0, lng: 51.0)),
    launcherProvider.overrideWithValue((uri) async => opened.add(uri)),
  ],
  child: const DriverApp(),
);

Future<void> poll(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('signs up and then waits for approval', (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(app(server, []));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('name')), 'Sam Driver');
    await tester.tap(find.text('Towing'));
    await tester.enterText(find.byKey(const Key('plate')), '999');
    await tester.ensureVisible(find.text('Submit for approval'));
    await tester.tap(find.text('Submit for approval'));
    await tester.pumpAndSettle();

    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(server.provider!['services'], ['tow']);
  });

  testWidgets('goes online, accepts a job and completes it', (tester) async {
    final server = FakeServer()
      ..provider = {
        'services': ['battery'],
        'truckType': 'flatbed',
        'truckPlate': '1',
        'verified': true,
      };
    final opened = <Uri>[];
    await tester.pumpWidget(app(server, opened));
    await tester.pump();
    await poll(tester);

    await tapText(tester, 'Go online');
    expect(server.online, isTrue);
    expect(find.text('Waiting for jobs'), findsOneWidget);

    server.status = 'offered';
    await poll(tester);
    expect(find.text('Incoming job offer'), findsOneWidget);
    expect(find.text('1.1 km away (straight line)'), findsOneWidget);
    expect(find.text('Urgent'), findsOneWidget);

    await tapText(tester, 'Accept job');
    await poll(tester);
    expect(find.text('Jordan'), findsOneWidget);
    await tapText(tester, 'Navigate');
    expect(opened.single.host, 'www.google.com');

    final before = server.positions;
    await tapText(tester, 'Mark arrived');
    await poll(tester);
    expect(server.positions, greaterThan(before), reason: 'sends a position before arriving');
    await tapText(tester, 'Start service');
    await poll(tester);
    await tapText(tester, 'Complete job');
    await tester.enterText(find.byKey(const Key('amount')), '150');
    await tester.tap(find.text('Complete job').last);
    await tester.pump();
    await poll(tester);

    expect(server.actions.last, {'action': 'complete', 'finalPrice': 15000});
    expect(find.text('Collect 150.00 in cash'), findsOneWidget);

    await tapText(tester, 'Cash received');
    await poll(tester);
    expect(server.paid, isTrue);
    expect(find.text('Rate the client'), findsOneWidget);

    await tester.tap(find.byTooltip('5 of 5 stars'));
    await tester.pump();
    await tapText(tester, 'Send rating');
    await poll(tester);
    expect(server.ratings, [
      {'stars': 5},
    ]);
    expect(find.text('Waiting for jobs'), findsOneWidget);
  });

  testWidgets('is told when the client cancels a job in hand', (tester) async {
    final server = FakeServer()
      ..online = true
      ..status = 'on_the_way'
      ..provider = {
        'services': ['battery'],
        'truckType': 'flatbed',
        'truckPlate': '1',
        'verified': true,
      };
    await tester.pumpWidget(app(server, []));
    await tester.pump();
    await poll(tester);
    expect(find.text('Navigating'), findsOneWidget);

    server.status = 'cancelled_by_client';
    await poll(tester);
    expect(find.text('The client cancelled the job.'), findsOneWidget);
    expect(find.text('Waiting for jobs'), findsOneWidget);
  });
}
