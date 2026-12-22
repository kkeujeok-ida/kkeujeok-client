import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'kk.dart';

import 'snack.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../model/gestures.dart';
import '../model/settings_layout.dart';
import '../model/smooth.dart';
import '../model/pen_only.dart';
import '../storage/pen_slots_store.dart';
import '../storage/language_store.dart';
import '../storage/theme_store.dart';
import 'disconnect_dialog.dart';
import 'help_screen.dart';
import 'log_export.dart';
import 'pen_input_diagnostic.dart';
import 'pen_palette_editor.dart';
import 'pressure_curve_section.dart';
import 'providers.dart';
import 'tool_icons_screen.dart';
import 'tool_visibility_screen.dart';
import 'art_visibility_screen.dart';
import '../storage/user_assets.dart';
import 'unsent_widgets.dart';

const _githubUrl = 'https://github.com/kkeujeok-ida';
const _feedbackEmail = 'hgchang1@naver.com';
// GitHub mark: Octicons "mark-github" (MIT).
const _githubMark =
    '<svg viewBox="0 0 16 16"><path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.012 8.012 0 0 0 16 8c0-4.42-3.58-8-8-8z"/></svg>';

/// "로그아웃할까요?": pops `true` on confirm. Cancel (also back) has the focus.
class _LogOutConfirm extends StatelessWidget {
  const _LogOutConfirm();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const hit = Size(0, KkjTokens.spacingHitMinAndroid);
    return AlertDialog(
      title: Text(l10n.logOutConfirmTitle),
      actions: [
        TextButton(
          autofocus: true, // default focus is the safe choice
          style: TextButton.styleFrom(minimumSize: hit),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: hit),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.logOut),
        ),
      ],
    );
  }
}

/// A row with a 48dp minimum touch target.
class _Row extends StatelessWidget {
  const _Row({required this.child, this.onTap, this.indent = false});

  final Widget child;
  final VoidCallback? onTap;

  /// A control under an item title: one more level in than the title.
  final bool indent;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KkjTokens.spacingHitMinAndroid,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: indent ? KkjTokens.spacing4 * 2 : KkjTokens.spacing4,
          end: KkjTokens.spacing4,
          top: KkjTokens.spacing2,
          bottom: KkjTokens.spacing2,
        ),
        child: Align(alignment: AlignmentDirectional.centerStart, child: child),
      ),
    ),
  );
}

/// [Export sync log]: writes the log to a file and opens the share sheet.
/// A tap while one export runs is ignored.
class _ExportLogRow extends ConsumerStatefulWidget {
  const _ExportLogRow();

  @override
  ConsumerState<_ExportLogRow> createState() => _ExportLogRowState();
}

