import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:haka_comic/config/app_config.dart';
import 'package:haka_comic/mixin/pagination.dart';
import 'package:haka_comic/providers/block_provider.dart';
import 'package:haka_comic/providers/search_provider.dart';
import 'package:haka_comic/network/http.dart';
import 'package:haka_comic/network/models.dart';
import 'package:haka_comic/utils/log.dart';
import 'package:haka_comic/utils/request/request.dart';
import 'package:haka_comic/views/comics/common_pagination_footer.dart';
import 'package:haka_comic/views/comics/common_tmi_list.dart';
import 'package:haka_comic/views/comics/page_selector.dart';
import 'package:haka_comic/views/search/filter_panel.dart';
import 'package:haka_comic/views/settings/browse_mode.dart';
import 'package:haka_comic/widgets/error_page.dart';
import 'package:provider/provider.dart';

class SearchComics extends StatefulWidget {
  const SearchComics({
    super.key,
    required this.keyword,
    this.sortType = ComicSortType.dd,
    this.categories = const {},
  });

  final String keyword;
  final ComicSortType sortType;
  final Set<String> categories;

  @override
  State<SearchComics> createState() => _SearchComicsState();
}

class _SearchComicsState extends State<SearchComics>
    with RequestMixin, PaginationMixin {
  final _searchController = TextEditingController();

  late final _handler = searchComics.useRequest(
    defaultParams: SearchPayload(
      keyword: widget.keyword,
      page: _page,
      sort: widget.sortType,
      categories: widget.categories,
    ),
    onSuccess: (data, _) {
      // reducer 合并历史数据前，保留当页漫画用于判断是否全部被屏蔽。
      _currentPageDocs = data.comics.docs;
      Log.i('Search comics success', data.toString());
    },
    onError: (e, _) {
      Log.e('Search comics error', error: e);
    },
    reducer: pagination
        ? null
        : (prev, current) {
            if (prev == null) return current;
            return current.copyWith.comics(
              docs: [...prev.comics.docs, ...current.comics.docs],
            );
          },
  );

  int _page = 1;
  List<SearchComic> _currentPageDocs = const [];
  ComicSortType _sortType = ComicSortType.dd;
  Set<String> _categories = {};

  @override
  List<RequestHandler> registerHandler() => [_handler];

  @override
  Future<void> loadMore() async {
    if (_handler.state.loading) return;
    final pages = _handler.state.data?.comics.pages ?? 1;
    if (_page >= pages) return;
    await _onPageChange(_page + 1);
  }

  @override
  void initState() {
    super.initState();

    _searchController.text = widget.keyword;
    _sortType = widget.sortType;
    _categories = Set.of(widget.categories);
  }

  Future<void> _onPageChange(int page) async {
    setState(() {
      _page = page;
    });
    await _handler.run(
      SearchPayload(
        keyword: _searchController.text,
        page: page,
        sort: _sortType,
        categories: _categories,
      ),
    );
  }

  bool get isSimpleMode => AppConf().comicBlockMode == ComicBlockMode.simple;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            hintText: '搜索',
            border: InputBorder.none,
            suffixIcon: IconButton(
              onPressed: () {
                if (_searchController.text.isEmpty) {
                  context.pop();
                } else {
                  _searchController.clear();
                }
              },
              icon: const Icon(Icons.close),
            ),
          ),
          onSubmitted: (value) {
            if (value.isNotEmpty) {
              context.read<SearchProvider>().add(value);
              _onPageChange(1);
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: '筛选',
            icon: const Icon(Icons.filter_list),
            onPressed: _buildFilterPanel,
          ),
        ],
      ),
      body: switch (_handler.state) {
        RequestState(:final data) when data != null => CommonTMIList(
          controller: pagination ? null : scrollController,
          comics: context.filtered(data.comics.docs),
          emptyPage: pagination
              ? ComicPagePrompt(
                  isPageBlocked: data.comics.docs.isNotEmpty,
                  onLoadMore: _page < data.comics.pages ? loadMore : null,
                )
              : null,
          pageSelectorBuilder: pagination
              ? (context) => PageSelector(
                  currentPage: _page,
                  pages: data.comics.pages,
                  onPageChange: _onPageChange,
                )
              : null,
          footerBuilder: pagination
              ? null
              : (context) => CommonPaginationFooter(
                  loading: _handler.state.loading,
                  isPageBlocked:
                      _currentPageDocs.isNotEmpty &&
                      context.filtered(_currentPageDocs).isEmpty,
                  onLoadMore: _page < data.comics.pages ? loadMore : null,
                ),
        ),
        Error(:final error) => ErrorPage(
          errorMessage: error.toString(),
          onRetry: _handler.refresh,
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  void _buildFilterPanel() {
    showDialog(
      context: context,
      builder: (context) {
        return FilterPanel(
          sortType: _sortType,
          categories: _categories,
          onFilter: _onFilter,
        );
      },
    );
  }

  void _onFilter({
    required Set<String> categories,
    required ComicSortType type,
  }) {
    if (_categories.length == categories.length &&
        _categories.containsAll(categories) &&
        type == _sortType) {
      return;
    }
    final nextCategories = Set.of(categories);
    setState(() {
      _categories = nextCategories;
      _sortType = type;
      _page = 1;
    });
    _handler.mutate(SearchResponse.empty);
    _handler.run(
      SearchPayload(
        keyword: _searchController.text,
        page: 1,
        sort: type,
        categories: nextCategories,
      ),
    );
  }
}
