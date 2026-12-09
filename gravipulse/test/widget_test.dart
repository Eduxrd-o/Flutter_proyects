import 'package:flutter_test/flutter_test.dart';
import 'package:gravipulse/main.dart';

void main() {
  testWidgets('Carga inicial de la aplicacion GraviPulse', (tester) async {
    await tester.pumpWidget(const GraviPulseApp());
    expect(find.text('GRAVIPULSE'), findsOneWidget);
  });
}