class _ExportLogRowState extends ConsumerState<_ExportLogRow> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await exportSyncLog(ref, context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = AppLocalizations.of(context).syncLogExport;
    final onTap = _busy ? null : _export;
    return Semantics(
      button: true,
      enabled: !_busy,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: _Row(
        onTap: onTap,
        child: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: _busy ? theme.disabledColor : null,
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _scroll = ScrollController();
  final _viewKey = GlobalKey();
  final _keys = <String, GlobalKey>{};
  List<String> _ids = const [];
  String _active = 'general';
  final _chipKeys = <String, GlobalKey>{};
  final _search = TextEditingController();
  bool _searchOpen = false; // the search is one icon until opened
  String _query = '';
  double? _savedOffset; // scroll position from before the search began

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Scroll-spy: highlight follows settings.activeSection (offset 8).
  void _spy(ScrollMetrics m) {
    final box = _viewKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || _ids.isEmpty) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final hs = <({String id, double top})>[];
    for (final id in _ids) {
      final o = _keys[id]?.currentContext?.findRenderObject() as RenderBox?;
      if (o == null || !o.attached) return;
      hs.add((id: id, top: o.localToGlobal(Offset.zero).dy));
    }
    final a = activeSettingsSection(
      hs,
      viewportTop: top,
      offset: 8,
      atEnd: m.pixels >= m.maxScrollExtent - 1,
    );
    if (a != _active) _setActive(a);
  }

  void _onQuery(String v) {
    final was = _query.trim().isNotEmpty;
    final now = v.trim().isNotEmpty;
    if (!was && now && _scroll.hasClients) _savedOffset = _scroll.offset;
    setState(() => _query = v);
    if (was && !now) {
      final o = _savedOffset;
      _savedOffset = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (o != null && mounted && _scroll.hasClients) {
          _scroll.jumpTo(o.clamp(0, _scroll.position.maxScrollExtent));
        }
      });
    }
  }

  void _clear() {
    _search.clear();
    _onQuery('');
    setState(() => _searchOpen = false);
  }

  // Keeps the active chip visible in the horizontal row.
  void _setActive(String id) {
    setState(() => _active = id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _chipKeys[id]?.currentContext;
      if (mounted && c != null) Scrollable.ensureVisible(c);
    });
  }

  void _goTo(String id) {
    _setActive(id);
    final ctx = _keys[id]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
    );
  }

  bool _counting = false; // single-flight: one unsent count at a time

  /// The notes with unsent changes, or null (unknown). Null `busy` result
  /// means a count is already running or this screen was left meanwhile.
  Future<({List<String>? ids})?> _count() async {
    if (_counting) return null;
    _counting = true;
    try {
      final ids = await ref.read(unsentIdsProvider)();
      return (ids: ids);
    } finally {
      _counting = false;
    }
  }

  Future<void> _logOut() async {
    final nav = Navigator.of(context);
    final counted = await _count();
    if (counted == null || !mounted) return;
    var ids = counted.ids;
    if (ids != null && ids.isEmpty) {
      // Nothing unsent: the plain confirm. The unsent warning below replaces
      // it, so two boxes never follow each other.
      final yes = await showDialog<bool>(
        context: context,
        builder: (_) => const _LogOutConfirm(),
      );
      if (yes != true || !mounted) return;
      // Edited while the box was open: count again, warn if it grew.
      try {
        ids = await ref.read(unsentIdsProvider)();
      } catch (_) {
        ids = null; // unknown: warn
      }
      if (!mounted) return;
      if (ids != null && ids.isEmpty) {
        await ref.read(authProvider.notifier).signOut();
        nav.popUntil((r) => r.isFirst);
        return;
      }
    }
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => UnsentLogoutDialog(count: ids?.length),
    );
    // A failed erase leaves the session ended: nothing to stay on.
    if (done == true || ref.read(authProvider).phase != AuthPhase.signedIn) {
      nav.popUntil((r) => r.isFirst);
    }
  }

  Future<void> _disconnect() async {
    final nav = Navigator.of(context);
    final counted = await _count();
    if (counted == null || !mounted) return;
    final ids = counted.ids;
    final warn = ids == null || ids.isNotEmpty;
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => DisconnectDialog(warn: warn, unsent: ids?.length),
    );
    if (done == true) nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final choice = ref.watch(languageProvider);
    final privacyUrl = ref.watch(privacyUrlProvider);
    final options = {
      LanguageChoice.system: l10n.languageSystem,
      LanguageChoice.ko: l10n.languageKo,
      LanguageChoice.en: l10n.languageEn,
    };

    final themes = {
      ThemeChoice.light: l10n.themeLight,
      ThemeChoice.dark: l10n.themeDark,
      ThemeChoice.allDark: l10n.themeAllDark,
    };

    // A titled single-choice list (language, theme).
    Widget group<T>(
      String title,
      Map<T, String> opts,
      T current,
      void Function(T) pick,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            KkjTokens.spacing4,
            KkjTokens.spacing3,
            KkjTokens.spacing4,
            KkjTokens.spacing1,
          ),
          child: Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.labelMedium),
          ),
        ),
        for (final e in opts.entries)
          Semantics(
            inMutuallyExclusiveGroup: true,
            checked: current == e.key,
            label: e.value,
            excludeSemantics: true,
            onTap: () => pick(e.key),
            child: _Row(
              indent: true,
              onTap: () => pick(e.key),
              child: Row(
                children: [
                  Expanded(
                    child: Text(e.value, style: theme.textTheme.bodyMedium),
                  ),
                  if (current == e.key)
                    Icon(Icons.check, color: theme.colorScheme.primary),
                ],
              ),
            ),
          ),
      ],
    );

    final uri = privacyUri(privacyUrl);
    final hasPrivacy = uri != null;

    Future<void> openPrivacy() async {
      final messenger = ScaffoldMessenger.of(context);
      var ok = false;
      try {
        ok = await ref.read(urlOpenerProvider)(uri!);
      } catch (_) {}
      if (!ok) {
        messenger.showSnackBar(
          appSnackBar(content: Text(l10n.privacyOpenFailed)),
        );
      }
    }

    final signedIn = ref.watch(authProvider).phase == AuthPhase.signedIn;

    String gestureName(String g) => switch (g) {
      'twoPinch' => l10n.gestureTwoPinch,
      'twoDrag' => l10n.gestureTwoDrag,
      'threeHorizontal' => l10n.gestureThreeHorizontal,
      'threeVertical' => l10n.gestureThreeVertical,
      'fourHorizontal' => l10n.gestureFourHorizontal,
      _ => l10n.gestureFourVertical,
    };
    String actionName(String a) => switch (a) {
      'zoom' => l10n.gestureActionZoom,
      'pan' => l10n.gestureActionPan,
      'noteMove' => l10n.gestureActionNoteMove,
      'brushSize' => l10n.gestureActionBrushSize,
      'opacity' => l10n.gestureActionOpacity,
      _ => l10n.gestureActionNone,
    };
    Widget gestureRow(String g) {
      final current = ref.watch(gestureBindingsProvider)[g]!;
      return MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: KkjTokens.spacing4,
            vertical: KkjTokens.spacing2,
          ),
          child: Row(
            children: [
              Expanded(child: Text(gestureName(g))),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 48,
                      maxWidth: 180,
                    ),
                    child: DropdownButton<String>(
                      key: ValueKey('gesture-$g'),
                      value: current,
                      isExpanded: true,
                      onChanged: (a) {
                        if (a == null) return;
                        final lost = ref
                            .read(gestureBindingsProvider.notifier)
                            .assign(g, a);
                        if (lost.isEmpty) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            appSnackBar(
                              content: Text(
                                l10n.gestureMovedNotice(
                                  actionName(a),
                                  gestureName(lost.first),
                                ),
                              ),
                            ),
                          );
                      },
                      items: [
                        for (final a in actionsFor(g))
                          DropdownMenuItem(
                            value: a,
                            child: Text(actionName(a)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Future<void> openLink(Uri target) async {
      final messenger = ScaffoldMessenger.of(context);
      var ok = false;
      try {
        ok = await ref.read(urlOpenerProvider)(target);
      } catch (_) {}
      if (!ok) {
        messenger.showSnackBar(
          appSnackBar(
            content: Text(
              '${l10n.devInfoOpenFailed} '
              '${target.scheme == 'mailto' ? target.path : target}',
            ),
          ),
        );
      }
    }

    Widget link(String label, Uri target, Widget icon) => IconButton(
      tooltip: label,
      constraints: const BoxConstraints(
        minWidth: KkjTokens.spacingHitMinAndroid,
        minHeight: KkjTokens.spacingHitMinAndroid,
      ),
      color: Kk.colorAccent,
      onPressed: () => openLink(target),
      icon: icon,
    );

    // The sign-in screen replaces the shell underneath; drop what is above it.
    Widget action(String label, VoidCallback onTap, {Color? color}) =>
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: _Row(
            onTap: onTap,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
          ),
        );

    final items = <String, Widget>{
      'language': group(l10n.language, options, choice, (v) {
        ref.read(languageProvider.notifier).select(v);
      }),
      'theme': Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              KkjTokens.spacing4,
              KkjTokens.spacing3,
              KkjTokens.spacing4,
              KkjTokens.spacing1,
            ),
            child: Semantics(
              header: true,
              child: Text(l10n.theme, style: theme.textTheme.labelMedium),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
            child: Align(
              alignment: Alignment.centerRight,
              child: SegmentedButton<ThemeChoice>(
                showSelectedIcon: false,
                segments: [
                  for (final e in themes.entries)
                    ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {ref.watch(themeProvider)},
                onSelectionChanged: (v) =>
                    ref.read(themeProvider.notifier).select(v.first),
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
                  // Reduce-motion: no slide animation on the selection change.
                  animationDuration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : kThemeChangeDuration,
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (st) => st.contains(WidgetState.selected)
                        ? Kk.colorAccentSoft
                        : Kk.colorSurfaceRaised,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (st) => st.contains(WidgetState.selected)
                        ? Kk.colorAccentText
                        : Kk.colorInkPrimary,
                  ),
                  side: WidgetStatePropertyAll(
                    BorderSide(color: Kk.colorBorderControl),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      'leftHanded': SwitchListTile(
        title: Text(l10n.leftHanded),
        value: ref.watch(leftHandedProvider),
        onChanged: ref.read(leftHandedProvider.notifier).set,
      ),
      'penOnly': Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              KkjTokens.spacing4,
              KkjTokens.spacing3,
              KkjTokens.spacing4,
              KkjTokens.spacing1,
            ),
            child: Semantics(
              header: true,
              child: Text(
                l10n.penOnlyTitle,
                style: theme.textTheme.labelMedium,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
            child: Align(
              alignment: Alignment.centerRight,
              child: SegmentedButton<PenOnlyMode>(
                showSelectedIcon: false,
                segments: [
                  for (final e in {
                    PenOnlyMode.auto: l10n.penOnlyAuto,
                    PenOnlyMode.on: l10n.penOnlyOn,
                    PenOnlyMode.off: l10n.penOnlyOff,
                  }.entries)
                    ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {ref.watch(penOnlyProvider)},
                onSelectionChanged: (s) =>
                    ref.read(penOnlyProvider.notifier).select(s.first),
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
                  // Reduce-motion: no slide animation on the selection change.
                  animationDuration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : kThemeChangeDuration,
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (st) => st.contains(WidgetState.selected)
                        ? Kk.colorAccentSoft
                        : Kk.colorSurfaceRaised,
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (st) => st.contains(WidgetState.selected)
                        ? Kk.colorAccentText
                        : Kk.colorInkPrimary,
                  ),
                  side: WidgetStatePropertyAll(
                    BorderSide(color: Kk.colorBorderControl),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      'straighten': SwitchListTile(
        title: Text(l10n.straighten),
        subtitle: Text(l10n.straightenHint),
        value: ref.watch(straightenProvider),
        onChanged: ref.read(straightenProvider.notifier).set,
      ),
      'smooth': Padding(
        padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: KkjTokens.spacing2),
              child: Semantics(
                header: true,
                child: Text(l10n.smooth, style: theme.textTheme.labelMedium),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 280,
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        label: l10n.smooth,
                        child: Slider(
                          min: 0,
                          max: smoothMax.toDouble(),
                          divisions: smoothMax,
                          value: ref.watch(smoothProvider).toDouble(),
                          onChanged: (v) =>
                              ref.read(smoothProvider.notifier).set(v.round()),
                          semanticFormatterCallback: (v) =>
                              v == 0 ? l10n.smoothOff : '${v.round()}',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      child: ExcludeSemantics(
                        child: Text(
                          '${ref.watch(smoothProvider)}',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      'pressureCurve': const PressureCurveSection(),
      'oneFingerScroll': SwitchListTile(
        title: Text(l10n.oneFingerScroll),
        subtitle: Text(l10n.oneFingerScrollHint),
        value: ref.watch(oneFingerScrollProvider),
        // No effect while a finger writes.
        onChanged:
            switch (ref.watch(penOnlyProvider)) {
              PenOnlyMode.on => true,
              PenOnlyMode.off => false,
              PenOnlyMode.auto => ref.watch(stylusSeenProvider),
            }
            ? ref.read(oneFingerScrollProvider.notifier).set
            : null,
      ),
      for (final g in gestureIds) g: gestureRow(g),
      'gesturesReset': action(l10n.gesturesReset, () {
        ref.read(gestureBindingsProvider.notifier).reset();
        ref.read(oneFingerScrollProvider.notifier).set(true);
      }, color: Kk.colorAccent),
      'noteDock': group<bool>(
        l10n.noteDock,
        {false: l10n.dockToolbar, true: l10n.dockPuck},
        ref.watch(notePuckProvider),
        ref.read(notePuckProvider.notifier).set,
      ),
      'canvasDock': group<bool>(
        l10n.canvasDock,
        {false: l10n.dockToolbar, true: l10n.dockPuck},
        ref.watch(canvasPuckProvider),
        ref.read(canvasPuckProvider.notifier).set,
      ),
      'puckDwell': Builder(
        builder: (_) {
          final v = ref.watch(puckDwellProvider);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
            child: Row(
              children: [
                Expanded(child: Text(l10n.puckDwell)),
                SizedBox(
                  width: 180,
                  child: Slider(
                    min: 0.3,
                    max: 1.5,
                    divisions: 12,
                    value: v,
                    onChanged: (x) =>
                        ref.read(puckDwellProvider.notifier).set(x),
                    semanticFormatterCallback: (x) =>
                        '${x.toStringAsFixed(1)} s',
                  ),
                ),
                SizedBox(
                  width: 48,
                  child: ExcludeSemantics(
                    child: Text(
                      '${v.toStringAsFixed(1)} s',
                      textAlign: TextAlign.end,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      'puckReset': action(
        l10n.puckReset,
        () => ref.read(puckPosProvider.notifier).set(null),
      ),
      'visibleTools': Builder(
        builder: (_) {
          final n = ref.watch(visibleToolsProvider);
          final set = ref.read(visibleToolsProvider.notifier).set;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing4),
            child: Row(
              children: [
                Expanded(child: Text(l10n.visibleToolsTitle)),
                IconButton(
                  tooltip: l10n.visibleToolsLess,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.remove),
                  onPressed: n > PenSlotsStore.visibleToolsMin
                      ? () => set(n - 1)
                      : null,
                ),
                Semantics(
                  liveRegion: true,
                  child: Text('$n', style: theme.textTheme.titleMedium),
                ),
                IconButton(
                  tooltip: l10n.visibleToolsMore,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.add),
                  onPressed: n < PenSlotsStore.visibleToolsMax
                      ? () => set(n + 1)
                      : null,
                ),
              ],
            ),
          );
        },
      ),
      'penPalette': const PenPaletteEditor(),
      // The icons sit in this item: spec/settings.md has none of their own.
      'toolVisibility': Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          action(
            l10n.toolVisibilityTitle,
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ToolVisibilityScreen(),
              ),
            ),
          ),
          action(
            l10n.iconTitle,
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ToolIconsScreen()),
            ),
          ),
        ],
      ),
      for (final (id, title, kind) in [
        ('paperVisibility', l10n.paperVisibilityTitle, CustomKind.paper),
        ('coverVisibility', l10n.coverVisibilityTitle, CustomKind.cover),
      ])
        id: action(
          title,
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => ArtVisibilityScreen(kind)),
          ),
        ),
      'help': action(
        l10n.helpTitle,
        () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const HelpScreen())),
      ),
      'privacy': Semantics(
        button: true,
        enabled: hasPrivacy,
        label: l10n.privacyPolicy,
        hint: hasPrivacy ? null : l10n.privacyUnavailable,
        excludeSemantics: true,
        onTap: hasPrivacy ? openPrivacy : null,
        child: _Row(
          onTap: hasPrivacy ? openPrivacy : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.privacyPolicy,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: hasPrivacy ? null : theme.disabledColor,
                ),
              ),
              if (!hasPrivacy)
                Text(l10n.privacyUnavailable, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
      'exportLog': const _ExportLogRow(),
      'penDiag': action(
        l10n.penDiagTitle,
        () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const PenInputDiagnosticScreen(),
          ),
        ),
      ),
      'devInfo': Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row(
            child: Text(l10n.devInfoText, style: theme.textTheme.bodyMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: KkjTokens.spacing2),
            child: Row(
              children: [
                link(
                  'GitHub',
                  Uri.parse(_githubUrl),
                  SvgPicture.string(
                    _githubMark,
                    width: 24,
                    height: 24,
                    colorFilter: ColorFilter.mode(
                      Kk.colorAccent,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                link(
                  '${l10n.devInfoEmail}: $_feedbackEmail',
                  Uri(scheme: 'mailto', path: _feedbackEmail),
                  const Icon(Icons.mail_outline),
                ),
              ],
            ),
          ),
        ],
      ),
      'logOut': action(l10n.logOut, _logOut),
      'disconnect': action(
        l10n.disconnect,
        _disconnect,
        color: theme.colorScheme.error,
      ),
    };
    final names = {
      'general': l10n.settingsCategoryGeneral,
      'input': l10n.settingsCategoryInput,
      'gestures': l10n.settingsCategoryGestures,
      'tools': l10n.settingsCategoryTools,
      'support': l10n.settingsCategorySupport,
      'account': l10n.settingsCategoryAccount,
      'devInfo': l10n.settingsCategoryDevInfo,
    };
    final allSecs = settingsSections(signedIn: signedIn, platform: 'android');
    // Searchable text: the item's title plus its hint, as shown.
    final texts = {
      'language': l10n.language,
      'theme': l10n.theme,
      'leftHanded': l10n.leftHanded,
      'penOnly': l10n.penOnlyTitle,
      'straighten': '${l10n.straighten} ${l10n.straightenHint}',
      'smooth': l10n.smooth,
      'pressureCurve': l10n.pressureCurve,
      'oneFingerScroll': '${l10n.oneFingerScroll} ${l10n.oneFingerScrollHint}',
      for (final g in gestureIds) g: gestureName(g),
      'gesturesReset': l10n.gesturesReset,
      'visibleTools': l10n.visibleToolsTitle,
      'noteDock': l10n.noteDock,
      'canvasDock': l10n.canvasDock,
      'puckDwell': l10n.puckDwell,
      'puckReset': l10n.puckReset,
      'penPalette': l10n.palettePenTitle,
      'toolVisibility': '${l10n.toolVisibilityTitle} ${l10n.iconTitle}',
      'paperVisibility': l10n.paperVisibilityTitle,
      'coverVisibility': l10n.coverVisibilityTitle,
      'help': l10n.helpTitle,
      'privacy': l10n.privacyPolicy,
      'exportLog': l10n.syncLogExport,
      'penDiag': l10n.penDiagTitle,
      'logOut': l10n.logOut,
      'disconnect': l10n.disconnect,
      'devInfo':
          '${l10n.settingsCategoryDevInfo} ${l10n.devInfoText} GitHub $_githubUrl '
          '${l10n.devInfoEmail} $_feedbackEmail',
    };
    final searching = _query.trim().isNotEmpty;
    final found = searchSettings(_query, [
      for (final s in allSecs)
        for (final id in s.items) (id: id, section: s.id, text: texts[id]!),
    ]);
    final shown = found.visible.toSet();
    // Sections with no match leave the sidebar; their widgets stay mounted.
    final secs = [
      for (final s in allSecs)
        if (!searching || found.counts[s.id]! > 0) s,
    ];
    _ids = [for (final s in secs) s.id];
    for (final s in allSecs) {
      _keys.putIfAbsent(s.id, GlobalKey.new);
      _chipKeys.putIfAbsent(s.id, GlobalKey.new);
    }
    if (_ids.isNotEmpty && !_ids.contains(_active)) _active = _ids.first;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(
                l10n.settings,
                style: theme.textTheme.titleLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_searchOpen || searching) ...[
              const SizedBox(width: KkjTokens.spacing3),
              Expanded(
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  onChanged: _onQuery,
                  decoration: InputDecoration(
                    hintText: l10n.settingsSearchLabel,
                    isDense: true,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (_searchOpen || searching)
            IconButton(
              tooltip: l10n.settingsSearchClear,
              constraints: const BoxConstraints(
                minWidth: KkjTokens.spacingHitMinAndroid,
                minHeight: KkjTokens.spacingHitMinAndroid,
              ),
              icon: const Icon(Icons.clear),
              onPressed: _clear,
            )
          else
            IconButton(
              tooltip: l10n.settingsSearchLabel,
              constraints: const BoxConstraints(
                minWidth: KkjTokens.spacingHitMinAndroid,
                minHeight: KkjTokens.spacingHitMinAndroid,
              ),
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => _searchOpen = true),
            ),
        ],
        backgroundColor: theme.colorScheme.surface,
        scrolledUnderElevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, box) {
          // Width measured after text scale: big text switches to the chip row.
          final wide =
              box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 720;
          final nav = _Nav(
            ids: _ids,
            names: names,
            active: _active,
            wide: wide,
            label: l10n.settingsCategoriesLabel,
            onTap: _goTo,
            keys: _chipKeys,
            counts: searching ? found.counts : null,
          );
          // Right highlight on open and resize, not only after a scroll.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scroll.hasClients) _spy(_scroll.position);
          });
          final main = LayoutBuilder(
            builder: (context, view) => NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.axis == Axis.vertical) _spy(n.metrics);
                return false;
              },
              child: SingleChildScrollView(
                key: _viewKey,
                controller: _scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in allSecs)
                      // The last shown section is at least a viewport tall so
                      // it can reach the top. Hidden ones stay mounted.
                      Offstage(
                        offstage: searching && found.counts[s.id] == 0,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: secs.isNotEmpty && s.id == secs.last.id
                                ? view.maxHeight
                                : 0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                key: _keys[s.id],
                                padding: const EdgeInsets.fromLTRB(
                                  KkjTokens.spacing4,
                                  KkjTokens.spacing4,
                                  KkjTokens.spacing4,
                                  KkjTokens.spacing2,
                                ),
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    names[s.id]!,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                              ),
                              for (final (j, id) in s.items.indexed) ...[
                                if (s.items
                                        .take(j)
                                        .any(
                                          (e) =>
                                              !searching || shown.contains(e),
                                        ) &&
                                    (!searching || shown.contains(id)))
                                  Divider(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                Offstage(
                                  offstage: searching && !shown.contains(id),
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      start: KkjTokens.spacing4,
                                    ),
                                    child: items[id]!,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
          final body = wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 200, child: nav),
                    VerticalDivider(
                      width: 1,
                      color: theme.colorScheme.outlineVariant,
                    ),
                    Expanded(child: main),
                  ],
                )
              : Stack(
                  children: [
                    main,
                    // No chip row: the current section's title sticks to the top.
                    if (_ids.isNotEmpty)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: ExcludeSemantics(
                          child: IgnorePointer(
                            child: ColoredBox(
                              color: theme.colorScheme.surface,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  KkjTokens.spacing4,
                                  KkjTokens.spacing4,
                                  KkjTokens.spacing4,
                                  KkjTokens.spacing2,
                                ),
                                child: Text(
                                  names[_active] ?? '',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
          return Column(
            children: [
              if (searching)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: KkjTokens.spacing2),
                    child: Text(
                      found.visible.isEmpty
                          ? l10n.settingsSearchNone
                          : l10n.settingsSearchCount(found.visible.length),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              Expanded(child: body),
            ],
          );
        },
      ),
    );
  }
}

/// Category navigation: left list (wide) or sticky chip row (narrow).
class _Nav extends StatelessWidget {
  const _Nav({
    required this.ids,
    required this.names,
    required this.active,
    required this.wide,
    required this.label,
    required this.onTap,
    required this.keys,
    this.counts,
  });

  final List<String> ids;
  final Map<String, String> names;
  final String active;
  final bool wide;
  final String label;
  final void Function(String) onTap;
  final Map<String, GlobalKey> keys;
  final Map<String, int>? counts; // per-section matches while searching

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget entry(String id) {
      final sel = id == active;
      final name = counts == null
          ? names[id]!
          : '${names[id]} (${counts![id]})';
      return Semantics(
        key: keys[id],
        button: true,
        selected: sel,
        label: name,
        excludeSemantics: true,
        onTap: () => onTap(id),
        child: Padding(
          padding: EdgeInsets.all(wide ? 0 : KkjTokens.spacing1),
          child: Material(
            color: sel ? Kk.colorAccentSoft : Colors.transparent,
            child: InkWell(
              onTap: () => onTap(id),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: KkjTokens.spacingHitMinAndroid,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: KkjTokens.spacing4,
                    vertical: KkjTokens.spacing2,
                  ),
                  child: Align(
                    alignment: wide
                        ? AlignmentDirectional.centerStart
                        : Alignment.center,
                    widthFactor: wide ? null : 1,
                    child: Text(
                      name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: sel ? Kk.colorAccentText : Kk.colorInkPrimary,
                        fontWeight: sel ? FontWeight.w600 : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: label,
      child: wide
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final id in ids) entry(id)],
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: KkjTokens.spacing2,
              ),
              child: Row(children: [for (final id in ids) entry(id)]),
            ),
    );
  }
}
