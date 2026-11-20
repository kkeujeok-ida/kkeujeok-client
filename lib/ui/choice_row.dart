import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../render/page_background.dart';
import 'kk.dart';

/// One tile of a [ChoiceRow]: a picture with its name below.
class ChoiceItem {
  const ChoiceItem({
    required this.id,
    required this.name,
    required this.art,
    this.selected = false,
    this.onTap,
    this.userIndex,
    this.onRename,
    this.onDelete,
    this.semanticLabel,
  });

  final String id;
  final String name;
  final Widget art;
  final bool selected;
  final VoidCallback? onTap;

  /// Index among the user's own images (they sit last in the row and can be
  /// moved by long press and drag); null for a fixed tile.
  final int? userIndex;
  final VoidCallback? onRename, onDelete;
  final String? semanticLabel;
}

/// One horizontally scrolling row of picture tiles. Tiles with a [userIndex]
/// are reorderable (long press, then drag) and have a "more" menu with rename
/// and delete.
class ChoiceRow extends StatefulWidget {
  const ChoiceRow({
    super.key,
    required this.items,
    required this.artSize,
    this.onReorderUser,
    this.enabled = true,
  });

  final List<ChoiceItem> items;
  final Size artSize;
  final bool enabled;

  /// `(from, to)` are indexes among the user's images.
  final void Function(int from, int to)? onReorderUser;

  @override
  State<ChoiceRow> createState() => _ChoiceRowState();
}

class _ChoiceRowState extends State<ChoiceRow> {
  // The dropped order, shown until the stored list reloads (else the tile
  // jumps back for the length of the write).
  List<String>? _order;

  @override
  void didUpdateWidget(ChoiceRow old) {
    super.didUpdateWidget(old);
    if (!listEquals(
      [for (final i in old.items) i.id],
      [for (final i in widget.items) i.id],
    )) {
      _order = null;
    }
  }

  List<ChoiceItem> get _items {
    final o = _order;
    if (o == null) return widget.items;
    final byId = {for (final i in widget.items) i.id: i};
    return [for (final id in o) ?byId[id]];
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final offset = items.indexWhere((i) => i.userIndex != null);
    final users = offset < 0 ? 0 : items.length - offset;
    return SizedBox(
      height: widget.artSize.height + 50,
      child: ReorderableListView(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        padding: EdgeInsets.zero,
        onReorderItem: (o, n) {
          if (offset < 0 || o < offset) return;
          final to = (n - offset).clamp(0, users - 1);
          final from = o - offset;
          if (from == to) return;
          final ids = [for (final i in items) i.id];
          ids.insert(offset + to, ids.removeAt(o));
          setState(() => _order = ids);
          widget.onReorderUser?.call(from, to);
        },
        children: [
          for (final (i, it) in items.indexed)
            ReorderableDelayedDragStartListener(
              key: ValueKey(it.id),
              index: i,
              enabled: widget.enabled && it.userIndex != null,
              child: _tile(context, it),
            ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, ChoiceItem it) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final on = it.selected;
    final menu = it.onRename != null || it.onDelete != null;
    final tap = widget.enabled ? it.onTap : null;
    return Padding(
      padding: const EdgeInsets.only(right: KkjTokens.spacing2),
      child: Semantics(
        selected: on,
        button: true,
        enabled: widget.enabled,
        label: it.semanticLabel ?? it.name,
        excludeSemantics: true,
        onTap: tap,
        customSemanticsActions: {
          if (it.onRename != null)
            CustomSemanticsAction(label: l.customRename): it.onRename!,
          if (it.onDelete != null)
            CustomSemanticsAction(label: l.customDelete): it.onDelete!,
        },
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(KkjTokens.roundedSm),
          child: Padding(
            padding: const EdgeInsets.all(KkjTokens.spacing1),
            child: SizedBox(
              width: widget.artSize.width + 4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      Container(
                        width: widget.artSize.width + 4,
                        height: widget.artSize.height + 4,
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: on
                                ? Kk.colorAccent
                                : Kk.componentsInputBorder,
                            width: on ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(
                            KkjTokens.roundedSm,
                          ),
                        ),
                        child: SizedBox.fromSize(
                          size: widget.artSize,
                          child: it.art,
                        ),
                      ),
                      if (menu && widget.enabled)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: SizedBox.square(
                            dimension: 28,
                            child: PopupMenuButton<String>(
                              tooltip: l.customMore,
                              iconSize: 18,
                              padding: EdgeInsets.zero,
                              icon: const DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(0xCCFFFFFF),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.more_vert,
                                  size: 18,
                                  color: Colors.black87,
                                ),
                              ),
                              onSelected: (v) =>
                                  (v == 'rename' ? it.onRename : it.onDelete)
                                      ?.call(),
                              itemBuilder: (_) => [
                                if (it.onRename != null)
                                  PopupMenuItem(
                                    value: 'rename',
                                    child: Text(l.customRename),
                                  ),
                                if (it.onDelete != null)
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(l.customDelete),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: KkjTokens.spacing1),
                  Text(
                    it.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The add tile: a plus, first in its row.
ChoiceItem addChoice(String label, VoidCallback? onTap) => ChoiceItem(
  id: 'add',
  name: label,
  art: const Center(child: Icon(Icons.add)),
  onTap: onTap,
);

/// A titled [ChoiceRow].
class ChoiceSection extends StatelessWidget {
  const ChoiceSection({super.key, required this.title, required this.row});
  final String title;
  final Widget row;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: KkjTokens.spacing2),
      row,
    ],
  );
}

/// Size of a page preview whose long side is [long] (A4 proportions).
Size paperPreviewSize(bool landscape, {double long = 132}) {
  const w = 595.0, h = 842.0;
  return landscape ? Size(long, long * w / h) : Size(long * w / h, long);
}

/// The page [kind] (pattern) on [paper], scaled to fit the parent.
class PaperPreview extends StatelessWidget {
  const PaperPreview({
    super.key,
    required this.kind,
    required this.paper,
    required this.landscape,
  });
  final String kind, paper;
  final bool landscape;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PreviewPainter(
      kind,
      landscape ? 842.0 : 595.0,
      landscape ? 595.0 : 842.0,
      paper,
    ),
  );
}

/// Paints the `page.background` rule scaled to the preview. Hairlines are kept
/// at least one logical pixel so they stay visible at thumbnail size.
class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.kind, this.pageW, this.pageH, this.paper);
  final String kind;
  final String paper;
  final double pageW, pageH;

  static Color _hex(String h) =>
      Color(0xFF000000 | int.parse(h.substring(1), radix: 16));

  @override
  void paint(Canvas canvas, Size size) {
    final bg = pageBackground(kind, pageW, pageH, paper);
    final k = size.width / pageW;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = _hex(bg['paper'] as String),
    );
    final line = Paint()
      ..color = _hex(bg['lineColor'] as String)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final l in bg['lines'] as List) {
      canvas.drawLine(
        Offset((l[0] as num) * k, (l[1] as num) * k),
        Offset((l[2] as num) * k, (l[3] as num) * k),
        line,
      );
    }
    final dot = Paint()..color = _hex(bg['dotColor'] as String);
    for (final d in bg['dots'] as List) {
      canvas.drawCircle(Offset((d[0] as num) * k, (d[1] as num) * k), 1, dot);
    }
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.kind != kind ||
      old.paper != paper ||
      old.pageW != pageW ||
      old.pageH != pageH;
}
