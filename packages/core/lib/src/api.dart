import 'package:domain/domain.dart';

import 'api_client.dart';
import 'jobs.dart';
import 'models.dart';
import 'realtime.dart';

/// Typed calls to the backend.
class BreakdownApi {
  BreakdownApi(this.client, {this.connect = connectWebSocket});

  final ApiClient client;
  final SocketConnector connect;

  /// Live updates for a job this user is on.
  Stream<JobEvent> jobEvents(String jobId) {
    final url = client.baseUrl.resolve('/v1/jobs/$jobId/socket');
    return jobEventStream(
      url.replace(scheme: url.scheme == 'https' ? 'wss' : 'ws'),
      () async => {'Authorization': 'Bearer ${await client.tokens.read()}'},
      connect,
    );
  }

  Future<void> requestCode(String phone) =>
      client.send('POST', '/v1/auth/otp/request', body: {'phone': phone});

  /// Logs in and stores the token.
  Future<User> verifyCode(String phone, String code, {required String lang}) async {
    final json = await client.send(
      'POST',
      '/v1/auth/otp/verify',
      body: {'phone': phone, 'code': code, 'lang': lang},
    );
    await client.tokens.write(json['token']! as String);
    return User.fromJson(json['user']! as Map<String, Object?>);
  }

  /// The logged-in user, or null when there is no valid token.
  Future<User?> currentUser() async {
    if (await client.tokens.read() == null) return null;
    try {
      final json = await client.send('GET', '/v1/me');
      return User.fromJson(json['user']! as Map<String, Object?>);
    } on ApiException catch (e) {
      if (e.code == 'UNAUTHORIZED') return null;
      rethrow;
    }
  }

  Future<void> signOut() => client.tokens.clear();

  Future<List<T>> _all<T>(String path, T Function(Map<String, Object?>) parse) async {
    final items = <T>[];
    int? offset = 0;
    while (offset != null) {
      final json = await client.send('GET', '$path?limit=100&offset=$offset');
      items.addAll((json['items']! as List<Object?>).cast<Map<String, Object?>>().map(parse));
      offset = json['nextOffset'] as int?;
    }
    return items;
  }

  Future<List<Vehicle>> vehicles() => _all('/v1/me/vehicles', Vehicle.fromJson);

  Future<void> addVehicle(Vehicle v) => client.send('POST', '/v1/me/vehicles', body: v.toJson());

  Future<void> deleteVehicle(String id) => client.send('DELETE', '/v1/me/vehicles/$id');

  Future<List<EmergencyContact>> emergencyContacts() =>
      _all('/v1/me/emergency-contacts', EmergencyContact.fromJson);

  Future<void> addEmergencyContact(EmergencyContact c) =>
      client.send('POST', '/v1/me/emergency-contacts', body: {'name': c.name, 'phone': c.phone});

  Future<void> deleteEmergencyContact(String id) =>
      client.send('DELETE', '/v1/me/emergency-contacts/$id');

  /// Returns the new job's id.
  Future<String> createJob(JobRequest request) async {
    final json = await client.send('POST', '/v1/jobs', body: request.toJson());
    return (json['job']! as Map<String, Object?>)['id']! as String;
  }

  Future<String?> currentJobId() async =>
      (await client.send('GET', '/v1/jobs/current'))['jobId'] as String?;

  Future<Job> job(String id) async => Job.fromJson(await client.send('GET', '/v1/jobs/$id'));

  Future<void> act(String jobId, JobAction action, {int? finalPrice}) => client.send(
    'POST',
    '/v1/jobs/$jobId/actions',
    body: {'action': action.name, 'finalPrice': ?finalPrice},
  );

  Future<void> confirmCash(String jobId, int amount) =>
      client.send('POST', '/v1/jobs/$jobId/payment', body: {'amount': amount});

  Future<void> rate(String jobId, int stars, {String? comment}) =>
      client.send('POST', '/v1/jobs/$jobId/rating', body: {'stars': stars, 'comment': ?comment});

  /// One page of the client's jobs, newest first.
  Future<({List<JobSummary> items, int? nextOffset})> jobHistory({int offset = 0}) async {
    final json = await client.send('GET', '/v1/me/jobs?offset=$offset');
    return (
      items: (json['items']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .map(JobSummary.fromJson)
          .toList(),
      nextOffset: json['nextOffset'] as int?,
    );
  }

  Future<ProviderState> providerState() async =>
      ProviderState.fromJson(await client.send('GET', '/v1/providers/me/current'));

  Future<void> goOnline(double lat, double lng) => client.send(
    'POST',
    '/v1/providers/me/online',
    body: {'online': true, 'lat': lat, 'lng': lng},
  );

  Future<void> goOffline() =>
      client.send('POST', '/v1/providers/me/online', body: {'online': false});

  Future<void> sendLocation(double lat, double lng) => client.send(
    'POST',
    '/v1/providers/me/location',
    body: [
      {'lat': lat, 'lng': lng, 'ts': DateTime.now().millisecondsSinceEpoch},
    ],
  );

  Future<ProviderProfile?> providerProfile() async {
    final json = await client.send('GET', '/v1/providers/me');
    final provider = json['provider'] as Map<String, Object?>?;
    return provider == null ? null : ProviderProfile.fromJson(provider);
  }

  Future<void> applyAsProvider(String name, ProviderProfile p) => client.send(
    'PUT',
    '/v1/providers/me',
    body: {
      'name': name,
      'services': p.services,
      'truckType': p.truckType,
      'truckPlate': p.truckPlate,
    },
  );
}
