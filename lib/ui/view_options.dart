import 'package:flutter/material.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/page_view_mode.dart';
import 'kk.dart';
import 'sync_indicator.dart' show cornerButtonStyle;

// spec/page-view.md "Icons": the same `d` strings as the web client.
const _scroll = 'M6 3H18V21H6ZM15 6V12';
const _turn = 'M6 3H14L18 7V21H6ZM14 3V7H18';
const _vertical = 'M12 4V20M8 8L12 4L16 8M8 16L12 20L16 16';
const _horizontal = 'M4 12H20M8 8L4 12L8 16M16 8L20 12L16 16';
const _pages1 = 'M7 4H17V20H7Z';
const _pages2 = 'M3 4H11V20H3ZM13 4H21V20H13Z';

Path _path(String d, double k, [Offset at = Offset.zero]) {
  final path = Path();
  var x = 0.0, y = 0.0;
  for (final m in RegExp(r'([MLHVZ])([^MLHVZ]*)').allMatches(d)) {
    final n = RegExp(r'-?[\d.]+')
        .allMatches(m[2]!)
        .map((e) => double.parse(e[0]!))
        .toList();
    switch (m[1]) {
      case 'M':
        path.moveTo((x = n[0]) * k + at.dx, (y = n[1]) * k + at.dy);
      case 'L':
        path.lineTo((x = n[0]) * k + at.dx, (y = n[1]) * k + at.dy);
      case 'H':
        path.lineTo((x = n[0]) * k + at.dx, y * k + at.dy);
      case 'V':
        path.lineTo(x * k + at.dx, (y = n[0]) * k + at.dy);
      default:
        path.close();
    }
  }
  return path;
}

/// Draws one icon `d`, or (with [combo]) the view button composite.
class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.color, {this.d, this.combo, this.face});

  final Color color;
  final String? d;
  final PageViewMode? combo;
  final Color? face;

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75 * k
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final c = combo;
    if (c == null) return canvas.drawPath(_path(d!, k), p);
    final two = c.pages == 2;
    canvas.drawPath(_path(two ? _pages2 : _pages1, k), p);
    if (c.pagination == PageViewPagination.turn) {
      canvas.drawPath(_path(two ? 'M17 4V8H21' : 'M13 4V8H17', k), p);
    }
    // Badge: a face-colored square hides what is below, then the direction
    // icon at half size (stroke 3.5 * 0.5 = 1.75).
    canvas.drawPath(_path('M11 11H23V23H11Z', k), Paint()..color = face!);
    final dir = c.direction == PageViewDirection.vertical
        ? _vertical
        : _horizontal;
    canvas.drawPath(_path(dir, k / 2, Offset(11 * k, 11 * k)), p);
  }

  @override
  bool shouldRepaint(_GlyphPainter o) =>
      o.color != color || o.d != d || o.combo != combo || o.face != face;
}

/// Top-bar view button (icon = the current combination) with its popover of
/// rows (icon over a noun label) (spec/page-view.md UI). [mode] is the effective one.
class ViewOptionsButton extends StatelessWidget {
  const ViewOptionsButton({
    super.key,
    required this.mode,
    required this.phone,
    required this.onChanged,
  });

  final PageViewMode mode;
  final bool phone;

  /// Gets a change to apply to the *stored* mode (the popover's [mode] is the
  /// effective one, and may be stale while it stays open).
  final ValueChanged<PageViewMode Function(PageViewMode)> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fg =
        IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    Widget seg(
      String d,
      String label,
      bool selected,
      PageViewMode Function(PageViewMode) to,
    ) => Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: () => onChanged(to),
        child: InkResponse(
          onTap: () => onChanged(to),
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 88,
              minHeight: KkjTokens.spacingHitMinAndroid,
            ),
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? fg.withValues(alpha: 0.14) : null,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(
                  size: const Size.square(24),
                  painter: _GlyphPainter(fg, d: d),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Widget row(List<Widget> kids) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing3),
      child: Row(mainAxisSize: MainAxisSize.min, children: kids),
    );
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Kk.componentsPopoverBackground),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              KkjLight.componentsPopoverRounded,
            ),
          ),
        ),
      ),
      menuChildren: [
        row([
          seg(
            _scroll,
            l10n.viewScroll,
            mode.pagination == PageViewPagination.scroll,
            (m) => m.copyWith(pagination: PageViewPagination.scroll),
          ),
          seg(
            _turn,
            l10n.viewTurn,
            mode.pagination == PageViewPagination.turn,
            (m) => m.copyWith(pagination: PageViewPagination.turn),
          ),
        ]),
        row([
          seg(
            _vertical,
            l10n.viewVertical,
            mode.direction == PageViewDirection.vertical,
            (m) => m.copyWith(direction: PageViewDirection.vertical),
          ),
          seg(
            _horizontal,
            l10n.viewHorizontal,
            mode.direction == PageViewDirection.horizontal,
            (m) => m.copyWith(direction: PageViewDirection.horizontal),
          ),
        ]),
        if (!phone)
          row([
            seg(
              _pages1,
              l10n.viewPages1,
              mode.pages == 1,
              (m) => m.copyWith(pages: 1),
            ),
            seg(
              _pages2,
              l10n.viewPages2,
              mode.pages == 2,
              (m) => m.copyWith(pages: 2),
            ),
          ]),
      ],
      builder: (context, c, _) => IconButton(
        tooltip: l10n.viewOptions,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        style: cornerButtonStyle,
        padding: EdgeInsets.zero,
        onPressed: () => c.isOpen ? c.close() : c.open(),
        icon: CustomPaint(
          size: const Size.square(20),
          painter: _GlyphPainter(
            fg,
            combo: mode,
            face: Kk.componentsEditorCornerBackground,
          ),
        ),
      ),
    );
  }
}
