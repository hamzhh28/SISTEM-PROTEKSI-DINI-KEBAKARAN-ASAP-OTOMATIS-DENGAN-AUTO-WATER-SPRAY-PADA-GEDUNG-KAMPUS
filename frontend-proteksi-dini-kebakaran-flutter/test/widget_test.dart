import 'package:flutter_test/flutter_test.dart';
import 'package:proteksi_dini_kebakaran/main.dart';

void main() {
  testWidgets('App renders smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FireProtectionApp());
  });
}