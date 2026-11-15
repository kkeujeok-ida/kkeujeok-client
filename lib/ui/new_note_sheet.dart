import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kk.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/note.dart';
import '../model/note_title.dart';
import '../render/page_background.dart';
import '../storage/user_assets.dart';
import 'custom_assets.dart';
import 'cover_art.dart';
import 'providers.dart';

/// Creates a note from the sheet. Resolves to the new note, or null when the
/// sheet was cancelled.
Future<Note?> showNewNoteSheet(BuildContext context) =>
    showModalBottomSheet<Note>(
      context: context,
      isScrollControlled: true,
      // Dragging closes without asking PopScope, so it would cut a save.
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: Kk.colorSurfaceRaised,
      barrierColor: Kk.colorScrim,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(KkjTokens.roundedLg),
        ),
      ),
      builder: (_) => const _NewNoteSheet(),
    );

/// Stops typing at [max] Unicode code points (`maxLength` counts characters).
class _CodePointLimit extends TextInputFormatter {
  const _CodePointLimit(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    if (v.text.runes.length <= max) return v;
    final text = String.fromCharCodes(v.text.runes.take(max));
    int clamp(int o) => o < 0 ? o : (o > text.length ? text.length : o);
    return TextEditingValue(
      text: text,
      selection: TextSelection(
        baseOffset: clamp(v.selection.baseOffset),
        extentOffset: clamp(v.selection.extentOffset),
      ),
      composing: TextRange.empty, // the old range may lie past the new end
    );
  }
}

class _NewNoteSheet extends ConsumerStatefulWidget {
  const _NewNoteSheet();

  @override
  ConsumerState<_NewNoteSheet> createState() => _NewNoteSheetState();
}

