import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'theme.dart';

/// Root widget shared by both apps: theme, languages and right-to-left support.
class BreakdownApp extends StatelessWidget {
  const BreakdownApp({super.key, required this.title, required this.home, this.locale});

  /// Reads the title in the current language.
  final String Function(AppLocalizations) title;

  final Widget home;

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
      theme: kerbsideTheme(Brightness.light),
      darkTheme: kerbsideTheme(Brightness.dark),
      home: home,
    );
  }
}
