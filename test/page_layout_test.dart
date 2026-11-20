// Story 5.11: page rectangles per view mode.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/model/page_view_mode.dart';
import 'package:kkeujeok/ui/page_layout.dart';

const p = Size(100, 200); // portrait
const l = Size(200, 100); // landscape

void main() {
  test('vertical stacks centered with gap 12', () {
    final r = layoutPages([p, l], PageViewMode.vertical);
    expect(r.rects[0], const Rect.fromLTWH(50, 0, 100, 200));
    expect(r.rects[1], const Rect.fromLTWH(0, 212, 200, 100));
    expect((r.w, r.h), (200.0, 312.0));
  });

  test('horizontal: left to right, centered on the tallest', () {
    final r = layoutPages([p, l, p], PageViewMode.horizontal);
    expect(r.rects[0], const Rect.fromLTWH(0, 0, 100, 200));
    expect(r.rects[1], const Rect.fromLTWH(112, 50, 200, 100));
    expect(r.rects[2], const Rect.fromLTWH(324, 0, 100, 200));
    expect((r.w, r.h), (424.0, 200.0));
  });

  List<int> pairs(List<Size> s) {
    final r = layoutPages(s, PageViewMode.twoPage).rects;
    // Page i starts a new pair when the gap to the previous one is 12.
    return [
      for (var i = 0; i < r.length; i++)
        if (i == 0 || r[i].left - r[i - 1].right > 10) i,
    ];
  }

  test('twoPage pairs (1,2)(3,4)(5)', () {
    expect(pairs([p, p, p, p, p]), [0, 2, 4]);
    final r = layoutPages([p, p, p, p, p], PageViewMode.twoPage);
    expect(r.rects[1].left - r.rects[0].right, 4);
    expect(r.rects[2].left - r.rects[1].right, 12);
    expect(r.w, 5 * 100 + 4 + 4 + 12 * 2);
  });

  test('twoPage mixed orientation: (1,2)(3)(4,5), landscape alone', () {
    expect(pairs([p, p, l, p, p]), [0, 2, 3]);
    expect(pairs([l, l, p]), [0, 1, 2]);
    expect(pairs([p, l, p]), [0, 1, 2]);
    final r = layoutPages([p, p, l, p, p], PageViewMode.twoPage);
    expect(r.rects[2].size, l); // sizes are kept
    expect(r.rects[2].top, 50); // centered on the tallest
  });

  test('empty', () {
    expect(layoutPages(const [], PageViewMode.twoPage).rects, isEmpty);
  });

  test('activeIndexOf: 2-D distance, ties to the earlier', () {
    final rects = [
      const Rect.fromLTWH(0, 0, 100, 100),
      const Rect.fromLTWH(200, 0, 100, 100),
    ];
    expect(activeIndexOf(rects, const Offset(140, 50)), 0);
    expect(activeIndexOf(rects, const Offset(150, 50)), 0); // tie
    expect(activeIndexOf(rects, const Offset(151, 50)), 1);
    expect(activeIndexOf(rects, const Offset(250, 900)), 1);
  });

  test('isPhone', () {
    expect(isPhone(const Size(599.9, 900)), isTrue);
    expect(isPhone(const Size(600, 900)), isFalse);
  });

  test('migrate: old key mapped, valid new key wins', () {
    expect(PageViewMode.migrate('twoPage', null), PageViewMode.twoPage);
    expect(PageViewMode.migrate('x', null), PageViewMode.vertical);
    expect(PageViewMode.migrate(3, {'pagination': 'x'}), PageViewMode.vertical);
    const t = PageViewMode(pagination: PageViewPagination.turn, pages: 2);
    expect(PageViewMode.migrate('horizontal', t.toJson()), t);
  });

  test('phone shows 1 page, stored value kept', () {
    const m = PageViewMode(pages: 2);
    expect(m.effective(phone: true).pages, 1);
    expect(m.effective(phone: false).pages, 2);
    expect(layoutPages([p, p], m, screen: const Size(500, 900)).pages, 1);
  });

  test('vertical + 2 pages stacks pairs', () {
    final r = layoutPages([p, p, p], const PageViewMode(pages: 2));
    expect(r.rects[1], const Rect.fromLTWH(104, 0, 100, 200));
    expect(r.rects[2], const Rect.fromLTWH(52, 212, 100, 200));
  });
}
