import 'package:asistenta_casnica/core/widgets/animatii/fundal_plan.dart';
import 'package:asistenta_casnica/core/widgets/animatii/intrare_cascada.dart';
import 'package:asistenta_casnica/core/widgets/animatii/miscare.dart';
import 'package:asistenta_casnica/core/widgets/comune.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Configurarea testelor oprește mișcarea; aici o pornim explicit.
  setUp(() => MiscareAmbientala.activa = true);
  tearDown(() => MiscareAmbientala.activa = false);

  Widget fundal({bool reduce = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: const Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 300,
        height: 300,
        child: FundalPlan(
          lumini: [Color(0x55FF0000)],
          culoareDesen: Color(0x22FFFFFF),
          iconite: 4,
        ),
      ),
    ),
  );

  testWidgets('planul viu se mișcă (cere cadre noi continuu)', (tester) async {
    await tester.pumpWidget(fundal());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(const SizedBox()); // oprește animația
  });

  testWidgets('cu „Reduce mișcarea”: cadru fix, fără animație', (tester) async {
    await tester.pumpWidget(fundal(reduce: true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('intrarea în cascadă ajunge la opacitate completă', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            IntrareCascada(index: 0, child: Text('a')),
            IntrareCascada(index: 3, child: Text('b')),
          ],
        ),
      ),
    );
    double opacitate(String t) => tester
        .widget<Opacity>(
          find.ancestor(of: find.text(t), matching: find.byType(Opacity)).first,
        )
        .opacity;
    expect(opacitate('b'), 0);
    await tester.pump(const Duration(milliseconds: 300));
    // Al doilea element pornește mai târziu decât primul.
    expect(opacitate('a'), greaterThan(opacitate('b')));
    await tester.pumpAndSettle();
    expect((opacitate('a'), opacitate('b')), (1.0, 1.0));
  });

  testWidgets('cardul se strânge la apăsare și revine', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SoftCard(onTap: () {}, child: const Text('card')),
        ),
      ),
    );
    double scara() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    expect(scara(), 1);
    final gest = await tester.startGesture(tester.getCenter(find.text('card')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scara(), lessThan(1));
    await gest.up();
    await tester.pumpAndSettle();
    expect(scara(), 1);
  });
}
