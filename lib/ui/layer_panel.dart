import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/brush_advanced.dart' show brushBlends;
import '../model/layers.dart';
import '../render/page_painter.dart';
import 'kk.dart';
import 'pen_toolbar.dart' show PenBubble, PenBubbleAnchor;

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

/// The layer panel (Epic 54): a narrow column of layer thumbnails and an add
/// button at the right edge; it does not dim the page or take the pen. A tap on
/// a thumbnail makes it active and opens its settings beside the panel.
class LayerPanel extends StatefulWidget {
  const LayerPanel({super.key, required this.host});
  final LayerPanelHost host;

  @override
  State<LayerPanel> createState() => _LayerPanelState();
}

class _LayerPanelState extends State<LayerPanel> {
  final _cache = StrokePathCache();
  final _panelKey = GlobalKey();
  final _tileKeys = <String, GlobalKey>{};
  // Per layer: the inputs the thumbnail page was built from. Same inputs (by
  // identity) give the same map, so PagePainter does not repaint.
  final _thumbs = <String, ({List<Object?> sig, Map<String, dynamic> page})>{};

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  Map<String, dynamic> _thumbOf(
    Map<String, dynamic> page,
    List<Map<String, dynamic>> lay,
    String id,
  ) {
    final els = page['elements'] as List;
    final mine = [
      for (final e in els)
        if (e is Map && layerOf(lay, e) == id) e,
    ];
    final sig = <Object?>[
      page['width'],
      page['height'],
      page['background'],
      page['paper'],
      ...mine,
    ];
    final prev = _thumbs[id];
    if (prev != null && prev.sig.length == sig.length) {
      var same = true;
      for (var i = 0; same && i < sig.length; i++) {
        same = identical(prev.sig[i], sig[i]);
      }
      if (same) return prev.page;
    }
    final t = {
      for (final e in page.entries)
        if (e.key != 'layers') e.key: e.value,
      'elements': mine,
    };
    _thumbs[id] = (sig: sig, page: t);
    return t;
  }

  void _open(String id) {
    final h = widget.host;
    h.onActive(id);
    Rect rect(GlobalKey k) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      return box != null && box.attached
          ? box.localToGlobal(Offset.zero) & box.size
          : Rect.zero;
    }

