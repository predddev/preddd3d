import 'package:flutter_test/flutter_test.dart';
import 'package:predd3d_example/main.dart';
import 'package:predd3d/predd3d.dart';

void main() {
  testWidgets('Example app launches and navigates tabs', (tester) async {
    await tester.pumpWidget(const Predd3dExampleApp());
    expect(find.text('3D Humanoid & Skeleton Engine'), findsOneWidget);

    // Initial tab: 3D Dressed Humanoid
    expect(find.byType(HumanModel), findsWidgets);

    // Fingers & Hands (3 Joints) tab
    await tester.tap(find.text('Fingers & Hands (3 Joints)'));
    await tester.pumpAndSettle();
    expect(find.byType(HumanModel), findsWidgets);

    // Poses tab
    await tester.tap(find.text('Poses'));
    await tester.pumpAndSettle();
    expect(find.byType(HumanModel), findsWidgets);

    // Animations tab
    await tester.tap(find.text('Animations'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(HumanModel), findsWidgets);

    // Joint Sliders tab
    await tester.tap(find.text('Joint Sliders'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(HumanModel), findsWidgets);
  });
}
