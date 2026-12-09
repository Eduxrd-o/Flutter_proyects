import 'package:flutter_test/flutter_test.dart';
import 'package:gravipulse/main.dart';

void main() {
  testWidgets('Carga inicial de Steel Ball Run', (tester) async {
    await tester.pumpWidget(const GraviPulseApp());
    expect(find.text('STEEL BALL RUN'), findsOneWidget);
  });
}
