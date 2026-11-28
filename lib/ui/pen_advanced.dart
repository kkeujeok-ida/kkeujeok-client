import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/brush.dart';
import '../model/brush_preset.dart';
import '../model/curve.dart';
import '../model/ids.dart';
import '../model/pressure_curve.dart';
import '../model/pen.dart';
import '../model/tool_visibility.dart';
import '../storage/brush_file.dart';
import 'brush_stamp_settings.dart';
import 'export_save.dart';
import 'snack.dart';
import 'curve_editor.dart';
import 'kk.dart';
import 'providers.dart';

/// Palette swatch edge (spec/brush.md "Sizes").
const paletteSwatch = 33.0;

/// The hit cell of a swatch: the gap to the next one is 4 dp, sideways and down.
const paletteCell = paletteSwatch + 4;

/// Switch scale: about 0.75 x the Material size; the row stays 48 dp high.
const switchScale = 0.75;

/// A labelled switch row, the whole 36 dp row taps (spec/brush.md "Sizes").
class PenSwitchRow extends StatelessWidget {
  const PenSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    toggled: value,
    onTap: () => onChanged(!value),
    excludeSemantics: true,
    child: InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            IgnorePointer(
              child: Transform.scale(
                scale: switchScale,
                alignment: Alignment.centerRight,
                child: Switch(value: value, onChanged: onChanged),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Advanced brush settings (spec/brush.md "Advanced settings layout"): one
/// block per curve (switch, title, graph), always open, in one column below
/// the basic settings. The result is stored on the pen as a sparse `brush`;
/// strokes already drawn keep theirs. A switch only adds its name to
/// `brush.curvesOff`; the points stay.
class PenAdvancedPanel extends ConsumerWidget {
  const PenAdvancedPanel({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final slots = ref.watch(penSlotsProvider);
    final i = index.clamp(0, slots.length - 1);
    final pen = slots[i];
    final b = brushResolve(pen.tool, pen.brush);
    // Read the latest pen: a touch on a switched-off graph turns it on and the
    // same gesture edits it, two writes in one frame.
    void set(Map<String, Object?> patch) {
      final cur = ref.read(penSlotsProvider);
      final p = cur[i.clamp(0, cur.length - 1)];
      ref
          .read(penSlotsProvider.notifier)
          .setBrush(i, patchBrush(p.tool, p.brush, patch));
    }

    final off = curvesOff(pen.brush);
    // Old tiltTarget/tiltCurve read as the two tilt curves, ignoring the switch.
    final legacy = brushLegacyTilt({
      if (pen.brush != null) ...pen.brush!,
      'curvesOff': <String>[],
    });
    final brush = pen.brush;
    final stored = {
      'pressure': validCurve(brush?['pressureCurve']),
      'sizeTilt': legacy.sizeTiltCurve,
      'opacityPressure': opacityPressureCurve(brush),
      'opacityTilt': legacy.opacityTiltCurve,
      'densityPressure': validCurve(brush?['densityPressureCurve']),
    };
    const press = [
      [0.0, 0.0],
      [1.0, 1.0],
    ];
    const flat = [
      [0.0, 1.0],
      [1.0, 1.0],
    ];

    Widget block(
      String name,
      String field,
      String title,
      CurveMode mode,
      CurveLabels labels,
    ) {
      final curve = stored[name];
      final on = curve != null && !off.contains(name);
      final start = mode == CurveMode.tilt ? flat : press;
      void turnOn() {
        if (on) return;
        final rest = [
          for (final s in curvesOff(ref.read(penSlotsProvider)[i].brush))
            if (s != name) s,
        ];
        set({
          'curvesOff': rest.isEmpty ? null : rest,
          if (curve == null) field: start,
        });
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PenSwitchRow(
            label: title,
            value: on,
            onChanged: (v) => v
                ? turnOn()
                : set({
                    'curvesOff': [...off, name],
                  }),
          ),
          Opacity(
            opacity: on ? 1 : 0.45,
            child: CurveEditor(
              curve: PressureCurve.fromCurve(editPoints(curve) ?? start),
              pad: false,
              onTouch: turnOn,
              onChanged: (c) => set({field: c.points}),
              labels: labels,
            ),
          ),
        ],
      );
    }

    CurveLabels labels(String title, String input, String output) => (
      graph: title,
      input: input,
      output: output,
      pad: '',
      add: '',
      remove: '',
      reset: '',
    );

    final highlighter = pen.tool == 'highlighter';
    final blocks = pen.tool == 'tape'
        ? <Widget>[]
        : [
            block(
              'pressure',
              'pressureCurve',
              l10n.brushCurvePressure,
              CurveMode.pressure,
              labels(
                l10n.brushCurvePressure,
                l10n.pressureCurveIn,
                l10n.pressureCurveOut,
              ),
            ),
            if (!highlighter) ...[
              block(
                'sizeTilt',
                'sizeTiltCurve',
                l10n.brushCurveSizeTilt,
                CurveMode.tilt,
                labels(
                  l10n.brushCurveSizeTilt,
                  l10n.tiltCurveIn,
                  l10n.tiltCurveOut,
                ),
              ),
              block(
                'opacityPressure',
                'opacityPressureCurve',
                l10n.brushCurveOpacityPressure,
                CurveMode.pressure,
                labels(
                  l10n.brushCurveOpacityPressure,
                  l10n.opacityCurveIn,
                  l10n.opacityCurveOut,
                ),
              ),
              block(
                'opacityTilt',
                'opacityTiltCurve',
                l10n.brushCurveOpacityTilt,
                CurveMode.tilt,
                labels(
                  l10n.brushCurveOpacityTilt,
                  l10n.tiltCurveIn,
                  l10n.opacityCurveOut,
                ),
              ),
              if (b.texture == 'pencil')
                block(
                  'densityPressure',
                  'densityPressureCurve',
                  l10n.brushCurveDensityPressure,
                  CurveMode.pressure,
                  labels(
                    l10n.brushCurveDensityPressure,
                    l10n.opacityCurveIn,
                    l10n.brushDensity,
                  ),
                ),
            ],
          ];
    return Semantics(
      container: true,
      label: l10n.brushAdvanced,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Two curves a row.
          for (var k = 0; k < blocks.length; k += 2) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: blocks[k]),
                const SizedBox(width: KkjTokens.spacing4),
                Expanded(
                  child: k + 1 < blocks.length
                      ? blocks[k + 1]
                      : const SizedBox(),
                ),
              ],
            ),
            // Room between graphs: a drag that misses a graph can scroll.
            const SizedBox(height: KkjTokens.spacing5),
          ],
          BrushStampSettings(index: index),
        ],
      ),
    );
  }
}

