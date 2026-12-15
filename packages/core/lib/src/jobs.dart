import 'package:domain/domain.dart';

/// What the client asks for.
class JobRequest {
  const JobRequest({
    required this.service,
    required this.vehicleId,
    required this.lat,
    required this.lng,
    this.pickupNote,
    this.notes,
    this.needsFlatbed = false,
    this.urgent = false,
  });

  final String service;
  final String vehicleId;
  final double lat;
  final double lng;
  final String? pickupNote;
  final String? notes;
  final bool needsFlatbed;
  final bool urgent;

  Map<String, Object?> toJson() => {
    'service': service,
    'vehicleId': vehicleId,
    'pickup': {'lat': lat, 'lng': lng},
    'pickupNote': pickupNote,
    'notes': notes,
    'needsFlatbed': needsFlatbed,
    'sos': urgent,
  };
}

/// The other person on a job, shared once a provider has accepted.
class Counterpart {
  const Counterpart({required this.phone, this.name, this.truckPlate});

  final String phone;
  final String? name;
  final String? truckPlate;
}

/// A job as this user is allowed to see it.
class Job {
  const Job({
    required this.id,
    required this.status,
    required this.service,
    required this.lat,
    required this.lng,
    this.urgent = false,
    this.finalPrice,
    this.offerExpiresAt,
    this.pickupNote,
    this.notes,
    this.vehicle,
    this.other,
  });

  factory Job.fromJson(Map<String, Object?> json) {
    final job = json['job']! as Map<String, Object?>;
    final pickup = job['pickup']! as Map<String, Object?>;
    final car = job['vehicle'] as Map<String, Object?>?;
    final other = json['other'] as Map<String, Object?>?;
    final expires = job['offerExpiresAt'] as num?;
    return Job(
      id: job['id']! as String,
      status: JobStatus.fromWireName(job['status']! as String),
      service: job['service']! as String,
      lat: (pickup['lat']! as num).toDouble(),
      lng: (pickup['lng']! as num).toDouble(),
      urgent: job['sos'] == true,
      finalPrice: job['finalPrice'] as int?,
      offerExpiresAt: expires == null ? null : DateTime.fromMillisecondsSinceEpoch(expires.toInt()),
      pickupNote: job['pickupNote'] as String?,
      notes: job['notes'] as String?,
      vehicle: car == null || car['make'] == null
          ? null
          : [
              '${car['make']} ${car['model']}',
              '${car['colour']}',
              if (car['plate'] != null) '${car['plate']}',
            ].join(' · '),
      other: other == null
          ? null
          : Counterpart(
              phone: other['phone']! as String,
              name: other['name'] as String?,
              truckPlate: other['truckPlate'] as String?,
            ),
    );
  }

  final String id;
  final JobStatus status;
  final String service;
  final double lat;
  final double lng;
  final bool urgent;

  /// In the smallest currency unit.
  final int? finalPrice;
  final DateTime? offerExpiresAt;
  final String? pickupNote;
  final String? notes;
  final String? vehicle;
  final Counterpart? other;

  bool get isTow => service == 'tow';

  /// Short form for the screen header.
  String get number => id.length > 4 ? id.substring(0, 4).toUpperCase() : id;
}

/// What the provider app should be showing.
class ProviderState {
  const ProviderState({required this.online, this.jobId});

  factory ProviderState.fromJson(Map<String, Object?> json) =>
      ProviderState(online: json['online']! as bool, jobId: json['jobId'] as String?);

  final bool online;
  final String? jobId;
}
