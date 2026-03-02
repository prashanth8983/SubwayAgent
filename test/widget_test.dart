import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_todo/main.dart';

void main() {
  testWidgets('MTA Tracker app launches', (WidgetTester tester) async {
    await tester.pumpWidget(const MtaTrackerApp());
    expect(find.text('MTA Live Tracker'), findsOneWidget);
  });
}