/// What opens beside the pen bubble: the advanced curves in a card that
/// scrolls up and down, two curves a row, and the presets in one column.
class PenAdvancedSide extends StatefulWidget {
  const PenAdvancedSide({super.key, required this.index});

  final int index;

  @override
  State<PenAdvancedSide> createState() => _PenAdvancedSideState();
}

class _PenAdvancedSideState extends State<PenAdvancedSide> {
  final _scroll = ScrollController();
  int get index => widget.index;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const presets = 132.0, gap = 8.0;
      final room = c.maxWidth.isFinite ? c.maxWidth : 520.0;
      final card = (room - presets - gap).clamp(
        0.0,
        376.0,
      ); // 360 + the right gutter
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: card,
            child: Material(
              color: Kk.componentsPopoverBackground,
              elevation: 6,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  KkjLight.componentsPopoverRounded,
                ),
              ),
              child: Scrollbar(
                thumbVisibility: true,
                controller: _scroll,
                child: SingleChildScrollView(
                  controller: _scroll,
                  // A wider right edge: a place to grab the scroll without
                  // touching a slider or graph (Story 52.2).
                  padding: const EdgeInsets.fromLTRB(
                    KkjLight.componentsPopoverPadding,
                    KkjLight.componentsPopoverPadding,
                    KkjLight.componentsPopoverPadding + 16,
                    KkjLight.componentsPopoverPadding,
                  ),
                  child: PenAdvancedPanel(index: index),
                ),
              ),
            ),
          ),
          const SizedBox(width: gap),
          SizedBox(
            width: presets,
            child: Material(
              type: MaterialType.transparency,
              child: PenPresets(index: index),
            ),
          ),
        ],
      );
    },
  );
}

