import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfmind/api.dart';
import 'package:pdfmind/account.dart';
import 'package:pdfmind/landing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('DM Sans')
      ..addFont(rootBundle.load('assets/DMSans.ttf'));
    await font.load();
  });
  for (final size in [
    const Size(320, 680),
    const Size(360, 740),
    const Size(390, 844),
    const Size(820, 768),
    const Size(940, 720),
    const Size(1470, 804),
  ]) {
    testWidgets('Landing fits ${size.width} and feature selector works', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(MaterialApp(home: Landing(session: Session())));
      await tester.pumpAndSettle();
      expect(find.text('Upload a PDF'), findsOneWidget);
      expect(find.text('Try sample PDF'), findsOneWidget);
      expect(find.textContaining('Cedar', findRichText: true), findsNothing);
      expect(find.textContaining('Page 2', findRichText: true), findsNothing);
      final compare = find.text('Compare PDFs');
      await tester.ensureVisible(compare);
      await tester.pumpAndSettle();
      await tester.tap(compare);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('How do the selected documents'),
        findsOneWidget,
      );
    });
  }
  testWidgets('Sign-up rejects empty credentials locally', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Account(session: Session(), signup: true)),
    );
    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });
}