    showDialog<void>(
      context: context,
      useSafeArea: false, // the bubble is placed in window coordinates
      barrierColor: Colors.transparent,
      builder: (_) => _LayerSettings(
        host: h,
        id: id,
        anchor: () => PenBubbleAnchor(
          rect(_tileKeys[id] ?? _panelKey),
          rect(_panelKey),
          vertical: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = widget.host;
    return ListenableBuilder(
      listenable: h.changed,
      builder: (context, _) {
        final page = h.page();
        final lay = pageLayers(page);
        final n = lay.length;
        final ai = lay.indexWhere((l) => l['id'] == h.active());
        final act = ai < 0 ? n - 1 : ai;
        final w = (page['width'] as num).toDouble();
        final ph = (page['height'] as num).toDouble();
        final theme = Theme.of(context);
        _thumbs.removeWhere((k, _) => !lay.any((l) => l['id'] == k));

        Widget rowOf(int d) {
          final i = n - 1 - d;
          final l = lay[i];
          final id = l['id'] as String;
          final label = layerLabel(l10n, l, i);
          final visible = l['visible'] == true;
          final isActive = i == act;
          final pct = ((l['opacity'] as num).toDouble() * 100).round();
          const tw = 56.0;
          final th = (tw * ph / w).clamp(24.0, 72.0);
          return Semantics(
            key: ValueKey(id),
            container: true,
            selected: isActive,
            label: isActive ? '$label, ${l10n.layerActive}' : label,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: InkWell(
                key: _tileKeys.putIfAbsent(id, GlobalKey.new),
                onTap: () => _open(id),
                child: SizedBox(
                  width: tw,
                  height: th,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ExcludeSemantics(
                          child: RepaintBoundary(
                            child: DecoratedBox(
                              position: DecorationPosition.foreground,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: isActive
                                      ? theme.colorScheme.primary
                                      : theme.dividerColor,
                                  width: isActive ? 2 : 1,
                                ),
                              ),
                              child: CustomPaint(
                                painter: PagePainter(
                                  page: _thumbOf(page, lay, id),
                                  cache: _cache,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Kk.componentsPopoverBackground.withValues(
                              alpha: 0.75,
                            ),
                            borderRadius: const BorderRadius.only(
                              bottomLeft: Radius.circular(6),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Semantics(
                                button: true,
                                label: visible
                                    ? l10n.layerHide
                                    : l10n.layerShow,
                                excludeSemantics: true,
                                onTap: () => h.onVisible(id, !visible),
                                child: InkResponse(
                                  onTap: () => h.onVisible(id, !visible),
                                  radius: 20,
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: Icon(
                                      visible
                                          ? Icons.visibility
                                          : Icons.visibility_off,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                              ExcludeSemantics(
                                child: Text(
                                  '$pct',
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Material(
          key: _panelKey,
          color: Kk.componentsPopoverBackground,
          elevation: 6,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              KkjLight.componentsPopoverRounded,
            ),
          ),
          child: SizedBox(
            width: 72,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                IconButton(
                  tooltip: l10n.layerAdd,
                  icon: const Icon(Icons.add),
                  onPressed: h.onAdd,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One layer's settings in a speech bubble beside the panel: name (edited in
/// place), blend, opacity, duplicate, merge down, delete. It follows the host's
/// changes, so an undo shows here too.
class _LayerSettings extends StatefulWidget {
  const _LayerSettings({
    required this.host,
    required this.id,
    required this.anchor,
  });
  final LayerPanelHost host;
  final String id;
  final PenBubbleAnchor Function() anchor;

  @override
  State<_LayerSettings> createState() => _LayerSettingsState();
}

class _LayerSettingsState extends State<_LayerSettings> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  bool _init = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commitName();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _current() {
    for (final l in pageLayers(widget.host.page())) {
      if (l['id'] == widget.id) return '${l['name'] ?? ''}';
    }
    return '';
  }

  void _commitName() {
    if (_name.text != _current()) widget.host.onRename(widget.id, _name.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = widget.host;
    final id = widget.id;
    return PenBubble(
      anchor: widget.anchor,
      leftHanded: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: ListenableBuilder(
          listenable: h.changed,
          builder: (context, _) {
            final lay = pageLayers(h.page());
            final i = lay.indexWhere((l) => l['id'] == id);
            if (i < 0) {
              // The layer is gone (delete, merge, undo): close.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) Navigator.of(context).maybePop();
              });
              return const SizedBox.shrink();
            }
            final l = lay[i];
            if (!_init) {
              _init = true;
              _name.text = '${l['name'] ?? ''}';
            }
            final op = (l['opacity'] as num).toDouble();
            final pct = (op * 100).round();
            final blend = l['blend'] as String? ?? 'normal';
            Widget action(IconData icon, String tip, VoidCallback? f) =>
                IconButton(tooltip: tip, icon: Icon(icon), onPressed: f);
            return Padding(
              padding: const EdgeInsets.all(KkjLight.componentsPopoverPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    focusNode: _focus,
                    maxLength: layerNameMax,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      hintText: layerLabel(l10n, l, i),
                      labelText: l10n.layerRename,
                    ),
                    onSubmitted: (_) => _commitName(),
                    onTapOutside: (_) => _focus.unfocus(),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    container: true,
                    label: l10n.brushBlend,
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
                  _OpacityEdit(
                    key: ValueKey('op-$id'),
                    value: op,
                    label: l10n.layerOpacity(pct),
                    onChanged: (v) => h.onOpacity(id, v),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      action(
                        Icons.copy_all_outlined,
                        l10n.layerDuplicate,
                        () => h.onDuplicate(id),
                      ),
                      action(
                        Icons.vertical_align_bottom,
                        l10n.layerMergeDown,
                        i == 0 ? null : () => h.onMerge(id),
                      ),
                      action(
                        Icons.delete_outline,
                        l10n.layerDelete,
                        () => h.onDelete(id),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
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
