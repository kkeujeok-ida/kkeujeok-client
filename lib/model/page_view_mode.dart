/// Spec page-view: how pages are laid out and moved between (a device setting).
enum PageViewPagination { scroll, turn }

enum PageViewDirection { vertical, horizontal }

/// The three axes. All 8 combinations are valid; [PageViewMode.vertical] is
/// the default.
class PageViewMode {
  const PageViewMode({
    this.pagination = PageViewPagination.scroll,
    this.direction = PageViewDirection.vertical,
    this.pages = 1,
  });

  final PageViewPagination pagination;
  final PageViewDirection direction;
  final int pages;

  // The three old modes (the ⋯ menu radios map onto these until 31.3).
  static const vertical = PageViewMode();
  static const horizontal = PageViewMode(
    direction: PageViewDirection.horizontal,
  );
  static const twoPage = PageViewMode(
    direction: PageViewDirection.horizontal,
    pages: 2,
  );

  bool get isVertical => direction == PageViewDirection.vertical;

  PageViewMode copyWith({
    PageViewPagination? pagination,
    PageViewDirection? direction,
    int? pages,
  }) => PageViewMode(
    pagination: pagination ?? this.pagination,
    direction: direction ?? this.direction,
    pages: pages ?? this.pages,
  );

  /// What the screen shows: a phone shows 1 page; the stored value is kept.
  PageViewMode effective({required bool phone}) =>
      phone && pages != 1 ? copyWith(pages: 1) : this;

  Map<String, Object> toJson() => {
    'pagination': pagination.name,
    'direction': direction.name,
    'pages': pages,
  };

  /// A valid new value (three allowed fields; `pages` the number 1 or 2), else null.
  static PageViewMode? fromJson(Object? v) {
    if (v is! Map) return null;
    final p = PageViewPagination.values.where((e) => e.name == v['pagination']);
    final d = PageViewDirection.values.where((e) => e.name == v['direction']);
    final n = v['pages'];
    if (p.isEmpty || d.isEmpty || (n != 1 && n != 2) || n is! int) return null;
    return PageViewMode(pagination: p.first, direction: d.first, pages: n);
  }

  /// Spec pageview.migrate: a valid [newValue] wins, else the old
  /// `pageViewMode` string is mapped, else the default.
  static PageViewMode migrate(Object? oldValue, Object? newValue) =>
      fromJson(newValue) ??
      switch (oldValue) {
        'horizontal' => horizontal,
        'twoPage' => twoPage,
        _ => vertical,
      };

  @override
  bool operator ==(Object other) =>
      other is PageViewMode &&
      other.pagination == pagination &&
      other.direction == direction &&
      other.pages == pages;

  @override
  int get hashCode => Object.hash(pagination, direction, pages);
}
