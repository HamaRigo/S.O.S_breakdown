// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get clientAppTitle => 'Breakdown';

  @override
  String get providerAppTitle => 'Breakdown Provider';

  @override
  String get phoneLabel => 'Phone number';

  @override
  String get phoneHint => 'With country code, e.g. +974…';

  @override
  String get sendCode => 'Send code';

  @override
  String get codeLabel => '6-digit code';

  @override
  String get verifyCode => 'Log in';

  @override
  String get changeNumber => 'Change number';

  @override
  String get signOut => 'Log out';

  @override
  String get retry => 'Try again';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get nameLabel => 'Name';

  @override
  String get myCars => 'My cars';

  @override
  String get addCar => 'Add car';

  @override
  String get noCars => 'No cars yet';

  @override
  String get carMake => 'Make';

  @override
  String get carModel => 'Model';

  @override
  String get carColour => 'Colour';

  @override
  String get plateLabel => 'Plate number';

  @override
  String get electricCar => 'Electric car';

  @override
  String get emergencyContacts => 'Emergency contacts';

  @override
  String get addContact => 'Add contact';

  @override
  String get noContacts => 'No contacts yet';

  @override
  String get providerSignUp => 'Provider sign-up';

  @override
  String get servicesLabel => 'Services you offer';

  @override
  String get truckTypeLabel => 'Truck type';

  @override
  String get submit => 'Submit for approval';

  @override
  String get pendingTitle => 'Waiting for approval';

  @override
  String get pendingBody => 'Our team is checking your details.';

  @override
  String get checkAgain => 'Check again';

  @override
  String get editDetails => 'Edit details';

  @override
  String get approvedTitle => 'You are approved';

  @override
  String get approvedBody => 'Going online is not available yet.';

  @override
  String get serviceTow => 'Towing';

  @override
  String get serviceBattery => 'Battery jump';

  @override
  String get serviceFlatTyre => 'Flat tyre';

  @override
  String get serviceFuel => 'Fuel delivery';

  @override
  String get serviceLockout => 'Lockout';

  @override
  String get serviceMechanic => 'Mechanic';

  @override
  String get truckFlatbed => 'Flatbed';

  @override
  String get truckWheelLift => 'Wheel lift';

  @override
  String get truckServiceVan => 'Service van';

  @override
  String get requiredField => 'Required';

  @override
  String get errorNetwork => 'No connection. Check your internet.';

  @override
  String get errorInvalidInput => 'Check what you entered.';

  @override
  String get errorInvalidCode => 'Wrong or expired code.';

  @override
  String get errorTooManyRequests => 'Please wait before asking for another code.';

  @override
  String get errorTooManyContacts => 'You can save up to 5 contacts.';

  @override
  String get errorInUse => 'This car is part of a past job and cannot be deleted.';

  @override
  String get errorGeneric => 'Something went wrong. Try again.';
}
