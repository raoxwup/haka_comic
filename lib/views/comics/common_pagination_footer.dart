import 'package:material_ui/material_ui.dart';
import 'package:haka_comic/utils/extension.dart';
import 'package:haka_comic/widgets/empty.dart';

class CommonPaginationFooter extends StatelessWidget {
  const CommonPaginationFooter({
    super.key,
    required this.loading,
    this.isPageBlocked = false,
    this.onLoadMore,
  });

  final bool loading;
  final bool isPageBlocked;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: loading
              ? CircularProgressIndicator(
                  constraints: BoxConstraints.tight(const Size(28, 28)),
                  strokeWidth: 3,
                )
              : ComicPagePrompt(
                  isPageBlocked: isPageBlocked,
                  onLoadMore: onLoadMore,
                  showEmpty: false,
                ),
        ),
      ),
    );
  }
}

class ComicPagePrompt extends StatelessWidget {
  const ComicPagePrompt({
    super.key,
    required this.isPageBlocked,
    this.onLoadMore,
    this.showEmpty = true,
  });

  final bool isPageBlocked;
  final VoidCallback? onLoadMore;
  final bool showEmpty;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (isPageBlocked)
          Text('本页漫画已全部被屏蔽', style: context.textTheme.bodySmall)
        else if (showEmpty)
          const Empty()
        else if (onLoadMore == null)
          Text('没有更多数据了', style: context.textTheme.bodySmall),
        if (onLoadMore != null)
          TextButton(onPressed: onLoadMore, child: const Text('加载下一页')),
      ],
    );
  }
}
