// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get clientAppTitle => 'المساعدة على الطريق';

  @override
  String get providerAppTitle => 'مزود المساعدة على الطريق';

  @override
  String get phoneLabel => 'رقم الهاتف';

  @override
  String get phoneHint => 'مع رمز الدولة، مثل ‎+974…';

  @override
  String get sendCode => 'إرسال الرمز';

  @override
  String get codeLabel => 'الرمز المكون من 6 أرقام';

  @override
  String get verifyCode => 'تسجيل الدخول';

  @override
  String get changeNumber => 'تغيير الرقم';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get retry => 'حاول مرة أخرى';

  @override
  String get save => 'حفظ';

  @override
  String get delete => 'حذف';

  @override
  String get nameLabel => 'الاسم';

  @override
  String get myCars => 'سياراتي';

  @override
  String get addCar => 'إضافة سيارة';

  @override
  String get noCars => 'لا توجد سيارات بعد';

  @override
  String get carMake => 'الشركة المصنعة';

  @override
  String get carModel => 'الطراز';

  @override
  String get carColour => 'اللون';

  @override
  String get plateLabel => 'رقم اللوحة';

  @override
  String get electricCar => 'سيارة كهربائية';

  @override
  String get emergencyContacts => 'جهات اتصال الطوارئ';

  @override
  String get addContact => 'إضافة جهة اتصال';

  @override
  String get noContacts => 'لا توجد جهات اتصال بعد';

  @override
  String get providerSignUp => 'تسجيل مزود الخدمة';

  @override
  String get servicesLabel => 'الخدمات التي تقدمها';

  @override
  String get truckTypeLabel => 'نوع الشاحنة';

  @override
  String get submit => 'إرسال للموافقة';

  @override
  String get pendingTitle => 'بانتظار الموافقة';

  @override
  String get pendingBody => 'فريقنا يراجع بياناتك.';

  @override
  String get checkAgain => 'تحقق مرة أخرى';

  @override
  String get editDetails => 'تعديل البيانات';

  @override
  String get serviceTow => 'سحب المركبات';

  @override
  String get serviceBattery => 'شحن البطارية';

  @override
  String get serviceFlatTyre => 'إطار مثقوب';

  @override
  String get serviceFuel => 'توصيل الوقود';

  @override
  String get serviceLockout => 'فتح السيارة المقفلة';

  @override
  String get serviceMechanic => 'ميكانيكي';

  @override
  String get truckFlatbed => 'سطحة';

  @override
  String get truckWheelLift => 'رافعة عجلات';

  @override
  String get truckServiceVan => 'مركبة خدمة';

  @override
  String get requiredField => 'مطلوب';

  @override
  String get errorNetwork => 'لا يوجد اتصال. تحقق من الإنترنت.';

  @override
  String get errorInvalidInput => 'تحقق من البيانات المدخلة.';

  @override
  String get errorInvalidCode => 'الرمز خاطئ أو منتهي الصلاحية.';

  @override
  String get errorTooManyRequests => 'يرجى الانتظار قبل طلب رمز جديد.';

  @override
  String get errorTooManyContacts => 'يمكنك حفظ 5 جهات اتصال كحد أقصى.';

  @override
  String get errorInUse => 'هذه السيارة مرتبطة بطلب سابق ولا يمكن حذفها.';

  @override
  String get errorGeneric => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String get sos => 'طوارئ';

  @override
  String get sosTitle => 'هل تحتاج إلى مساعدة طارئة؟';

  @override
  String get sosBody =>
      'تنبيهات الطوارئ إلى فريقنا غير متاحة بعد. اتصل بخدمات الطوارئ الآن إذا كان أي شخص في خطر.';

  @override
  String get sosDisclaimer => 'هذا التطبيق لا يغني عن الشرطة أو الإسعاف.';

  @override
  String callEmergency(String number) {
    return 'اتصل بالرقم $number';
  }

  @override
  String get cancel => 'إلغاء';

  @override
  String get close => 'إغلاق';

  @override
  String get mapSoon => 'الخريطة قريباً';

  @override
  String get whereHelp => 'أين تحتاج المساعدة؟';

  @override
  String get usingLocation => 'نستخدم موقعك الحالي';

  @override
  String get landmarkHint => 'علامة مميزة أو الاتجاه، مثل: بعد المخرج 12 باتجاه الشمال';

  @override
  String get selectService => 'اختر المشكلة';

  @override
  String get towDestination => 'إلى أين تريد سحب السيارة؟';

  @override
  String get needsFlatbed => 'تحتاج إلى سطحة (كهربائية أو دفع رباعي)';

  @override
  String get urgent => 'حادث أو مكان غير آمن';

  @override
  String get urgentHint => 'يعرض طلبك على عدة مزودين في وقت واحد';

  @override
  String get requestHelp => 'اطلب المساعدة على الطريق';

  @override
  String get addCarFirst => 'أضف سيارة للمتابعة';

  @override
  String get searchingTitle => 'نبحث عن أقرب مزود';

  @override
  String get onTheWayTitle => 'المساعدة في الطريق';

  @override
  String get arrivedTitle => 'وصل مزود الخدمة';

  @override
  String get inServiceTitle => 'العمل جارٍ';

  @override
  String get inTransitTitle => 'في الطريق إلى الوجهة';

  @override
  String get completedTitle => 'اكتمل الطلب';

  @override
  String get cancelledTitle => 'أُلغي الطلب';

  @override
  String get noProviderTitle => 'لم نجد مزوداً';

  @override
  String get noProviderBody => 'لم يتمكن أحد من قبول الطلب. حاول مرة أخرى.';

  @override
  String get stepAccepted => 'مقبول';

  @override
  String get stepOnTheWay => 'في الطريق';

  @override
  String get stepArrived => 'وصل';

  @override
  String get call => 'اتصال';

  @override
  String get cancelJob => 'إلغاء الطلب';

  @override
  String get cancelConfirm => 'هل تريد إلغاء الطلب؟';

  @override
  String get keepJob => 'الإبقاء على الطلب';

  @override
  String get done => 'تم';

  @override
  String payCash(String amount) {
    return 'ادفع نقداً: $amount';
  }

  @override
  String jobNumber(String id) {
    return 'طلب رقم $id';
  }

  @override
  String get online => 'متصل';

  @override
  String get offline => 'غير متصل';

  @override
  String get goOnline => 'ابدأ استقبال الطلبات';

  @override
  String get goOffline => 'إيقاف استقبال الطلبات';

  @override
  String get waitingForJobs => 'بانتظار الطلبات';

  @override
  String get keepOpen => 'أبقِ التطبيق مفتوحاً. تنبيهات الطلبات في الخلفية غير متاحة بعد.';

  @override
  String get incomingOffer => 'عرض طلب جديد';

  @override
  String distanceAway(String km) {
    return 'يبعد $km كم (خط مستقيم)';
  }

  @override
  String get accept => 'قبول الطلب';

  @override
  String get decline => 'رفض';

  @override
  String get navigate => 'الملاحة';

  @override
  String get markArrived => 'تأكيد الوصول';

  @override
  String get startService => 'بدء الخدمة';

  @override
  String get vehicleLoaded => 'تم تحميل المركبة';

  @override
  String get completeJob => 'إنهاء الطلب';

  @override
  String get statusNavigating => 'في الطريق';

  @override
  String get urgentBadge => 'عاجل';

  @override
  String get errorTooFar => 'لم تصل إلى موقع العميل بعد.';

  @override
  String get errorJobTaken => 'هذا الطلب لم يعد متاحاً.';

  @override
  String get errorJobOpen => 'لديك طلب مفتوح بالفعل.';

  @override
  String get errorLocation => 'فعّل الموقع واسمح بالوصول للمتابعة.';

  @override
  String get errorOnJob => 'أنهِ طلبك الحالي أولاً.';

  @override
  String get errorNotApproved => 'لم تتم الموافقة على حسابك بعد.';

  @override
  String etaMinutes(String minutes) {
    return 'الوصول خلال $minutes دقيقة تقريباً';
  }

  @override
  String get clientCancelled => 'ألغى العميل الطلب.';

  @override
  String get finalPrice => 'السعر النهائي';

  @override
  String collectCash(String amount) {
    return 'حصّل $amount نقداً';
  }

  @override
  String get confirmCash => 'تم استلام المبلغ';

  @override
  String get paymentConfirmed => 'تم تأكيد الدفع';

  @override
  String get rateProvider => 'قيّم مزود الخدمة';

  @override
  String get rateClient => 'قيّم العميل';

  @override
  String get commentOptional => 'تعليق (اختياري)';

  @override
  String get sendRating => 'إرسال التقييم';

  @override
  String get thanksRating => 'شكراً على تقييمك';

  @override
  String get skip => 'تخطي';

  @override
  String get history => 'السجل';

  @override
  String get noHistory => 'لا توجد طلبات سابقة';

  @override
  String get loadMore => 'تحميل المزيد';

  @override
  String starsOfFive(String count) {
    return '$count من 5 نجوم';
  }
}
