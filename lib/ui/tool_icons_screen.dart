// Settings: add and remove icon files and choose the icon of each tool
// (spec/usericon.md).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../market/upload_sources.dart';
import '../model/pen.dart';
import '../model/tool_icon.dart';
import '../model/user_icon.dart';
import '../render/tool_icons.dart';
import '../storage/user_icon_store.dart';
import 'kk.dart';
import 'pen_toolbar.dart' show puckToolName;
import 'providers.dart';
import 'snack.dart';

const _toolIds = [
  ...penTools,
  'eraser',
  'eraser-partial',
  'shapes',
  'shape-triangle',
  'shape-rect',
  'shape-circle',
  'ruler',
];

String _toolName(AppLocalizations l, String id) => switch (id) {
  'eraser' => l.iconToolEraser,
  'eraser-partial' => l.iconToolEraserPartial,
  'shapes' => l.iconToolShapes,
  'shape-triangle' => l.iconToolTriangle,
  'shape-rect' => l.iconToolRect,
  'shape-circle' => l.iconToolCircle,
  'ruler' => l.iconToolRuler,
  _ => puckToolName(l, id),
};

/// The words of a `toolicon.validate` code.
String iconErrorText(AppLocalizations l, String code) => switch (code) {
  'tooBig' => l.iconErrorTooBig,
  'forbiddenDoctype' => l.iconErrorForbiddenDoctype,
  'notXml' => l.iconErrorNotXml,
  'notSvgRoot' => l.iconErrorNotSvgRoot,
  'forbiddenElement' => l.iconErrorForbiddenElement,
  'forbiddenAttribute' => l.iconErrorForbiddenAttribute,
  'forbiddenValue' => l.iconErrorForbiddenValue,
  'badNumber' => l.iconErrorBadNumber,
  'badPath' => l.iconErrorBadPath,
  'badId' => l.iconErrorBadId,
  'badRole' => l.iconErrorBadRole,
  'tooDeep' => l.iconErrorTooDeep,
  'tooMany' => l.iconErrorTooMany,
  'badViewBox' => l.iconErrorBadViewBox,
  'badMeta' => l.iconErrorBadMeta,
  'empty' => l.iconErrorEmpty,
  'notString' => l.iconErrorNotString,
  _ => code,
};

/// The accessible label of an icon; [at] is its place, from 0.
String iconLabel(AppLocalizations l, CatalogIcon c, int at) {
  final name = c.name;
  return name == null || name.isEmpty ? l.iconUnnamed(at + 1) : name;
}

/// One icon by itself, 36 high at most.
class IconPreview extends StatelessWidget {
  const IconPreview(this.icon, {super.key});

  final ToolIcon icon;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(icon.width, icon.height),
    painter: ToolIconPainter(
      'pen',
      Theme.of(context).colorScheme.onSurface,
      grain: true,
      custom: icon,
    ),
  );
}

class ToolIconsScreen extends ConsumerStatefulWidget {
  const ToolIconsScreen({super.key});

  @override
  ConsumerState<ToolIconsScreen> createState() => _ToolIconsScreenState();
}

class _ToolIconsScreenState extends ConsumerState<ToolIconsScreen> {
  List<String> _errors = const [];

