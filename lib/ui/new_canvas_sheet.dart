import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/canvas_rules.dart';
import '../model/note.dart';
import '../model/note_title.dart';
import '../model/pen_palette.dart';
import 'kk.dart';
import 'pen_toolbar.dart' show penColorName;
import 'providers.dart';

/// Story 33.2: the new-canvas sheet. Resolves to the created canvas, or null
/// when cancelled.
Future<Note?> showNewCanvasSheet(BuildContext context) =>
    showModalBottomSheet<Note>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Kk.colorSurfaceRaised,
      barrierColor: Kk.colorScrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(KkjTokens.roundedLg),
        ),
      ),
      builder: (_) => const _NewCanvasSheet(),
    );

/// White first, then the pen palette (existing tokens, no new colors).
const _backgroundColors = [PaletteColor('#ffffff', 'white'), ...penPalette];

class _NewCanvasSheet extends ConsumerStatefulWidget {
  const _NewCanvasSheet();

  @override
  ConsumerState<_NewCanvasSheet> createState() => _NewCanvasSheetState();
}

class _NewCanvasSheetState extends ConsumerState<_NewCanvasSheet> {
  final _title = TextEditingController();
  final _w = TextEditingController(text: '1080');
  final _h = TextEditingController(text: '1080');
  Object _background = 'transparent'; // 'transparent' or {type: color, value}
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _title.dispose();
    _w.dispose();
    _h.dispose();
    super.dispose();
  }

  // The field text as a size value: an integer, else the text (invalid).
  Object? _val(TextEditingController c) {
    final t = c.text.trim();
    return int.tryParse(t) ?? (t.isEmpty ? null : t);
  }

  String? _error(AppLocalizations l, bool width) {
    final r = width ? canvasSize(_val(_w), 1080) : canvasSize(1080, _val(_h));
    if (r['ok'] == true) return null;
    return switch (r['reason']) {
      'tooSmall' => l.canvasSizeTooSmall(canvasMinSide),
      'tooLarge' => l.canvasSizeTooLarge(canvasMaxSide),
      _ => l.canvasSizeInvalid,
    };
  }

  void _setSize(String w, String h) => setState(() {
    _w.text = w;
    _h.text = h;
  });

  Future<void> _create() async {
    if (_saving) return;
    if (canvasSize(_val(_w), _val(_h))['ok'] != true) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final note = await ref
          .read(libraryProvider.notifier)
          .createCanvas(
            title: _title.text,
            width: _val(_w) as int,
            height: _val(_h) as int,
            background: _background,
          );
      if (mounted) Navigator.of(context).pop(note);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  Widget _sizeField(String label, TextEditingController c, String? error) =>
      Expanded(
        child: TextField(
          controller: c,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
          ],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  Widget _choice({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
    Widget? lead,
  }) => Semantics(
    inMutuallyExclusiveGroup: true,
    selected: selected,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(KkjLight.componentsInputRounded),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: KkjTokens.spacingHitMinAndroid,
          minWidth: KkjTokens.spacingHitMinAndroid,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? Kk.colorAccent : Kk.componentsInputBorder,
            ),
            const SizedBox(width: KkjTokens.spacing2),
            if (lead != null) ...[
              lead,
              const SizedBox(width: KkjTokens.spacing2),
            ],
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(width: KkjTokens.spacing2),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ok = !_saving;
    final w = _val(_w), h = _val(_h);
    final bg = _background;

    return PopScope(
      canPop: !_saving,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        label: l.newCanvas,
        explicitChildNodes: true,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(KkjTokens.spacing5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(l.newCanvas, style: theme.textTheme.titleLarge),
                ),
                const SizedBox(height: KkjTokens.spacing4),
                TextField(
                  controller: _title,
                  enabled: ok,
                  inputFormatters: const [_CodePoints(maxTitleLength)],
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l.noteTitle,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: KkjTokens.spacing4),
                Text(l.canvasSize, style: theme.textTheme.bodySmall),
                Wrap(
                  spacing: KkjTokens.spacing3,
                  children: [
                    for (final (pw, ph) in canvasPresets)
                      _choice(
                        label: '$pw×$ph',
                        selected: w == pw && h == ph,
                        onTap: ok ? () => _setSize('$pw', '$ph') : null,
                      ),
                  ],
                ),
                const SizedBox(height: KkjTokens.spacing2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sizeField(l.canvasWidth, _w, _error(l, true)),
                    IconButton(
                      tooltip: l.canvasSwap,
                      icon: const Icon(Icons.swap_horiz),
                      onPressed: ok ? () => _setSize(_h.text, _w.text) : null,
                      constraints: const BoxConstraints(
                        minWidth: KkjTokens.spacingHitMinAndroid,
                        minHeight: KkjTokens.spacingHitMinAndroid,
                      ),
                    ),
                    _sizeField(l.canvasHeight, _h, _error(l, false)),
                  ],
                ),
                const SizedBox(height: KkjTokens.spacing4),
                Text(l.canvasBackground, style: theme.textTheme.bodySmall),
                Wrap(
                  spacing: KkjTokens.spacing3,
                  children: [
                    _choice(
                      label: l.canvasTransparent,
                      selected: bg == 'transparent',
                      onTap: ok
                          ? () => setState(() => _background = 'transparent')
                          : null,
                    ),
                    for (final c in _backgroundColors)
                      _choice(
                        label: c.nameKey == 'white'
                            ? l.paperWhite
                            : penColorName(l, c.nameKey),
                        selected: bg is Map && bg['value'] == c.hex,
                        lead: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(
                              0xFF000000 |
                                  int.parse(c.hex.substring(1), radix: 16),
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Kk.componentsInputBorder),
                          ),
                          child: const SizedBox.square(dimension: 16),
                        ),
                        onTap: ok
                            ? () => setState(
                                () => _background = {
                                  'type': 'color',
                                  'value': c.hex,
                                },
                              )
                            : null,
                      ),
                  ],
                ),
                if (_failed) ...[
                  const SizedBox(height: KkjTokens.spacing3),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      l.noteSaveFailed,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Kk.colorStatusError,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: KkjTokens.spacing5),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: KkjTokens.spacing3,
                  children: [
                    OutlinedButton(
                      onPressed: ok ? () => Navigator.of(context).pop() : null,
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      onPressed: ok ? _create : null,
                      child: Text(l.create),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Stops typing at [max] Unicode code points.
class _CodePoints extends TextInputFormatter {
  const _CodePoints(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) =>
      v.text.runes.length <= max ? v : old;
}
