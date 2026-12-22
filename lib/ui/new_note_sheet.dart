import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kk.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/note.dart';
import '../model/note_title.dart';
import '../model/tool_visibility.dart' show artShown;
import '../storage/user_assets.dart';
import 'choice_row.dart';
import 'custom_assets.dart';
import 'cover_art.dart';
import 'providers.dart';
import 'received.dart';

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
    _background = artShown(ref.read(toolsOffProvider), 'paper', d.background)
        ? d.background
        : 'plain';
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
      'dot-s': l10n.backgroundDotSmall,
      'cornell': l10n.backgroundCornell,
      'cornell-lined': l10n.backgroundCornellLined,
      'lined-wide': l10n.backgroundLinedWide,
    };
    final papers = {
      'white': l10n.paperWhite,
      'cream': l10n.paperCream,
      'black': l10n.paperBlack,
    };
    final landscape = _orientation == 'landscape';
    final off = ref.watch(toolsOffProvider);
    final myPapers =
        ref.watch(userAssetListProvider(CustomKind.paper)).value ??
        const <UserAsset>[];
    final receivedPapers = receivedImages(
      ref.watch(libraryRecordsProvider).value ?? const [],
      CustomKind.paper,
      myPapers,
    );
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
                  ChoiceSection(
                    title: l10n.pageBackground,
                    row: ChoiceRow(
                      artSize: paperPreviewSize(landscape),
                      enabled: !_saving,
                      onReorderUser: (f, t) =>
                          moveUserAsset(ref, CustomKind.paper, f, t),
                      items: [
                        addChoice(l10n.customAddPaper, () async {
                          final a = await addUserAsset(
                            context,
                            ref,
                            CustomKind.paper,
                          );
                          if (a != null && mounted) {
                            setState(() => _customPaper = a.hash);
                          }
                        }),
                        for (final e in backgrounds.entries)
                          if (artShown(
                            off,
                            'paper',
                            e.key,
                            _background == e.key,
                          ))
                            ChoiceItem(
                              id: e.key,
                              name: e.value,
                              art: PaperPreview(
                                kind: e.key,
                                paper: _paper,
                                landscape: landscape,
                              ),
                              selected:
                                  _customPaper == null && _background == e.key,
                              onTap: () => setState(() {
                                _background = e.key;
                                _customPaper = null;
                              }),
                            ),
                        for (final (i, a) in myPapers.indexed)
                          if (artShown(
                            off,
                            'paper',
                            a.hash,
                            _customPaper == a.hash,
                          ))
                            ChoiceItem(
                              id: a.hash,
                              name: userAssetName(l10n, a, i),
                              art: UserImage(a.hash),
                              selected: _customPaper == a.hash,
                              userIndex: i,
                              onTap: () =>
                                  setState(() => _customPaper = a.hash),
                              onRename: () => renameUserAsset(
                                context,
                                ref,
                                CustomKind.paper,
                                a,
                                userAssetName(l10n, a, i),
                              ),
                              onDelete: () async {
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
                        for (final r in receivedPapers)
                          if (artShown(
                            off,
                            'paper',
                            r.hash,
                            _customPaper == r.hash,
                          ))
                            ChoiceItem(
                              id: r.hash,
                              name: r.name,
                              art: UserImage(r.hash),
                              selected: _customPaper == r.hash,
                              onTap: () =>
                                  setState(() => _customPaper = r.hash),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KkjTokens.spacing3),
                  ChoiceSection(
                    title: l10n.pagePaper,
                    row: ChoiceRow(
                      artSize: paperPreviewSize(landscape),
                      enabled: !_saving,
                      items: [
                        for (final e in papers.entries)
                          ChoiceItem(
                            id: e.key,
                            name: e.value,
                            art: PaperPreview(
                              kind: backgrounds.containsKey(_background)
                                  ? _background
                                  : 'plain',
                              paper: e.key,
                              landscape: landscape,
                            ),
                            selected: _customPaper == null && _paper == e.key,
                            onTap: () => setState(() {
                              _paper = e.key;
                              _customPaper = null;
                            }),
                          ),
                      ],
                    ),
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