class _NewNoteSheetState extends ConsumerState<_NewNoteSheet> {
  final _title = TextEditingController();
  late String _background;
  late String _orientation;
  late String _paper;
  String? _coverId;
  String? _customPaper; // a user paper's hash, instead of the pattern
  bool _saving = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final d = ref.read(newNoteDefaultsStoreProvider).read();
    _background = d.background;
    _orientation = d.orientation;
    _paper = d.paper;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final note = await ref
          .read(libraryProvider.notifier)
          .create(
            title: _title.text,
            background: _background,
            orientation: _orientation,
            paper: _paper,
            coverId: _coverId,
            customPaper: _customPaper,
          );
      if (mounted) Navigator.of(context).pop(note);
    } catch (_) {
      // Any failure (also an over-long title) gets the same notice; the sheet
      // stays so the person can try again.
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(KkjLight.componentsInputRounded),
      borderSide: BorderSide(color: Kk.componentsInputBorder),
    );
    final backgrounds = {
      'plain': l10n.backgroundPlain,
      'lined': l10n.backgroundLined,
      'grid': l10n.backgroundGrid,
      'dot': l10n.backgroundDot,
      'grid-s': l10n.backgroundGridSmall,
      'cornell': l10n.backgroundCornell,
      'lined-wide': l10n.backgroundLinedWide,
    };
    final papers = {
      'white': l10n.paperWhite,
      'cream': l10n.paperCream,
      'black': l10n.paperBlack,
    };
    final orientations = {
      'portrait': l10n.orientationPortrait,
      'landscape': l10n.orientationLandscape,
    };

    return PopScope(
      canPop: !_saving,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        label: l10n.newNote,
        explicitChildNodes: true,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(KkjTokens.spacing5),
            // The sheet fills more than half of the screen.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.sizeOf(context).height * 0.6,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.newNote,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: KkjTokens.spacing4),
                  TextField(
                    controller: _title,
                    enabled: !_saving,
                    maxLength: maxTitleLength,
                    maxLengthEnforcement: MaxLengthEnforcement.enforced,
                    inputFormatters: const [_CodePointLimit(maxTitleLength)],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _create(),
                    style: theme.textTheme.bodyMedium,
                    decoration: InputDecoration(
                      labelText: l10n.noteTitle,
                      labelStyle: TextStyle(
                        color: Kk.componentsInputPlaceholder,
                      ),
                      counterText: '',
                      border: border,
                      enabledBorder: border,
                      focusedBorder: border.copyWith(
                        borderSide: BorderSide(color: Kk.colorAccent, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: KkjTokens.spacing4),
                  _BackgroundGroup(
                    title: l10n.pageBackground,
                    value: _background,
                    options: backgrounds,
                    landscape: _orientation == 'landscape',
                    paper: _paper,
                    enabled: !_saving,
                    onChanged: (v) => setState(() => _background = v),
                  ),
                  const SizedBox(height: KkjTokens.spacing3),
                  _Group(
                    title: l10n.pagePaper,
                    value: _paper,
                    options: papers,
                    enabled: !_saving,
                    onChanged: (v) => setState(() => _paper = v),
                  ),
                  if (_paper == 'black')
                    Text(l10n.paperBlackHint, style: theme.textTheme.bodySmall),
                  const SizedBox(height: KkjTokens.spacing3),
                  Text(l10n.customMine, style: theme.textTheme.bodySmall),
                  const SizedBox(height: KkjTokens.spacing2),
                  Wrap(
                    spacing: KkjTokens.spacing3,
                    runSpacing: KkjTokens.spacing3,
                    children: [
                      for (final (i, a)
                          in (ref
                                      .watch(
                                        userAssetListProvider(CustomKind.paper),
                                      )
                                      .value ??
                                  const <UserAsset>[])
                              .indexed)
                        userImageTile(
                          context,
                          name: l10n.customImageName(i + 1),
                          art: UserImage(a.hash),
                          selected: _customPaper == a.hash,
                          onTap: _saving
                              ? null
                              : () => setState(
                                  () => _customPaper = _customPaper == a.hash
                                      ? null
                                      : a.hash,
                                ),
                          onDelete: _saving
                              ? null
                              : () async {
                                  if (await deleteUserAsset(
                                        context,
                                        ref,
                                        CustomKind.paper,
                                        a.hash,
                                      ) &&
                                      _customPaper == a.hash &&
                                      mounted) {
                                    setState(() => _customPaper = null);
                                  }
                                },
                        ),
                      addImageTile(
                        context,
                        l10n.customAddPaper,
                        _saving
                            ? null
                            : () async {
                                final a = await addUserAsset(
                                  context,
                                  ref,
                                  CustomKind.paper,
                                );
                                if (a != null && mounted) {
                                  setState(() => _customPaper = a.hash);
                                }
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: KkjTokens.spacing3),
                  _Group(
                    title: l10n.pageOrientation,
                    value: _orientation,
                    options: orientations,
                    enabled: !_saving,
                    onChanged: (v) => setState(() => _orientation = v),
                  ),
                  const SizedBox(height: KkjTokens.spacing3),
                  Text(l10n.noteCover, style: theme.textTheme.bodySmall),
                  const SizedBox(height: KkjTokens.spacing2),
                  CoverChoice(
                    selected: _coverId,
                    enabled: !_saving,
                    onChanged: (v) => setState(() => _coverId = v),
                  ),
                  if (_failed) ...[
                    const SizedBox(height: KkjTokens.spacing3),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.noteSaveFailed,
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
                    runSpacing: KkjTokens.spacing3,
                    children: [
                      OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Kk.componentsButtonSecondaryText,
                          backgroundColor:
                              Kk.componentsButtonSecondaryBackground,
                          side: BorderSide(
                            color: Kk.componentsButtonSecondaryBorder,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              KkjLight.componentsButtonSecondaryRounded,
                            ),
                          ),
                          minimumSize: const Size(
                            KkjTokens.spacingHitMinAndroid,
                            KkjTokens.spacingControlHeightAndroid,
                          ),
                        ),
                        child: Text(l10n.cancel),
                      ),
                      FilledButton(
                        onPressed: _saving ? null : _create,
                        style: FilledButton.styleFrom(
                          foregroundColor: Kk.componentsButtonPrimaryText,
                          backgroundColor: Kk.componentsButtonPrimaryBackground,
                          disabledBackgroundColor: Kk.colorInkDisabled,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              KkjLight.componentsButtonPrimaryRounded,
                            ),
                          ),
                          minimumSize: const Size(
                            KkjTokens.spacingHitMinAndroid,
                            KkjTokens.spacingControlHeightAndroid,
                          ),
                        ),
                        child: Text(l10n.create),
                      ),
                    ],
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

/// A titled single-choice row. Each option is one 48dp semantic node that
/// reports whether it is selected.
class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.value,
    required this.options,
    required this.enabled,
    required this.onChanged,
  });

  final String title;
  final String value;
  final Map<String, String> options;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.bodySmall),
        Wrap(
          spacing: KkjTokens.spacing3,
          children: [
            for (final e in options.entries)
              Semantics(
                inMutuallyExclusiveGroup: true,
                selected: e.key == value,
                enabled: enabled,
                label: e.value,
                excludeSemantics: true,
                onTap: enabled ? () => onChanged(e.key) : null,
                child: InkWell(
                  onTap: enabled ? () => onChanged(e.key) : null,
                  borderRadius: BorderRadius.circular(
                    KkjLight.componentsInputRounded,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: KkjTokens.spacingHitMinAndroid,
                      minWidth: KkjTokens.spacingHitMinAndroid,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          e.key == value
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: e.key == value
                              ? Kk.colorAccent
                              : Kk.componentsInputBorder,
                        ),
                        const SizedBox(width: KkjTokens.spacing2),
                        Text(e.value, style: theme.textTheme.bodyMedium),
                        const SizedBox(width: KkjTokens.spacing2),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// The page backgrounds as small page previews, so the choice is seen rather
/// than read. Each tile is one semantic node (label, selected) of at least
/// 48dp; the preview follows the chosen orientation.
class _BackgroundGroup extends StatelessWidget {
  const _BackgroundGroup({
    required this.title,
    required this.value,
    required this.options,
    required this.landscape,
    required this.paper,
    required this.enabled,
    required this.onChanged,
  });

  final String title;
  final String value;
  final Map<String, String> options;
  final bool landscape;
  final String paper;
  final bool enabled;
  final ValueChanged<String> onChanged;

  // A4 in pt; the preview keeps the page's proportions.
  static const _w = 595.0, _h = 842.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pageW = landscape ? _h : _w, pageH = landscape ? _w : _h;
    const long = 132.0;
    final size = landscape
        ? Size(long, long * pageH / pageW)
        : Size(long * pageW / pageH, long);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.bodySmall),
        const SizedBox(height: KkjTokens.spacing2),
        Wrap(
          spacing: KkjTokens.spacing3,
          runSpacing: KkjTokens.spacing3,
          children: [
            for (final e in options.entries)
              Semantics(
                inMutuallyExclusiveGroup: true,
                selected: e.key == value,
                enabled: enabled,
                label: e.value,
                excludeSemantics: true,
                onTap: enabled ? () => onChanged(e.key) : null,
                child: InkWell(
                  onTap: enabled ? () => onChanged(e.key) : null,
                  borderRadius: BorderRadius.circular(
                    KkjLight.componentsInputRounded,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(KkjTokens.spacing1),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: size.width + 4,
                          height: size.height + 4,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: e.key == value
                                  ? Kk.colorAccent
                                  : Kk.componentsInputBorder,
                              width: e.key == value ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(
                              KkjTokens.roundedSm,
                            ),
                          ),
                          child: CustomPaint(
                            size: size,
                            painter: _BackgroundPreviewPainter(
                              e.key,
                              pageW,
                              pageH,
                              paper,
                            ),
                          ),
                        ),
                        const SizedBox(height: KkjTokens.spacing1),
                        Text(
                          e.value,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: e.key == value
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Paints the `page.background` rule scaled to the preview. Hairlines are kept
/// at least one logical pixel so they stay visible at thumbnail size.
class _BackgroundPreviewPainter extends CustomPainter {
  _BackgroundPreviewPainter(this.kind, this.pageW, this.pageH, this.paper);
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
  bool shouldRepaint(_BackgroundPreviewPainter old) =>
      old.kind != kind ||
      old.paper != paper ||
      old.pageW != pageW ||
      old.pageH != pageH;
}
