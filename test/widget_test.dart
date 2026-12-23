import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/app/app.dart';

void main() {
  testWidgets(
    'shows Firebase setup instructions when configuration is missing',
    (tester) async {
      await tester.pumpWidget(const AiBizWiseApp(firebaseReady: false));

      expect(find.text('Firebase Setup Is Required'), findsOneWidget);
      expect(
        find.text(
          'Connect this app to your Firebase project, then restart it. '
          'No account information was changed.',
        ),
        findsOneWidget,
      );
    },
  );
}
