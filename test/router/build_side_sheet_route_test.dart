import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:haka_comic/router/build_side_sheet_route.dart';

void main() {
  late GoRouter router;

  setUp(() {
    router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/details'),
                child: const Text('open details'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/details',
          builder: (context, state) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/comments/1'),
                child: const Text('open comments'),
              ),
            ),
          ),
        ),
        ShellRoute(
          pageBuilder: (context, state, child) {
            return buildSideSheetRoutePage(context, state, child);
          },
          routes: [
            GoRoute(
              path: '/comments/:id',
              builder: (context, state) => Scaffold(
                appBar: AppBar(
                  leading: BackButton(
                    onPressed: () =>
                        Navigator.of(context, rootNavigator: true).maybePop(),
                  ),
                ),
                persistentFooterButtons: [
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => context.pop(),
                          child: const Text('close sheet'),
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ],
                body: Center(
                  child: FilledButton(
                    onPressed: () => context.push('/comments/1/sub_comments'),
                    child: const Text('open sub comments'),
                  ),
                ),
              ),
              routes: [
                GoRoute(
                  path: 'sub_comments',
                  builder: (context, state) =>
                      const Scaffold(body: Center(child: Text('sub comments'))),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  });

  tearDown(() {
    router.dispose();
  });

  Future<void> pumpRouter(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  Future<void> openComments(WidgetTester tester) async {
    await tester.tap(find.text('open details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open comments'));
    await tester.pumpAndSettle();
  }

  for (final label in ['close sheet', 'Back']) {
    for (final delay in [Duration.zero, const Duration(milliseconds: 180)]) {
      testWidgets('double tap $label after $delay leaves details open', (
        tester,
      ) async {
        await pumpRouter(tester);
        await openComments(tester);

        final button = label == 'Back'
            ? find.byType(BackButton)
            : find.text(label);
        final position = tester.getCenter(button);
        await tester.tapAt(position);
        if (delay != Duration.zero) {
          await tester.pump();
          await tester.pump(delay);
        }
        await tester.tapAt(position);
        await tester.pumpAndSettle();

        expect(find.text('open comments'), findsOneWidget);
        expect(find.text('open details'), findsNothing);
        expect(find.text('open sub comments'), findsNothing);
      });
    }
  }

  testWidgets('outside tap pops nested side sheet route first', (tester) async {
    await pumpRouter(tester);
    await openComments(tester);

    await tester.tap(find.text('open sub comments'));
    await tester.pumpAndSettle();

    expect(find.text('sub comments'), findsOneWidget);

    await tester.tapAt(const Offset(20, 100));
    await tester.pumpAndSettle();

    expect(find.text('open sub comments'), findsOneWidget);
    expect(find.text('sub comments'), findsNothing);
  });

  testWidgets('double outside tap only dismisses the side sheet once', (
    tester,
  ) async {
    await pumpRouter(tester);
    await openComments(tester);

    expect(find.text('open sub comments'), findsOneWidget);

    await tester.tapAt(const Offset(20, 100));
    await tester.tapAt(const Offset(20, 100));
    await tester.pumpAndSettle();

    expect(find.text('open comments'), findsOneWidget);
    expect(find.text('open details'), findsNothing);
    expect(find.text('open sub comments'), findsNothing);
  });
}
