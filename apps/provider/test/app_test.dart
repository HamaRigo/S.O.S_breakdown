import 'package:flutter_test/flutter_test.dart';
import 'package:provider_app/main.dart' as app;

void main() {
  testWidgets('starts and shows its title', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    expect(find.text('Breakdown Provider'), findsOneWidget);
  });
}
