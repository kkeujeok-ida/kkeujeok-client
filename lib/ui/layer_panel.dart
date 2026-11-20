import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/layers.dart';
import '../render/page_painter.dart';
import 'kk.dart';

/// What the layer panel (Story 37.4) asks of the editor. The editor applies
/// the ops (undo, save) and calls [changed] listeners so the panel redraws.
class LayerPanelHost {
  LayerPanelHost({
    required this.changed,
    required this.page,
    required this.active,
    required this.onActive,
    required this.onAdd,
    required this.onDuplicate,
    required this.onMerge,
    required this.onDelete,
    required this.onRename,
    required this.onMove,
    required this.onVisible,
    required this.onOpacity,
  });

  final Listenable changed;

  /// The page the panel is about, as it is now.
  final Map<String, dynamic> Function() page;
  final String Function() active;
  final void Function(String id) onActive, onDuplicate, onMerge, onDelete;
  final VoidCallback onAdd;
  final void Function(String id, String name) onRename;

  /// [index]: the new place from the bottom (0 = bottom).
  final void Function(String id, int index) onMove;
  final void Function(String id, bool visible) onVisible;
  final void Function(String id, double opacity) onOpacity;
}

/// "Layer N" for a layer without a name; N counts from the bottom.
String layerLabel(AppLocalizations l10n, Map layer, int index) {
  final n = layer['name'];
  return n is String && n.isNotEmpty ? n : l10n.layerName(index + 1);
}

Future<void> showLayerPanel(BuildContext context, LayerPanelHost host) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Kk.componentsPopoverBackground,
      builder: (_) => _LayerPanel(host: host),
    );

class _LayerPanel extends StatefulWidget {
  const _LayerPanel({required this.host});
  final LayerPanelHost host;

  @override
  State<_LayerPanel> createState() => _LayerPanelState();
}

class _LayerPanelState extends State<_LayerPanel> {
  final _cache = StrokePathCache();

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  static const _hit = BoxConstraints.tightFor(
    width: KkjTokens.spacingHitMinAndroid,
    height: KkjTokens.spacingHitMinAndroid,
  );

  Future<void> _rename(String id, String current) async {
    final l10n = AppLocalizations.of(context);
    final ctl = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.layerRename),
        content: TextField(
          controller: ctl,
          autofocus: true,
          maxLength: layerNameMax,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          onSubmitted: (v) => Navigator.pop(c, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(c, ctl.text),
            child: Text(l10n.layerRename),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (name != null) widget.host.onRename(id, name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = widget.host;
    return ListenableBuilder(
      listenable: h.changed,
      builder: (context, _) {
        final page = h.page();
        final layers = pageLayers(page);
        final n = layers.length;
        final activeId = h.active();
        final ai = layers.indexWhere((l) => l['id'] == activeId);
        final act = ai < 0 ? n - 1 : ai;
        final w = (page['width'] as num).toDouble();
        final ph = (page['height'] as num).toDouble();
        final els = page['elements'] as List;
        final lay = layers; // bottom first; shown top first
        Widget rowOf(int d) {
          final i = n - 1 - d;
          final l = lay[i];
          final id = l['id'] as String;
          final label = layerLabel(l10n, l, i);
          final visible = l['visible'] == true;
          final isActive = i == act;
          final thumb = {
            for (final e in page.entries)
              if (e.key != 'layers') e.key: e.value,
            'elements': [
              for (final e in els)
                if (e is Map && layerOf(lay, e) == id) e,
            ],
          };
          return Semantics(
            key: ValueKey(id),
            container: true,
            selected: isActive,
            label: isActive ? '$label, ${l10n.layerActive}' : label,
            child: InkWell(
              onTap: () => h.onActive(id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: SizedBox(
                        width: 44,
                        height: 44 * ph / w > 64 ? 64 : 44 * ph / w,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isActive
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).dividerColor,
                            ),
                          ),
                          child: CustomPaint(
                            painter: PagePainter(page: thumb, cache: _cache),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            button: true,
                            label: '${l10n.layerSelect}: $label',
                            excludeSemantics: true,
                            onTap: () => h.onActive(id),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                decoration: isActive
                                    ? TextDecoration.underline
                                    : null,
                                fontWeight: isActive ? FontWeight.w600 : null,
                              ),
                            ),
                          ),
                          _OpacitySlider(
                            key: ValueKey('op-$id'),
                            value: (l['opacity'] as num).toDouble(),
                            label: l10n.layerOpacity(
                              ((l['opacity'] as num) * 100).round(),
                            ),
                            onEnd: (v) => h.onOpacity(id, v),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      constraints: _hit,
                      tooltip: visible ? l10n.layerHide : l10n.layerShow,
                      icon: Icon(
                        visible ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => h.onVisible(id, !visible),
                    ),
                    IconButton(
                      constraints: _hit,
                      tooltip: l10n.layerMoveUp,
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: i == n - 1 ? null : () => h.onMove(id, i + 1),
                    ),
                    IconButton(
                      constraints: _hit,
                      tooltip: l10n.layerMoveDown,
                      icon: const Icon(Icons.arrow_downward),
                      onPressed: i == 0 ? null : () => h.onMove(id, i - 1),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final aid = lay[act]['id'] as String;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.layers,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.layerAdd,
                        icon: const Icon(Icons.add),
                        onPressed: h.onAdd,
                      ),
                      IconButton(
                        tooltip: l10n.layerDuplicate,
                        icon: const Icon(Icons.copy_all_outlined),
                        onPressed: () => h.onDuplicate(aid),
                      ),
                      IconButton(
                        tooltip: l10n.layerMergeDown,
                        icon: const Icon(Icons.merge_type),
                        onPressed: act == 0 ? null : () => h.onMerge(aid),
                      ),
                      IconButton(
                        tooltip: l10n.layerRename,
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            _rename(aid, '${lay[act]['name'] ?? ''}'),
                      ),
                      IconButton(
                        tooltip: l10n.layerDelete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => h.onDelete(aid),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    itemCount: n,
                    onReorderItem: (from, to) {
                      if (to == from) return;
                      h.onMove(lay[n - 1 - from]['id'] as String, n - 1 - to);
                    },
                    itemBuilder: (_, d) => ReorderableDelayedDragStartListener(
                      key: ValueKey(lay[n - 1 - d]['id']),
                      index: d,
                      child: rowOf(d),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OpacitySlider extends StatefulWidget {
  const _OpacitySlider({
    super.key,
    required this.value,
    required this.label,
    required this.onEnd,
  });
  final double value;
  final String label;
  final ValueChanged<double> onEnd;

  @override
  State<_OpacitySlider> createState() => _OpacitySliderState();
}

class _OpacitySliderState extends State<_OpacitySlider> {
  double? _drag;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 28,
    child: Slider(
      value: (_drag ?? widget.value).clamp(0.0, 1.0),
      divisions: 100,
      label: '${((_drag ?? widget.value) * 100).round()}%',
      semanticFormatterCallback: (_) => widget.label,
      onChanged: (v) => setState(() => _drag = v),
      onChangeEnd: (v) {
        setState(() => _drag = null);
        widget.onEnd(v);
      },
    ),
  );
}
