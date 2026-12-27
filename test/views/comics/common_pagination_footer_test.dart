import 'package:flutter_test/flutter_test.dart';
import 'package:haka_comic/views/comics/common_pagination_footer.dart';
import 'package:haka_comic/views/comics/tmi_list.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> showList(
    WidgetTester tester, {
    int itemCount = 0,
    bool loading = false,
    bool isPageBlocked = false,
    VoidCallback? onLoadMore,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TMIList(
            itemCount: itemCount,
            itemBuilder: (_, index) => Text('漫画 $index'),
            footerBuilder: (_) => CommonPaginationFooter(
              loading: loading,
              isPageBlocked: isPageBlocked,
              onLoadMore: onLoadMore,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('只有一条漫画时可以直接加载下一页', (tester) async {
    var calls = 0;
    await showList(tester, itemCount: 1, onLoadMore: () => calls++);
    expect(find.text('本页漫画已全部被屏蔽'), findsNothing);
    expect(find.text('没有更多数据了'), findsNothing);
    await tester.tap(find.text('加载下一页'));
    expect(calls, 1);
  });

  for (final count in [0, 1]) {
    testWidgets('本页全部被屏蔽，保留前面 $count 条漫画并允许继续加载', (tester) async {
      var calls = 0;
      await showList(
        tester,
        itemCount: count,
        isPageBlocked: true,
        onLoadMore: () => calls++,
      );
      expect(find.text('漫画 0'), findsNWidgets(count));
      expect(find.text('本页漫画已全部被屏蔽'), findsOneWidget);
      await tester.tap(find.text('加载下一页'));
      expect(calls, 1);
    });
  }

  testWidgets('正在请求时只显示加载进度', (tester) async {
    await showList(
      tester,
      loading: true,
      isPageBlocked: true,
      onLoadMore: () {},
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('加载下一页'), findsNothing);
    expect(find.text('本页漫画已全部被屏蔽'), findsNothing);
  });

  testWidgets('末页区分整页被屏蔽和没有数据，均不再显示按钮', (tester) async {
    await showList(tester, isPageBlocked: true);
    expect(find.text('本页漫画已全部被屏蔽'), findsOneWidget);
    expect(find.text('加载下一页'), findsNothing);

    await showList(tester);
    expect(find.text('本页漫画已全部被屏蔽'), findsNothing);
    expect(find.text('没有更多数据了'), findsOneWidget);
    expect(find.text('加载下一页'), findsNothing);
  });
}
