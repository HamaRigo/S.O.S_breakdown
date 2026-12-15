class User {
  const User({required this.id, required this.phone, this.name});

  factory User.fromJson(Map<String, Object?> json) => User(
    id: json['id']! as String,
    phone: json['phone']! as String,
    name: json['name'] as String?,
  );

  final String id;
  final String phone;
  final String? name;
}

class Vehicle {
  const Vehicle({
    this.id = '',
    required this.make,
    required this.model,
    required this.colour,
    required this.plate,
    this.isEv = false,
  });

  factory Vehicle.fromJson(Map<String, Object?> json) => Vehicle(
    id: json['id']! as String,
    make: json['make']! as String,
    model: json['model']! as String,
    colour: json['colour']! as String,
    plate: json['plate']! as String,
    isEv: json['isEv']! as bool,
  );

  final String id;
  final String make;
  final String model;
  final String colour;
  final String plate;
  final bool isEv;

  Map<String, Object?> toJson() => {
    'make': make,
    'model': model,
    'colour': colour,
    'plate': plate,
    'isEv': isEv,
  };
}

class EmergencyContact {
  const EmergencyContact({this.id = '', required this.name, required this.phone});

  factory EmergencyContact.fromJson(Map<String, Object?> json) => EmergencyContact(
    id: json['id']! as String,
    name: json['name']! as String,
    phone: json['phone']! as String,
  );

  final String id;
  final String name;
  final String phone;
}

class ProviderProfile {
  const ProviderProfile({
    required this.services,
    required this.truckType,
    required this.truckPlate,
    this.verified = false,
  });

  factory ProviderProfile.fromJson(Map<String, Object?> json) => ProviderProfile(
    services: (json['services']! as List<Object?>).cast<String>(),
    truckType: json['truckType']! as String,
    truckPlate: json['truckPlate']! as String,
    verified: json['verified']! as bool,
  );

  /// Must match the lists in `backend/src/routes/providers.ts`.
  static const allServices = ['tow', 'battery', 'flat_tyre', 'fuel', 'lockout', 'mechanic'];
  static const allTruckTypes = ['flatbed', 'wheel_lift', 'service_van'];

  final List<String> services;
  final String truckType;
  final String truckPlate;
  final bool verified;
}
