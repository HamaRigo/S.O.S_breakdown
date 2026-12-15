import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  for (final (code, title, direction) in [
    ('en', 'Breakdown', TextDirection.ltr),
    ('ar', 'المساعدة على الطريق', TextDirection.rtl),
  ]) {
    testWidgets('shows the title in $code with $direction layout', (tester) async {
      await tester.pumpWidget(BreakdownApp(locale: Locale(code), title: (l) => l.clientAppTitle));
      await tester.pumpAndSettle();

      expect(find.text(title), findsOneWidget);
      expect(Directionality.of(tester.element(find.text(title))), direction);
    });
  }
}
