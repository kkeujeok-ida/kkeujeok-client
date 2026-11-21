import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/brush_advanced.dart' show brushBlends;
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
    required this.onBlend,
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
  final void Function(String id, String blend) onBlend;
}

/// "Layer N" for a layer without a name; N counts from the bottom.
String layerLabel(AppLocalizations l10n, Map layer, int index) {
  final n = layer['name'];
  return n is String && n.isNotEmpty ? n : l10n.layerName(index + 1);
}

/// The layer panel (Epic 54): a narrow panel at the right edge that does not dim
/// the page or take the pen; the editor shows it while its layer button is on.
class LayerPanel extends StatefulWidget {
  const LayerPanel({super.key, required this.host});
  final LayerPanelHost host;

  @override
  State<LayerPanel> createState() => _LayerPanelState();
}

class _LayerPanelState extends State<LayerPanel> {
  final _cache = StrokePathCache();
  String? _opOpen; // the layer whose opacity slider and field are open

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
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(l10n.cancel),
          ),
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
          final op = (l['opacity'] as num).toDouble();
          final pct = (op * 100).round();
          final blend = l['blend'] as String? ?? 'normal';
          return Semantics(
            key: ValueKey(id),
            container: true,
            selected: isActive,
            label: isActive ? '$label, ${l10n.layerActive}' : label,
            child: InkWell(
              onTap: () => h.onActive(id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        ExcludeSemantics(
                          child: SizedBox(
                            width: 36,
                            height: 36 * ph / w > 52 ? 52 : 36 * ph / w,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: isActive
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).dividerColor,
                                ),
                              ),
                              child: CustomPaint(
                                painter: PagePainter(
                                  page: thumb,
                                  cache: _cache,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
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
                        ),
                        IconButton(
                          constraints: _hit,
                          tooltip: visible ? l10n.layerHide : l10n.layerShow,
                          icon: Icon(
                            visible ? Icons.visibility : Icons.visibility_off,
                          ),
                          onPressed: () => h.onVisible(id, !visible),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const SizedBox(width: 44),
                        Expanded(
                          child: Semantics(
                            container: true,
                            label: '${l10n.brushBlend}: $label',
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isDense: true,
                                isExpanded: true,
                                value: brushBlends.containsKey(blend)
                                    ? blend
                                    : 'normal',
                                onChanged: (b) {
                                  if (b != null) h.onBlend(id, b);
                                },
                                items: [
                                  for (final b in brushBlends.keys)
                                    DropdownMenuItem(
                                      value: b,
                                      child: Text(_blendName(l10n, b)),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: l10n.layerOpacity(pct),
                          excludeSemantics: true,
                          onTap: () => setState(
                            () => _opOpen = _opOpen == id ? null : id,
                          ),
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(52, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () => setState(
                              () => _opOpen = _opOpen == id ? null : id,
                            ),
                            child: Text('$pct%'),
                          ),
                        ),
                      ],
                    ),
                    if (_opOpen == id)
                      _OpacityEdit(
                        key: ValueKey('op-$id'),
                        value: op,
                        label: l10n.layerOpacity(pct),
                        onChanged: (v) => h.onOpacity(id, v),
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        final aid = lay[act]['id'] as String;
        return Material(
          color: Kk.componentsPopoverBackground,
          elevation: 6,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              KkjLight.componentsPopoverRounded,
            ),
          ),
          child: SizedBox(
            width: 288,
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
                        icon: const Icon(Icons.vertical_align_bottom),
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

/// The opacity of one layer: a slider and a number field (percent), each
/// applying as it changes (Story 54.2).
class _OpacityEdit extends StatefulWidget {
  const _OpacityEdit({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });
  final double value;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  State<_OpacityEdit> createState() => _OpacityEditState();
}

class _OpacityEditState extends State<_OpacityEdit> {
  late final _ctl = TextEditingController(
    text: '${(widget.value * 100).round()}',
  );

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  double?
  _drag; // the slider's own value while dragging: one undo step at its end

  void _commit(double v) {
    widget.onChanged(v.clamp(0.0, 1.0));
    setState(() => _drag = null);
  }

  void _show(double v) {
    setState(() => _drag = v);
    _ctl.text = '${(v.clamp(0.0, 1.0) * 100).round()}';
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Slider(
          value: (_drag ?? widget.value).clamp(0.0, 1.0),
          divisions: 100,
          label: '${((_drag ?? widget.value) * 100).round()}%',
          semanticFormatterCallback: (_) => widget.label,
          onChanged: _show,
          onChangeEnd: _commit,
        ),
      ),
      SizedBox(
        width: 56,
        child: TextField(
          controller: _ctl,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.end,
          maxLength: 3,
          decoration: const InputDecoration(
            counterText: '',
            isDense: true,
            suffixText: '%',
          ),
          onSubmitted: (t) {
            final n = int.tryParse(t);
            if (n != null) {
              _show(n.clamp(0, 100) / 100);
              _commit(n.clamp(0, 100) / 100);
            }
          },
        ),
      ),
    ],
  );
}

String _blendName(AppLocalizations l10n, String b) => switch (b) {
  'multiply' => l10n.brushBlendMultiply,
  'screen' => l10n.brushBlendScreen,
  'overlay' => l10n.brushBlendOverlay,
  'darken' => l10n.brushBlendDarken,
  'lighten' => l10n.brushBlendLighten,
  _ => l10n.brushBlendNormal,
};
