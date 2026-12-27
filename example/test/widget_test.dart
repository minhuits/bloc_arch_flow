import 'package:example/main.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Track A: Cubit + PresentationMixin + showBlocDialog flow', (
    tester,
  ) async {
    await tester.pumpWidget(const BlocArchFlowExampleApp());

    expect(find.byKey(const Key('track_a_count')), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    // Increment 5 times to trigger buffered milestone SnackBar.
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byKey(const Key('track_a_increment')));
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Milestone reached: 5!'), findsOneWidget);

    // Open dialog via context.showBlocDialog and confirm reset.
    await tester.tap(find.byKey(const Key('track_a_reset')));
    await tester.pumpAndSettle();
    expect(find.text('Reset Counter?'), findsOneWidget);

    await tester.tap(find.text('Confirm Reset'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets(
    'Track B: ExplicitFlowBloc debounce, scoped, optional, droppable, and isolate runInIsolate',
    (tester) async {
      await tester.pumpWidget(const BlocArchFlowExampleApp());

      // Switch to Track B tab.
      await tester.tap(find.text('Track B: FlowBloc'));
      await tester.pumpAndSettle();

      // 1) Debounced restartable search.
      await tester.enterText(find.byKey(const Key('track_b_search')), 'Dart');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Dart 3 Patterns Guide'), findsOneWidget);
      expect(find.text('Flutter Architecture Handbook'), findsNothing);

      // 2) Add to cart (droppable) emits buffered SnackBar and updates cart badge.
      await tester.tap(find.byKey(const Key('track_b_add_2')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('Cart: 1'), findsOneWidget);
      expect(
        find.text('Added "Dart 3 Patterns Guide" to cart'),
        findsOneWidget,
      );

      // 3) Compute summary in background isolate via state.runInIsolate.
      await tester.tap(find.byKey(const Key('track_b_compute')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('track_b_summary')), findsOneWidget);
      expect(find.textContaining('1 items'), findsOneWidget);

      // 4) Optional modal banner opens and dismisses cleanly (cancels scoped modal work).
      await tester.tap(find.byKey(const Key('track_b_clear_modal')));
      await tester.pump();
      expect(find.byKey(const Key('track_b_modal_banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('track_b_modal_dismiss')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('track_b_modal_banner')), findsNothing);

      // 5) Toggle .scoped In-Stock filter (emits FilterChangedDelegate -> re-search).
      await tester.tap(find.byKey(const Key('track_b_in_stock')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Done | OK'), findsOneWidget);
    },
  );
}