/// The brush library alone, beside the pen bubble (Story 53.5): the presets
/// with their save, import and export.
class PenLibrarySide extends StatelessWidget {
  const PenLibrarySide({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 132,
    child: Material(
      type: MaterialType.transparency,
      child: PenPresets(index: index),
    ),
  );
}

/// The "save" label and one label per saved preset, outside the popover
/// (Story 25.11). Tap applies a preset to the slot; long press (or the
/// screen-reader actions) renames or deletes it.
class PenPresets extends ConsumerStatefulWidget {
  const PenPresets({super.key, required this.index});

  final int index;

  @override
  ConsumerState<PenPresets> createState() => _PenPresetsState();
}

class _PenPresetsState extends ConsumerState<PenPresets> {
  late List<BrushPreset> _presets = ref
      .read(penSlotsStoreProvider)
      .readPresets();

  void _setPresets(List<BrushPreset> l) {
    setState(() => _presets = l);
    ref.read(penSlotsStoreProvider).writePresets(l);
  }

  Future<String?> _askName(String initial) {
    final l10n = AppLocalizations.of(context);
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: maxPresetName,
          decoration: InputDecoration(hintText: l10n.brushPresetName),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(l10n.brushPresetSave),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final slots = ref.read(penSlotsProvider);
    final pen = slots[widget.index.clamp(0, slots.length - 1)];
    final name = await _askName('');
    if (name == null || !mounted) return;
    final p = presetOf(newId(), name, pen);
    if (p == null || _presets.length >= maxPresets) return;
    _setPresets([..._presets, p]);
  }

  void _say(String t) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(appSnackBar(content: Text(t)));

  /// The brush of the selected slot as a `.kkjbrush` file, saved on the device, then offered to share.
  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final slots = ref.read(penSlotsProvider);
    final pen = slots[widget.index.clamp(0, slots.length - 1)];
    try {
      final bytes = await buildBrushFile(
        name: pen.tool,
        tool: pen.tool,
        brush: pen.brush ?? <String, Object?>{},
        store: ref.read(assetStoreProvider),
      );
      if (bytes == null) return _say(l10n.brushFileExportFailed);
      final dir = await ref.read(exportDirProvider)();
      final f = File('${dir.path}/${pen.tool}.kkjbrush');
      await f.writeAsBytes(bytes, flush: true);
      // Saved on the device first; sharing is the notice's own button.
      await saveThenOfferShare(
        messenger: ScaffoldMessenger.maybeOf(context),
        l10n: l10n,
        file: f,
        mime: 'application/octet-stream',
        save: ref.read(deviceSaverProvider),
        share: (f) => ref.read(noteFilesSharerProvider)([f]),
      );
    } catch (_) {
      if (mounted) _say(l10n.brushFileExportFailed);
    }
  }

  /// A picked brush file becomes a new preset; a bad file says why and changes nothing.
  Future<void> _import() async {
    final l10n = AppLocalizations.of(context);
    final f = await FilePicker.pickFile(type: FileType.any);
    final path = f?.path;
    if (path == null || !mounted) return;
    if (_presets.length >= maxPresets) return _say(l10n.brushFileFull);
    final r = await importBrushFile(
      await File(path).readAsBytes(),
      ref.read(assetStoreProvider),
    );
    if (!mounted) return;
    final e = r.error;
    if (e != null) {
      return _say(switch (e['error']) {
        'tooLarge' => l10n.brushFileTooLarge,
        'unsupportedVersion' => l10n.brushFileNewer,
        'assetRejected' => switch (e['reason']) {
          'tooLarge' => l10n.brushImageTooLarge,
          'tooManyPixels' => l10n.brushImageTooManyPixels,
          'unreadable' => l10n.brushImageUnreadable,
          'blank' => l10n.brushImageBlank,
          _ => l10n.brushImageUnsupported,
        },
        'badAssets' ||
        'tooManyAssets' ||
        'assetMissing' ||
        'hashMismatch' ||
        'storeFailed' => l10n.brushFileAssetBad,
        _ => l10n.brushFileInvalid,
      });
    }
    for (final h in r.assets) {
      ref.read(assetSyncProvider).markLocal(h);
    }
    // An unknown tool is read as a pen; the brush keeps what it has.
    final tool = penTools.contains(r.tool) ? r.tool! : 'pen';
    final d = defaultPenOf(tool);
    final p = presetOf(
      newId(),
      (r.name ?? '').trim().isEmpty ? tool : r.name!,
      Pen(
        tool: tool,
        color: d.color,
        width: d.width,
        usePressure: d.usePressure,
        brush: r.brush!.isEmpty ? null : r.brush,
      ),
    );
    if (p == null) return;
    _setPresets([..._presets, p]);
    _say(l10n.brushFileImported);
  }

