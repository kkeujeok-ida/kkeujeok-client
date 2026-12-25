import 'package:flutter/material.dart';

import '../design_tokens/build/tokens.dart';
import '../model/pen.dart';
import '../model/pen_palette.dart';
import '../render/page_painter.dart' show parseColor;
import '../render/tool_icons.dart';
import 'kk.dart';

/// Toolbar style choice as two cards, each drawing a small copy of its toolbar
/// (R12). The samples are fixed, not the user's pens.
class ToolbarStyleChoice extends StatelessWidget {
  const ToolbarStyleChoice({
    super.key,
    required this.title,
    required this.labels,
    required this.current,
    required this.onPick,
  });

  final String title;
  final Map<String, String> labels;
  final String current;
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    Widget pen(String tool, Color color) => CustomPaint(
      size: const Size(16, 24),
      painter: ToolIconPainter(
        penIcon(tool, '#000000', 1).silhouette,
        ink,
        body: color,
      ),
    );
    Widget dot(double d, Color color) => Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Kk.colorBorderControl),
      ),
    );
    final bar = SizedBox(height: 20, child: VerticalDivider(color: ink));
    final colors = [for (final c in penPalette) parseColor(c.hex)];
    List<Widget> preview(String style) => style == 'slots'
        ? [
            pen('pen', colors[0]),
            pen('pen', colors[2]),
            pen('pen', colors[3]),
            pen('highlighter', parseColor(highlighterPalette.first.hex)),
            bar,
            CustomPaint(
              size: const Size.square(20),
              painter: ToolIconPainter('eraser', ink),
            ),
            Icon(Icons.highlight_alt, size: 20, color: ink),
          ]
        : [
            pen('pen', ink),
            pen('fountain', ink),
            pen('highlighter', ink),
            bar,
            for (final c in [colors[0], colors[1], colors[2]]) dot(16, c),
            bar,
            for (final d in [4.0, 8.0, 12.0]) dot(d, ink),
            Text(
              '100%',
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: 11, color: ink),
            ),
            Icon(Icons.menu, size: 20, color: ink),
          ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              top: KkjTokens.spacing3,
              bottom: KkjTokens.spacing1,
            ),
            child: Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.labelMedium),
            ),
          ),
          for (final e in labels.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: KkjTokens.spacing1),
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                checked: e.key == current,
                child: Material(
                  color: e.key == current
                      ? Kk.colorAccentSoft
                      : Kk.colorSurfaceRaised,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: e.key == current
                          ? Kk.colorAccent
                          : Kk.colorBorderControl,
                      width: e.key == current ? 2 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onPick(e.key),
                    child: Padding(
                      padding: const EdgeInsets.all(KkjTokens.spacing3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: KkjTokens.spacing1,
                        children: [
                          Text(
                            e.value,
                            style: TextStyle(
                              color: e.key == current
                                  ? Kk.colorAccentText
                                  : Kk.colorInkPrimary,
                            ),
                          ),
                          ExcludeSemantics(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 6,
                                children: preview(e.key),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
