import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/shared/widgets/motion.dart';

Widget _host({required bool reduce, Object? trigger, bool active = true}) =>
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: Center(
        child: Ripple(
          active: active,
          trigger: trigger,
          color: Colors.orange,
          child: const SizedBox(width: 34, height: 34),
        ),
      ),
    );

void main() {
  testWidgets('plays once, rests, and replays on a new trigger', (t) async {
    await t.pumpWidget(_host(reduce: false, trigger: 1));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpAndSettle();
    expect(t.hasRunningAnimations, isFalse);

    await t.pumpWidget(_host(reduce: false, trigger: 2));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpAndSettle();
  });

  testWidgets('stays still when inactive or with reduce motion', (t) async {
    await t.pumpWidget(_host(reduce: false, active: false));
    expect(t.hasRunningAnimations, isFalse);
    await t.pumpWidget(_host(reduce: true, trigger: 3));
    expect(t.hasRunningAnimations, isFalse);
  });
}
