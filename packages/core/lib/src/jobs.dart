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
  const Counterpart({required this.phone, this.name, this.truckPlate, this.rating});

  final String phone;
  final String? name;
  final String? truckPlate;

  /// The provider's average stars, once anyone has rated them.
  final double? rating;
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
    this.paid = false,
    this.myStars,
  });

  factory Job.fromJson(Map<String, Object?> json) {
    final job = json['job']! as Map<String, Object?>;
    final pickup = job['pickup']! as Map<String, Object?>;
    final car = job['vehicle'] as Map<String, Object?>?;
    final other = json['other'] as Map<String, Object?>?;
    final expires = job['offerExpiresAt'] as num?;
    return Job(
      paid: job['paid'] == true,
      myStars: job['myStars'] as int?,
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
              rating: (other['rating'] as num?)?.toDouble(),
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

  /// The provider has confirmed the cash.
  final bool paid;

  /// The rating this user gave, if any.
  final int? myStars;

  bool get isTow => service == 'tow';

  /// Short form for the screen header.
  String get number => id.length > 4 ? id.substring(0, 4).toUpperCase() : id;
}

/// One line of the client's history.
class JobSummary {
  const JobSummary({
    required this.id,
    required this.service,
    required this.status,
    required this.createdAt,
    this.finalPrice,
    this.myStars,
  });

  factory JobSummary.fromJson(Map<String, Object?> json) => JobSummary(
    id: json['id']! as String,
    service: json['service']! as String,
    status: JobStatus.fromWireName(json['status']! as String),
    createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
    finalPrice: json['finalPrice'] as int?,
    myStars: json['myStars'] as int?,
  );

  final String id;
  final String service;
  final JobStatus status;
  final DateTime createdAt;
  final int? finalPrice;
  final int? myStars;
}

/// What the provider app should be showing.
class ProviderState {
  const ProviderState({required this.online, this.jobId});

  factory ProviderState.fromJson(Map<String, Object?> json) =>
      ProviderState(online: json['online']! as bool, jobId: json['jobId'] as String?);

  final bool online;
  final String? jobId;
}
