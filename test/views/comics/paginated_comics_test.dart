import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/views/comics/common_pagination_footer.dart';
import 'package:haka_comic/views/comics/common_tmi_list.dart';
import 'package:haka_comic/views/comics/page_selector.dart';
import 'package:haka_comic/widgets/empty.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> showEmptyPage(
    WidgetTester tester, {
    required bool isPageBlocked,
    VoidCallback? onLoadMore,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CommonTMIList(
            comics: const [],
            pageSelectorBuilder: (_) => PageSelector(
              currentPage: 2,
              pages: onLoadMore == null ? 2 : 3,
              onPageChange: (_) async {},
            ),
            emptyPage: ComicPagePrompt(
              isPageBlocked: isPageBlocked,
              onLoadMore: onLoadMore,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('整页被屏蔽时只显示提示和加载下一页按钮', (tester) async {
    var calls = 0;
    await showEmptyPage(tester, isPageBlocked: true, onLoadMore: () => calls++);
    expect(find.byType(PageSelector), findsNothing);
    expect(find.byType(Empty), findsNothing);
    expect(find.text('本页漫画已全部被屏蔽'), findsOneWidget);
    await tester.tap(find.text('加载下一页'));
    expect(calls, 1);
  });

  testWidgets('最后一页被屏蔽时只显示提示', (tester) async {
    await showEmptyPage(tester, isPageBlocked: true);
    expect(find.byType(PageSelector), findsNothing);
    expect(find.text('本页漫画已全部被屏蔽'), findsOneWidget);
    expect(find.text('加载下一页'), findsNothing);
  });

  testWidgets('接口没有结果时显示 Empty', (tester) async {
    await showEmptyPage(tester, isPageBlocked: false);
    expect(find.byType(Empty), findsOneWidget);
    expect(find.byType(PageSelector), findsNothing);
    expect(find.text('本页漫画已全部被屏蔽'), findsNothing);
    expect(find.text('加载下一页'), findsNothing);
  });
}
