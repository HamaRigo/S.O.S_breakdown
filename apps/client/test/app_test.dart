import 'package:client_app/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts and shows its title', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    expect(find.text('Breakdown'), findsOneWidget);
  });
}
