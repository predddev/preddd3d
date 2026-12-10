import 'package:flutter_test/flutter_test.dart';
import 'package:predd3d_example/main.dart';

void main() {
  testWidgets('Exercise Studio launches, plays JSON workout, and opens JSON tab', (tester) async {
    await tester.pumpWidget(const Predd3dExampleApp());
    await tester.pump();

    expect(find.text('predd3d'), findsOneWidget);
    expect(find.text('Workouts'), findsOneWidget);
    expect(find.text('Motion JSON'), findsOneWidget);
    expect(find.text('Jumping Jacks'), findsOneWidget);

    // Tap Jumping Jacks workout card to start JSON motion
    await tester.tap(find.text('Jumping Jacks'));
    await tester.pump();
    expect(find.text('Stop'), findsOneWidget);

    // Switch to Motion JSON tab
    await tester.tap(find.text('Motion JSON'));
    await tester.pump();
    expect(find.text('Run JSON Motion'), findsOneWidget);

    // Stop playback
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('Play'), findsOneWidget);
  });
}
