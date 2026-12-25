import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design_tokens/build/tokens.dart';
import '../l10n/app_localizations.dart';
import '../market/market_screen.dart';
import 'folder_sidebar.dart';
import 'library.dart';
import 'providers.dart';
import 'settings.dart';
import 'tutorial.dart';

const double expandedMinWidth = 840; // dp: sidebar expanded at or above
const double collapsedMinWidth = 600; // dp: collapsed rail at or above
// Scale-based: 5 x spacing-7. The tokens define no sidebar width.
const double _sidebarWidth = KkjTokens.spacing7 * 5;

const _hitBox = BoxConstraints(
  minWidth: KkjTokens.spacingHitMinAndroid,
  minHeight: KkjTokens.spacingHitMinAndroid,
);

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  void _closeDrawer() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _openSettings() {
    final nav = Navigator.of(context);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  void _openMarket() {
    final nav = Navigator.of(context);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) nav.pop();
    nav.push(MaterialPageRoute<void>(builder: (_) => const MarketScreen()));
  }

  // The trash is a folder-like place of the library: the sidebar stays and
  // picking any folder leaves it (Story 23.2).
  bool _trashOpen = false;

  void _openTrash() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
    setState(() => _trashOpen = true);
  }

  void _folderSelected() {
    _closeDrawer();
    if (_trashOpen) setState(() => _trashOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final expanded = width >= expandedMinWidth;
    final collapsed = !expanded && width >= collapsedMinWidth;
    final sidebarColor = theme.colorScheme.surfaceContainerHighest;

    final sidebar = _Sidebar(
      width: _sidebarWidth,
      color: sidebarColor,
      onSettings: _openSettings,
      onMarket: _openMarket,
      onTrash: _openTrash,
      trashOpen: _trashOpen,
      onFolderSelected: _folderSelected,
    );

    // Phone: keep the header clear of the floating menu button.
    final inset = expanded || collapsed ? 0.0 : KkjTokens.spacingHitMinAndroid;
    final library = _trashOpen
        ? TrashView(headerStartInset: inset)
        : LibraryScreen(headerStartInset: inset);

    final Widget body;
    if (expanded) {
      body = Row(
        children: [
          sidebar,
          Expanded(child: library),
        ],
      );
    } else if (collapsed) {
      body = Row(
        children: [
          Container(
            color: sidebarColor,
            padding: const EdgeInsets.all(KkjTokens.spacing2),
            child: Column(
              children: [
                IconButton(
                  tooltip: l10n.openSidebar,
                  constraints: _hitBox,
                  icon: const Icon(Icons.menu),
                  onPressed: _openDrawer,
                ),
                const Spacer(),
                IconButton(
                  key: TutorialKeys.marketRail,
                  tooltip: l10n.market,
                  constraints: _hitBox,
                  icon: const Icon(Icons.storefront_outlined),
                  onPressed: _openMarket,
                ),
                IconButton(
                  tooltip: l10n.trash,
                  constraints: _hitBox,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _openTrash,
                ),
                IconButton(
                  tooltip: l10n.settings,
                  constraints: _hitBox,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: _openSettings,
                ),
              ],
            ),
          ),
          Expanded(child: library),
        ],
      );
    } else {
      body = Stack(
        children: [
          Positioned.fill(child: library),
          PositionedDirectional(
            top: KkjTokens.spacing2,
            start: KkjTokens.spacing2,
            child: IconButton(
              tooltip: l10n.openSidebar,
              constraints: _hitBox,
              icon: const Icon(Icons.menu),
              onPressed: _openDrawer,
            ),
          ),
        ],
      );
    }

    // The assigned tool icons are read with the signed-in shell.
    return Consumer(
      builder: (_, ref, child) {
        ref.watch(userIconsProvider);
        return child!;
      },
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        label: l10n.productName,
        explicitChildNodes: true,
        child: Scaffold(
          key: _scaffoldKey,
          drawer: expanded ? null : Drawer(child: sidebar),
          body: SafeArea(child: body),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.width,
    required this.color,
    required this.onSettings,
    required this.onMarket,
    required this.onTrash,
    required this.trashOpen,
    required this.onFolderSelected,
  });

  final double width;
  final Color color;
  final VoidCallback onSettings;
  final VoidCallback onMarket;
  final VoidCallback onTrash;
  final bool trashOpen;
  final VoidCallback onFolderSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Container(
      width: width,
      color: color,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(KkjTokens.spacing4),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.productName,
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ),
            Expanded(
              child: FolderSidebarSection(
                onSelected: onFolderSelected,
                hideSelection: trashOpen,
                onMarket: onMarket,
              ),
            ),
            _SidebarItem(
              icon: Icons.delete_outline,
              label: l10n.trash,
              onTap: onTrash,
              selected: trashOpen,
            ),
            _SidebarItem(
              icon: Icons.settings_outlined,
              label: l10n.settings,
              onTap: onSettings,
            ),
            const SizedBox(height: KkjTokens.spacing2),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected
            ? theme.colorScheme.secondaryContainer
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: KkjTokens.spacingHitMinAndroid,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KkjTokens.spacing4,
              ),
              child: Row(
                children: [
                  Icon(icon, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: KkjTokens.spacing3),
                  Text(label, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
