import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[delegate, ...GlobalMaterialLocalizations.delegates];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ar'), Locale('en')];

  /// No description provided for @clientAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Breakdown'**
  String get clientAppTitle;

  /// No description provided for @providerAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Breakdown Provider'**
  String get providerAppTitle;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneLabel;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'With country code, e.g. +974…'**
  String get phoneHint;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// No description provided for @codeLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeLabel;

  /// No description provided for @verifyCode.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get verifyCode;

  /// No description provided for @changeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get changeNumber;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get signOut;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @myCars.
  ///
  /// In en, this message translates to:
  /// **'My cars'**
  String get myCars;

  /// No description provided for @addCar.
  ///
  /// In en, this message translates to:
  /// **'Add car'**
  String get addCar;

  /// No description provided for @noCars.
  ///
  /// In en, this message translates to:
  /// **'No cars yet'**
  String get noCars;

  /// No description provided for @carMake.
  ///
  /// In en, this message translates to:
  /// **'Make'**
  String get carMake;

  /// No description provided for @carModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get carModel;

  /// No description provided for @carColour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get carColour;

  /// No description provided for @plateLabel.
  ///
  /// In en, this message translates to:
  /// **'Plate number'**
  String get plateLabel;

  /// No description provided for @electricCar.
  ///
  /// In en, this message translates to:
  /// **'Electric car'**
  String get electricCar;

  /// No description provided for @emergencyContacts.
  ///
  /// In en, this message translates to:
  /// **'Emergency contacts'**
  String get emergencyContacts;

  /// No description provided for @addContact.
  ///
  /// In en, this message translates to:
  /// **'Add contact'**
  String get addContact;

  /// No description provided for @noContacts.
  ///
  /// In en, this message translates to:
  /// **'No contacts yet'**
  String get noContacts;

  /// No description provided for @providerSignUp.
  ///
  /// In en, this message translates to:
  /// **'Provider sign-up'**
  String get providerSignUp;

  /// No description provided for @servicesLabel.
  ///
  /// In en, this message translates to:
  /// **'Services you offer'**
  String get servicesLabel;

  /// No description provided for @truckTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Truck type'**
  String get truckTypeLabel;

  /// No description provided for @submit.
  ///
  /// In en, this message translates to:
  /// **'Submit for approval'**
  String get submit;

  /// No description provided for @pendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get pendingTitle;

  /// No description provided for @pendingBody.
  ///
  /// In en, this message translates to:
  /// **'Our team is checking your details.'**
  String get pendingBody;

  /// No description provided for @checkAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get checkAgain;

  /// No description provided for @editDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get editDetails;

  /// No description provided for @serviceTow.
  ///
  /// In en, this message translates to:
  /// **'Towing'**
  String get serviceTow;

  /// No description provided for @serviceBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery jump'**
  String get serviceBattery;

  /// No description provided for @serviceFlatTyre.
  ///
  /// In en, this message translates to:
  /// **'Flat tyre'**
  String get serviceFlatTyre;

  /// No description provided for @serviceFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel delivery'**
  String get serviceFuel;

  /// No description provided for @serviceLockout.
  ///
  /// In en, this message translates to:
  /// **'Lockout'**
  String get serviceLockout;

  /// No description provided for @serviceMechanic.
  ///
  /// In en, this message translates to:
  /// **'Mechanic'**
  String get serviceMechanic;

  /// No description provided for @truckFlatbed.
  ///
  /// In en, this message translates to:
  /// **'Flatbed'**
  String get truckFlatbed;

  /// No description provided for @truckWheelLift.
  ///
  /// In en, this message translates to:
  /// **'Wheel lift'**
  String get truckWheelLift;

  /// No description provided for @truckServiceVan.
  ///
  /// In en, this message translates to:
  /// **'Service van'**
  String get truckServiceVan;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet.'**
  String get errorNetwork;

  /// No description provided for @errorInvalidInput.
  ///
  /// In en, this message translates to:
  /// **'Check what you entered.'**
  String get errorInvalidInput;

  /// No description provided for @errorInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'Wrong or expired code.'**
  String get errorInvalidCode;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Please wait before asking for another code.'**
  String get errorTooManyRequests;

  /// No description provided for @errorTooManyContacts.
  ///
  /// In en, this message translates to:
  /// **'You can save up to 5 contacts.'**
  String get errorTooManyContacts;

  /// No description provided for @errorInUse.
  ///
  /// In en, this message translates to:
  /// **'This car is part of a past job and cannot be deleted.'**
  String get errorInUse;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorGeneric;

  /// No description provided for @sos.
  ///
  /// In en, this message translates to:
  /// **'SOS'**
  String get sos;

  /// No description provided for @sosTitle.
  ///
  /// In en, this message translates to:
  /// **'Need emergency help?'**
  String get sosTitle;

  /// No description provided for @sosBody.
  ///
  /// In en, this message translates to:
  /// **'SOS alerts to our team are not available yet. Call emergency services now if anyone is in danger.'**
  String get sosBody;

  /// No description provided for @sosDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'This app does not replace police or ambulance services.'**
  String get sosDisclaimer;

  /// No description provided for @callEmergency.
  ///
  /// In en, this message translates to:
  /// **'Call {number}'**
  String callEmergency(String number);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @mapSoon.
  ///
  /// In en, this message translates to:
  /// **'Map coming soon'**
  String get mapSoon;

  /// No description provided for @whereHelp.
  ///
  /// In en, this message translates to:
  /// **'Where do you need help?'**
  String get whereHelp;

  /// No description provided for @usingLocation.
  ///
  /// In en, this message translates to:
  /// **'We use your current location'**
  String get usingLocation;

  /// No description provided for @landmarkHint.
  ///
  /// In en, this message translates to:
  /// **'Landmark or direction, e.g. after Exit 12, heading north'**
  String get landmarkHint;

  /// No description provided for @selectService.
  ///
  /// In en, this message translates to:
  /// **'Select issue'**
  String get selectService;

  /// No description provided for @towDestination.
  ///
  /// In en, this message translates to:
  /// **'Where should it be towed?'**
  String get towDestination;

  /// No description provided for @needsFlatbed.
  ///
  /// In en, this message translates to:
  /// **'Needs a flatbed (electric or all-wheel drive)'**
  String get needsFlatbed;

  /// No description provided for @urgent.
  ///
  /// In en, this message translates to:
  /// **'Accident or unsafe spot'**
  String get urgent;

  /// No description provided for @urgentHint.
  ///
  /// In en, this message translates to:
  /// **'Offers your job to several providers at once'**
  String get urgentHint;

  /// No description provided for @requestHelp.
  ///
  /// In en, this message translates to:
  /// **'Request roadside help'**
  String get requestHelp;

  /// No description provided for @addCarFirst.
  ///
  /// In en, this message translates to:
  /// **'Add a car to continue'**
  String get addCarFirst;

  /// No description provided for @searchingTitle.
  ///
  /// In en, this message translates to:
  /// **'Finding the nearest provider'**
  String get searchingTitle;

  /// No description provided for @onTheWayTitle.
  ///
  /// In en, this message translates to:
  /// **'Help is on the way'**
  String get onTheWayTitle;

  /// No description provided for @arrivedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your provider has arrived'**
  String get arrivedTitle;

  /// No description provided for @inServiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Work in progress'**
  String get inServiceTitle;

  /// No description provided for @inTransitTitle.
  ///
  /// In en, this message translates to:
  /// **'Heading to the drop-off'**
  String get inTransitTitle;

  /// No description provided for @completedTitle.
  ///
  /// In en, this message translates to:
  /// **'Job completed'**
  String get completedTitle;

  /// No description provided for @cancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled'**
  String get cancelledTitle;

  /// No description provided for @noProviderTitle.
  ///
  /// In en, this message translates to:
  /// **'No provider found'**
  String get noProviderTitle;

  /// No description provided for @noProviderBody.
  ///
  /// In en, this message translates to:
  /// **'Nobody could take the job. Please try again.'**
  String get noProviderBody;

  /// No description provided for @stepAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get stepAccepted;

  /// No description provided for @stepOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'En route'**
  String get stepOnTheWay;

  /// No description provided for @stepArrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get stepArrived;

  /// No description provided for @call.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get call;

  /// No description provided for @cancelJob.
  ///
  /// In en, this message translates to:
  /// **'Cancel job'**
  String get cancelJob;

  /// No description provided for @cancelConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel this job?'**
  String get cancelConfirm;

  /// No description provided for @keepJob.
  ///
  /// In en, this message translates to:
  /// **'Keep job'**
  String get keepJob;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @payCash.
  ///
  /// In en, this message translates to:
  /// **'Pay in cash: {amount}'**
  String payCash(String amount);

  /// No description provided for @jobNumber.
  ///
  /// In en, this message translates to:
  /// **'Job #{id}'**
  String jobNumber(String id);

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// No description provided for @goOnline.
  ///
  /// In en, this message translates to:
  /// **'Go online'**
  String get goOnline;

  /// No description provided for @goOffline.
  ///
  /// In en, this message translates to:
  /// **'Go offline'**
  String get goOffline;

  /// No description provided for @waitingForJobs.
  ///
  /// In en, this message translates to:
  /// **'Waiting for jobs'**
  String get waitingForJobs;

  /// No description provided for @keepOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep the app open. Job alerts in the background are not available yet.'**
  String get keepOpen;

  /// No description provided for @incomingOffer.
  ///
  /// In en, this message translates to:
  /// **'Incoming job offer'**
  String get incomingOffer;

  /// No description provided for @distanceAway.
  ///
  /// In en, this message translates to:
  /// **'{km} km away (straight line)'**
  String distanceAway(String km);

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept job'**
  String get accept;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @navigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get navigate;

  /// No description provided for @markArrived.
  ///
  /// In en, this message translates to:
  /// **'Mark arrived'**
  String get markArrived;

  /// No description provided for @startService.
  ///
  /// In en, this message translates to:
  /// **'Start service'**
  String get startService;

  /// No description provided for @vehicleLoaded.
  ///
  /// In en, this message translates to:
  /// **'Vehicle loaded'**
  String get vehicleLoaded;

  /// No description provided for @completeJob.
  ///
  /// In en, this message translates to:
  /// **'Complete job'**
  String get completeJob;

  /// No description provided for @statusNavigating.
  ///
  /// In en, this message translates to:
  /// **'Navigating'**
  String get statusNavigating;

  /// No description provided for @urgentBadge.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get urgentBadge;

  /// No description provided for @errorTooFar.
  ///
  /// In en, this message translates to:
  /// **'You are not at the pickup point yet.'**
  String get errorTooFar;

  /// No description provided for @errorJobTaken.
  ///
  /// In en, this message translates to:
  /// **'This job is no longer available.'**
  String get errorJobTaken;

  /// No description provided for @errorJobOpen.
  ///
  /// In en, this message translates to:
  /// **'You already have an open job.'**
  String get errorJobOpen;

  /// No description provided for @errorLocation.
  ///
  /// In en, this message translates to:
  /// **'Turn on location and allow access to continue.'**
  String get errorLocation;

  /// No description provided for @errorOnJob.
  ///
  /// In en, this message translates to:
  /// **'Finish your current job first.'**
  String get errorOnJob;

  /// No description provided for @errorNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Your account is not approved yet.'**
  String get errorNotApproved;

  /// No description provided for @etaMinutes.
  ///
  /// In en, this message translates to:
  /// **'Arriving in about {minutes} min'**
  String etaMinutes(String minutes);

  /// No description provided for @clientCancelled.
  ///
  /// In en, this message translates to:
  /// **'The client cancelled the job.'**
  String get clientCancelled;

  /// No description provided for @finalPrice.
  ///
  /// In en, this message translates to:
  /// **'Final price'**
  String get finalPrice;

  /// No description provided for @collectCash.
  ///
  /// In en, this message translates to:
  /// **'Collect {amount} in cash'**
  String collectCash(String amount);

  /// No description provided for @confirmCash.
  ///
  /// In en, this message translates to:
  /// **'Cash received'**
  String get confirmCash;

  /// No description provided for @paymentConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Payment confirmed'**
  String get paymentConfirmed;

  /// No description provided for @rateProvider.
  ///
  /// In en, this message translates to:
  /// **'Rate your provider'**
  String get rateProvider;

  /// No description provided for @rateClient.
  ///
  /// In en, this message translates to:
  /// **'Rate the client'**
  String get rateClient;

  /// No description provided for @commentOptional.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get commentOptional;

  /// No description provided for @sendRating.
  ///
  /// In en, this message translates to:
  /// **'Send rating'**
  String get sendRating;

  /// No description provided for @thanksRating.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your rating'**
  String get thanksRating;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @noHistory.
  ///
  /// In en, this message translates to:
  /// **'No past jobs yet'**
  String get noHistory;

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get loadMore;

  /// No description provided for @starsOfFive.
  ///
  /// In en, this message translates to:
  /// **'{count} of 5 stars'**
  String starsOfFive(String count);
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