  /// Writes the change, repaints and sends it to Drive.
  Future<void> _change(Future<void> Function(UserIconStore store) write) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      if (!await container.read(adoptAccountProvider)()) {
        throw StateError('another account');
      }
      await write(container.read(userIconStoreProvider));
    } catch (_) {
      messenger.showSnackBar(appSnackBar(content: Text(l.iconSaveFailed)));
      return;
    }
    container.invalidate(userIconsProvider);
    unawaited(container.read(iconSyncProvider).flush());
  }

  Future<void> _add() async {
    final l = AppLocalizations.of(context);
    final List<MarketFile> files;
    try {
      files = await ref.read(marketPickerProvider)(
        MarketKind.iconpack,
        photos: true,
      );
    } catch (_) {
      if (mounted) setState(() => _errors = [l.iconSaveFailed]);
      return;
    }
    if (!mounted || files.isEmpty) return;
    final bad = <String>[];
    final icons = <UserIcon>[];
    for (final f in files) {
      final text = utf8Text(f.bytes);
      final r = text == null
          ? const <String, Object?>{'ok': false, 'code': 'notXml'}
          : userIconAdd(text, const []);
      if (r['ok'] == true) {
        icons.add((sha256: r['sha256'] as String, svg: iconText(text!)));
      } else {
        bad.add('${f.name}: ${iconErrorText(l, r['code'] as String)}');
      }
    }
    setState(() => _errors = bad);
    if (icons.isNotEmpty) await _change((s) => s.add(icons));
  }

  Future<void> _remove(String hash) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        content: Text(l.iconRemoveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Kk.componentsButtonDestructiveBackground,
              foregroundColor: Kk.componentsButtonDestructiveText,
            ),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l.marketRemove),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _change((s) => s.remove(hash));
  }

  Future<void> _assign(String tool, CatalogIcon? icon) => _change(
    (s) => s.assign((now) {
      final r = userIconSet(
        tools: now,
        tool: tool,
        icon: icon?.sha256,
        toolViewBox: ToolIcons.of(tool)!.viewBox,
        iconViewBox: icon?.icon.viewBox,
        now: DateTime.timestamp().toIso8601String().replaceFirst(
          RegExp(r'(\.\d{3})\d*Z$'),
          r'$1Z',
        ),
      );
      return r['ok'] == true ? r['tools'] as Assignments : null;
    }),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(userIconsProvider).value;
    final catalog = state?.catalog ?? const <CatalogIcon>[];
    final tools = state?.tools ?? const <String, Map<String, Object?>>{};
    final mine = [
      for (final c in catalog)
        if (c.productId == null) c,
    ];
    Widget chip(String label, bool selected, ToolIcon icon, VoidCallback on) =>
        ChoiceChip(
          label: Semantics(label: label, child: IconPreview(icon)),
          tooltip: label,
          selected: selected,
          onSelected: (_) => on(),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l.iconTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(KkjTokens.spacing4),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(onPressed: _add, child: Text(l.iconAdd)),
            ),
            for (final e in _errors)
              Semantics(
                liveRegion: true,
                child: Text(
                  e,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            for (final (i, c) in mine.indexed)
              ListTile(
                key: ValueKey(c.sha256),
                leading: IconPreview(c.icon),
                title: Text(iconLabel(l, c, i)),
                trailing: IconButton(
                  tooltip: l.iconRemove(iconLabel(l, c, i)),
                  icon: const Icon(Icons.close),
                  onPressed: () => _remove(c.sha256),
                ),
              ),
            // The built-in files are loaded at app start.
            for (final id in _toolIds)
              if (ToolIcons.of(id) case final builtIn?) ...[
                const SizedBox(height: KkjTokens.spacing4),
                Text(_toolName(l, id), style: theme.textTheme.titleSmall),
                Wrap(
                  spacing: KkjTokens.spacing2,
                  runSpacing: KkjTokens.spacing2,
                  children: [
                    for (final (n, c) in [
                      null,
                      ...catalog.where(
                        (c) => fitsViewBox(c.icon, builtIn.viewBox),
                      ),
                    ].indexed)
                      if (c == null)
                        chip(
                          l.iconBuiltIn,
                          !catalog.any(
                            (x) =>
                                x.sha256 == tools[id]?['icon'] &&
                                fitsViewBox(x.icon, builtIn.viewBox),
                          ),
                          builtIn,
                          () => _assign(id, null),
                        )
                      else
                        chip(
                          iconLabel(l, c, n - 1),
                          tools[id]?['icon'] == c.sha256,
                          c.icon,
                          () => _assign(id, c),
                        ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }
}
