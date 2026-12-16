import 'package:flutter_test/flutter_test.dart';

import 'package:perpuskita/main.dart';

void main() {
  testWidgets('Aplikasi tampil dengan splash screen', (WidgetTester tester) async {
    await tester.pumpWidget(const PerpustakaanApp());

    expect(find.text('Pustaka Kita'), findsOneWidget);

    // Habiskan timer splash agar test tidak menggantung.
    await tester.pump(const Duration(seconds: 3));
  });
}
