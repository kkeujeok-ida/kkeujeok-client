import 'dart:io' show File;

import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/brush.dart';
import '../model/brush_advanced.dart';
import '../model/number.dart';
import '../render/pencil_texture.dart' show customTipKind, stampKinds;
import '../storage/brush_image_import.dart';
import 'kk.dart';
import 'providers.dart';
import 'snack.dart';

/// Tip and texture images, spacing, scatter, rotation, jitter and the
/// stabilizer (spec/brush-advanced.md): every change is written to the pen's
/// sparse `brush` at once, so the preview and the next stroke use it.
class BrushStampSettings extends ConsumerWidget {
  const BrushStampSettings({super.key, required this.index});

  final int index;

  Future<void> _import(BuildContext context, WidgetRef ref, bool tip) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    void say(String t) => messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(appSnackBar(content: Text(t)));
    // The device's own gallery opens first, not Google Drive (Story 53.4); the
    // file is the original, so the alpha of a PNG or WebP stays.
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    final path = f?.path;
    if (path == null) return;
    final r = await importBrushImage(
      await File(path).readAsBytes(),
      ref.read(assetStoreProvider),
    );
    final hash = r.hash;
    if (hash == null) {
      say(switch (r.error) {
        BrushImportError.tooLarge => l10n.brushImageTooLarge,
        BrushImportError.tooManyPixels => l10n.brushImageTooManyPixels,
        BrushImportError.unreadable => l10n.brushImageUnreadable,
        BrushImportError.blank => l10n.brushImageBlank,
        BrushImportError.storeFailed => l10n.brushImageStoreFailed,
        _ => l10n.brushImageUnsupported,
      });
      return;
    }
    ref.read(assetSyncProvider).markLocal(hash);
    final cur = ref.read(penSlotsProvider);
    final i = index.clamp(0, cur.length - 1);
    final pen = cur[i];
    final old = pen.brush?['tip'];
    await ref
        .read(penSlotsProvider.notifier)
        .setBrush(
          i,
          patchBrush(pen.tool, pen.brush, {
            if (tip)
              'tip': {
                if (old is Map) ...old.cast<String, Object?>(),
                'asset': hash,
              }
            else
              'texture': 'asset:$hash',
          }),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final slots = ref.watch(penSlotsProvider);
    final i = index.clamp(0, slots.length - 1);
    final pen = slots[i];
    void set(Map<String, Object?> patch) {
      final cur = ref.read(penSlotsProvider);
      final p = cur[i.clamp(0, cur.length - 1)];
      ref
          .read(penSlotsProvider.notifier)
          .setBrush(i, patchBrush(p.tool, p.brush, patch));
    }

    final a = brushAdvanced(pen.tool, pen.brush);
    final tool = pen.tool;
    final shaped = tool != 'highlighter' && tool != 'tape' && tool != 'marker';
    final grainTool =
        shaped && (!stampKinds.containsKey(tool) || tool == 'pencil');
    final tip = a.tip;
    final tex = a.texture;
    final stamped =
        shaped &&
        (tip != null ||
            (stampKinds.containsKey(tool) && tool != 'pencil') ||
            tex.kind == 'pencil');
    final row =
        stampKinds[tool] ??
        (tip != null ? customTipKind : stampKinds['pencil']!);
    final tipMap = pen.brush?['tip'];

    void setTip(String key, Object? v, Object? dflt) {
      final m = <String, Object?>{
        if (tipMap is Map) ...tipMap.cast<String, Object?>(),
      };
      if (v == dflt) {
        m.remove(key);
      } else {
        m[key] = v;
      }
      set({'tip': m});
    }

    Widget slider(
      String label,
      double? value,
      double start,
      double min,
      double max,
      void Function(double v) onChanged,
      VoidCallback onReset, {
      int decimals = 2,
    }) => _AdvSlider(
      label: label,
      value: value,
      start: start,
      min: min,
      max: max,
      onChanged: onChanged,
      onReset: onReset,
      unsetLabel: l10n.brushValueDefault,
      resetLabel: l10n.brushResetDefault,
      decimals: decimals,
    );

    Widget imageRow(
      String label,
      bool isSet,
      bool isTip,
      VoidCallback remove,
    ) => Row(
      children: [
        Expanded(
          child: Text(
            '$label: ${isSet ? l10n.brushImageSet : l10n.brushImageNone}',
          ),
        ),
        TextButton(
          onPressed: () => _import(context, ref, isTip),
          child: Text(l10n.brushImportImage),
        ),
        if (isSet)
          IconButton(
            tooltip: l10n.brushImageRemove,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            onPressed: remove,
            icon: const Icon(Icons.close),
          ),
      ],
    );

    final blend = brushBlend(tool, pen.brush);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shaped)
          Semantics(
            container: true,
            label: l10n.brushBlend,
            // Story 52.2: only the current blend shows; the list opens on a press.
            child: Row(
              children: [
                Expanded(child: Text(l10n.brushBlend)),
                DropdownButton<String>(
                  value: brushBlends.containsKey(blend) ? blend : 'normal',
                  onChanged: (b) {
                    if (b != null) set({'blend': b == 'normal' ? null : b});
                  },
                  items: [
                    for (final b in brushBlends.keys)
                      DropdownMenuItem(
                        value: b,
                        child: Text(switch (b) {
                          'multiply' => l10n.brushBlendMultiply,
                          'screen' => l10n.brushBlendScreen,
                          'overlay' => l10n.brushBlendOverlay,
                          'darken' => l10n.brushBlendDarken,
                          'lighten' => l10n.brushBlendLighten,
                          _ => l10n.brushBlendNormal,
                        }),
                      ),
                  ],
                ),
              ],
            ),
          ),
        if (shaped)
          imageRow(
            l10n.brushTipImage,
            tip != null,
            true,
            () => set({'tip': null}),
          ),
        if (grainTool)
          imageRow(
            l10n.brushTextureImage,
            tex.kind == 'asset',
            false,
            () => set({
              'texture': null,
              'textureScale': null,
              'textureStrength': null,
            }),
          ),
        if (tip != null) ...[
          slider(
            l10n.brushTipScale,
            tip.scale == 1 ? null : tip.scale,
            1,
            0.25,
            4,
            (v) => setTip('scale', round2(v), 1.0),
            () => setTip('scale', 1.0, 1.0),
          ),
          slider(
            l10n.brushTipRotation,
            tip.rotation == 0 ? null : tip.rotation,
            0,
            0,
            360,
            (v) => setTip('rotation', round2(v), 0.0),
            () => setTip('rotation', 0.0, 0.0),
            decimals: 0,
          ),
          Semantics(
            container: true,
            label: l10n.brushTipFlip,
            child: Wrap(
              spacing: KkjTokens.spacing2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.brushTipFlip),
                for (final f in const ['none', 'h', 'v', 'hv'])
                  ChoiceChip(
                    side: BorderSide.none,
                    selectedColor: Kk.colorAccentSoft,
                    label: Text(switch (f) {
                      'h' => l10n.brushFlipH,
                      'v' => l10n.brushFlipV,
                      'hv' => l10n.brushFlipHV,
                      _ => l10n.brushFlipNone,
                    }),
                    selected: tip.flip == f,
                    onSelected: (_) => setTip('flip', f, 'none'),
                  ),
              ],
            ),
          ),
        ],
        if (tex.kind == 'asset' && grainTool) ...[
          slider(
            l10n.brushTextureScale,
            tex.scale == 1 ? null : tex.scale,
            1,
            0.25,
            4,
            (v) => set({'textureScale': round2(v)}),
            () => set({'textureScale': null}),
          ),
          slider(
            l10n.brushTextureStrength,
            tex.strength == 1 ? null : tex.strength,
            1,
            0,
            1,
            (v) => set({'textureStrength': round2(v)}),
            () => set({'textureStrength': null}),
          ),
        ],
        if (stamped) ...[
          slider(
            l10n.brushSpacing,
            a.spacing,
            (row.sp0 + row.sp1) / 2,
            0.01,
            2,
            (v) => set({'spacing': round2(v)}),
            () => set({'spacing': null}),
          ),
          slider(
            l10n.brushScatter,
            a.scatter,
            row.scatter,
            0,
            4,
            (v) => set({'scatter': round2(v)}),
            () => set({'scatter': null}),
          ),
          slider(
            l10n.brushRotation,
            a.rotation == 0 ? null : a.rotation,
            0,
            0,
            360,
            (v) => set({'rotation': round2(v)}),
            () => set({'rotation': null}),
            decimals: 0,
          ),
          slider(
            l10n.brushSizeJitter,
            a.sizeJitter,
            row.sizeJ,
            0,
            1,
            (v) => set({'sizeJitter': round2(v)}),
            () => set({'sizeJitter': null}),
          ),
          slider(
            l10n.brushOpacityJitter,
            a.opacityJitter,
            row.aJ,
            0,
            1,
            (v) => set({'opacityJitter': round2(v)}),
            () => set({'opacityJitter': null}),
          ),
          slider(
            l10n.brushAngleJitter,
            a.angleJitter,
            row.randomAngle ? 1 : 0,
            0,
            1,
            (v) => set({'angleJitter': round2(v)}),
            () => set({'angleJitter': null}),
          ),
        ],
        slider(
          l10n.brushStabilizer,
          a.stabilizer == 0 ? null : a.stabilizer.toDouble(),
          0,
          0,
          100,
          (v) => set({'stabilizer': v.round() == 0 ? null : v.round()}),
          () => set({'stabilizer': null}),
          decimals: 0,
        ),
      ],
    );
  }
}

/// One labelled slider; [value] null shows the default of the kind and the
/// slider sits at [start] until it is moved.
class _AdvSlider extends StatelessWidget {
  const _AdvSlider({
    required this.label,
    required this.value,
    required this.start,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onReset,
    required this.unsetLabel,
    required this.resetLabel,
    required this.decimals,
  });

  final String label, unsetLabel, resetLabel;
  final double? value;
  final double start, min, max;
  final ValueChanged<double> onChanged;
  final VoidCallback onReset;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final shown = value == null ? unsetLabel : value!.toStringAsFixed(decimals);
    return Semantics(
      container: true,
      label: label,
      value: shown,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            SizedBox(
              width: 84,
              child: ExcludeSemantics(child: Text(label, maxLines: 2)),
            ),
            Expanded(
              child: Slider(
                value: (value ?? start).clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
            SizedBox(
              width: 36,
              child: ExcludeSemantics(
                child: Text(shown, textAlign: TextAlign.end),
              ),
            ),
            IconButton(
              tooltip: resetLabel,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              padding: EdgeInsets.zero,
              onPressed: value == null ? null : onReset,
              icon: const Icon(Icons.restart_alt, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
