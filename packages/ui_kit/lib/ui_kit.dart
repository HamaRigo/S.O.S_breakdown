import 'package:material_ui/material_ui.dart';

import 'src/l10n/app_localizations.dart';

export 'src/l10n/app_localizations.dart';

/// Root widget shared by both apps: theme, languages and right-to-left support.
class BreakdownApp extends StatelessWidget {
  const BreakdownApp({super.key, required this.title, this.locale});

  /// Reads the title in the current language.
  final String Function(AppLocalizations) title;

  /// Overrides the phone's language. Used by tests.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: locale,
      onGenerateTitle: (context) => title(AppLocalizations.of(context)),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFD32F2F)),
      home: Builder(
        builder: (context) =>
            Scaffold(body: Center(child: Text(title(AppLocalizations.of(context))))),
      ),
    );
  }
}