  Future<void> _rename(BrushPreset p) async {
    final name = await _askName(p.name);
    if (name == null || name.trim().isEmpty || !mounted) return;
    final n = name.trim();
    _setPresets([
      for (final q in _presets)
        if (q.id == p.id)
          BrushPreset(
            id: q.id,
            name: n.length > maxPresetName ? n.substring(0, maxPresetName) : n,
            tool: q.tool,
            width: q.width,
            usePressure: q.usePressure,
            brush: q.brush,
          )
        else
          q,
    ]);
  }

  void _delete(BrushPreset p) => _setPresets([
    for (final q in _presets)
      if (q.id != p.id) q,
  ]);

  Future<void> _menu(BrushPreset p, Offset at) async {
    final l10n = AppLocalizations.of(context);
    final v = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
      items: [
        PopupMenuItem(value: 'rename', child: Text(l10n.brushPresetRename)),
        PopupMenuItem(value: 'delete', child: Text(l10n.brushPresetDelete)),
      ],
    );
    if (v == 'rename') await _rename(p);
    if (v == 'delete') _delete(p);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: l10n.brushPresets,
      child: SizedBox(
        width: 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ActionChip(
              shape: const StadiumBorder(),
              side: BorderSide.none,
              backgroundColor: Kk.colorAccent.withValues(alpha: 0.25),
              avatar: const Icon(Icons.add),
              label: Text(l10n.brushPresetSave),
              onPressed: _presets.length >= maxPresets ? null : _save,
            ),
            const SizedBox(height: KkjTokens.spacing1),
            Row(
              children: [
                Flexible(
                  child: ActionChip(
                    shape: const StadiumBorder(),
                    side: BorderSide.none,
                    padding: EdgeInsets.zero,
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(l10n.brushFileExport),
                    ),
                    onPressed: _export,
                  ),
                ),
                const SizedBox(width: KkjTokens.spacing1),
                Flexible(
                  child: ActionChip(
                    shape: const StadiumBorder(),
                    side: BorderSide.none,
                    padding: EdgeInsets.zero,
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(l10n.brushFileImport),
                    ),
                    onPressed: _import,
                  ),
                ),
              ],
            ),
            // A preset of a kind that is off would hide the slot.
            for (final p in _presets.where(
              (p) => !isToolOff(ref.watch(toolsOffProvider), p.tool),
            )) ...[
              const SizedBox(height: KkjTokens.spacing1),
              Semantics(
                customSemanticsActions: {
                  CustomSemanticsAction(label: l10n.brushPresetRename): () =>
                      _rename(p),
                  CustomSemanticsAction(label: l10n.brushPresetDelete): () =>
                      _delete(p),
                },
                child: GestureDetector(
                  onLongPressStart: (d) => _menu(p, d.globalPosition),
                  child: ActionChip(
                    shape: const StadiumBorder(),
                    side: BorderSide.none,
                    backgroundColor: Kk.colorAccent,
                    labelStyle: TextStyle(color: Kk.colorOnAccent),
                    label: Text(p.name),
                    onPressed: () => ref
                        .read(penSlotsProvider.notifier)
                        .applyPreset(widget.index, p),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
