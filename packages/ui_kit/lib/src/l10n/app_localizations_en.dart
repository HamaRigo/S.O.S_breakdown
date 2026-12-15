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

  @override
  String get sos => 'SOS';

  @override
  String get sosTitle => 'Need emergency help?';

  @override
  String get sosBody =>
      'SOS alerts to our team are not available yet. Call emergency services now if anyone is in danger.';

  @override
  String get sosDisclaimer => 'This app does not replace police or ambulance services.';

  @override
  String callEmergency(String number) {
    return 'Call $number';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get mapSoon => 'Map coming soon';

  @override
  String get whereHelp => 'Where do you need help?';

  @override
  String get usingLocation => 'We use your current location';

  @override
  String get landmarkHint => 'Landmark or direction, e.g. after Exit 12, heading north';

  @override
  String get selectService => 'Select issue';

  @override
  String get towDestination => 'Where should it be towed?';

  @override
  String get needsFlatbed => 'Needs a flatbed (electric or all-wheel drive)';

  @override
  String get urgent => 'Accident or unsafe spot';

  @override
  String get urgentHint => 'Offers your job to several providers at once';

  @override
  String get requestHelp => 'Request roadside help';

  @override
  String get addCarFirst => 'Add a car to continue';

  @override
  String get searchingTitle => 'Finding the nearest provider';

  @override
  String get onTheWayTitle => 'Help is on the way';

  @override
  String get arrivedTitle => 'Your provider has arrived';

  @override
  String get inServiceTitle => 'Work in progress';

  @override
  String get inTransitTitle => 'Heading to the drop-off';

  @override
  String get completedTitle => 'Job completed';

  @override
  String get cancelledTitle => 'Job cancelled';

  @override
  String get noProviderTitle => 'No provider found';

  @override
  String get noProviderBody => 'Nobody could take the job. Please try again.';

  @override
  String get stepAccepted => 'Accepted';

  @override
  String get stepOnTheWay => 'En route';

  @override
  String get stepArrived => 'Arrived';

  @override
  String get call => 'Call';

  @override
  String get cancelJob => 'Cancel job';

  @override
  String get cancelConfirm => 'Cancel this job?';

  @override
  String get keepJob => 'Keep job';

  @override
  String get done => 'Done';

  @override
  String payCash(String amount) {
    return 'Pay in cash: $amount';
  }

  @override
  String jobNumber(String id) {
    return 'Job #$id';
  }

  @override
  String get online => 'Online';

  @override
  String get offline => 'Offline';

  @override
  String get goOnline => 'Go online';

  @override
  String get goOffline => 'Go offline';

  @override
  String get waitingForJobs => 'Waiting for jobs';

  @override
  String get keepOpen => 'Keep the app open. Job alerts in the background are not available yet.';

  @override
  String get incomingOffer => 'Incoming job offer';

  @override
  String distanceAway(String km) {
    return '$km km away (straight line)';
  }

  @override
  String get accept => 'Accept job';

  @override
  String get decline => 'Decline';

  @override
  String get navigate => 'Navigate';

  @override
  String get markArrived => 'Mark arrived';

  @override
  String get startService => 'Start service';

  @override
  String get vehicleLoaded => 'Vehicle loaded';

  @override
  String get completeJob => 'Complete job';

  @override
  String get statusNavigating => 'Navigating';

  @override
  String get urgentBadge => 'Urgent';

  @override
  String get errorTooFar => 'You are not at the pickup point yet.';

  @override
  String get errorJobTaken => 'This job is no longer available.';

  @override
  String get errorJobOpen => 'You already have an open job.';

  @override
  String get errorLocation => 'Turn on location and allow access to continue.';

  @override
  String get errorOnJob => 'Finish your current job first.';

  @override
  String get errorNotApproved => 'Your account is not approved yet.';

  @override
  String etaMinutes(String minutes) {
    return 'Arriving in about $minutes min';
  }

  @override
  String get clientCancelled => 'The client cancelled the job.';

  @override
  String get finalPrice => 'Final price';

  @override
  String collectCash(String amount) {
    return 'Collect $amount in cash';
  }

  @override
  String get confirmCash => 'Cash received';

  @override
  String get paymentConfirmed => 'Payment confirmed';

  @override
  String get rateProvider => 'Rate your provider';

  @override
  String get rateClient => 'Rate the client';

  @override
  String get commentOptional => 'Comment (optional)';

  @override
  String get sendRating => 'Send rating';

  @override
  String get thanksRating => 'Thanks for your rating';

  @override
  String get skip => 'Skip';

  @override
  String get history => 'History';

  @override
  String get noHistory => 'No past jobs yet';

  @override
  String get loadMore => 'Load more';

  @override
  String starsOfFive(String count) {
    return '$count of 5 stars';
  }
}
