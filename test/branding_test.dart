import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/app/app.dart';

void main() {
  testWidgets('Splash shows the full logo before Firebase is ready', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(textDirection: TextDirection.ltr, child: BrandSplash()),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, const AssetImage('assets/images/logo.png'));
    expect(image.fit, BoxFit.contain);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
