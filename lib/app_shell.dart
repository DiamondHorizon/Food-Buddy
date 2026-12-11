import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app_state.dart';
import 'app_theme.dart';
import 'burger_sidebar.dart';
import 'page_header.dart';
import 'pages/contact_page.dart';
import 'pages/faq_page.dart';
import 'pages/home_page.dart';
import 'pages/inventory_page.dart';
import 'pages/preferences.dart';
import 'pages/recipes_page.dart';
import 'platform.dart';

class AppTab {
  final String label;
  final IconData icon;
  final Color accent;
  final List<Color> lightBg;
  final List<Color> darkBg;
  final String? imageAsset;

  const AppTab({
    required this.label,
    required this.icon,
    required this.accent,
    required this.lightBg,
    required this.darkBg,
    this.imageAsset,
  });
}

const appTabs = [
  AppTab(
    label: 'Home',
    icon: Icons.home_outlined,
    accent: AppColors.homeAccent,
    lightBg: AppColors.homeBg,
    darkBg: AppColors.homeBgDark,
  ),
  AppTab(
    label: 'Inventory',
    icon: Icons.kitchen_outlined,
    accent: AppColors.inventoryAccent,
    lightBg: AppColors.inventoryBg,
    darkBg: AppColors.inventoryBgDark,
  ),
  AppTab(
    label: 'Recipes',
    icon: Icons.menu_book_outlined,
    accent: AppColors.recipesAccent,
    lightBg: AppColors.recipesBg,
    darkBg: AppColors.recipesBgDark,
  ),
  AppTab(
    label: 'Settings',
    icon: Icons.settings_outlined,
    accent: AppColors.accountAccent,
    lightBg: AppColors.accountBg,
    darkBg: AppColors.accountBgDark,
  ),
  AppTab(
    label: 'FAQ',
    icon: Icons.help_outline,
    accent: AppColors.faqAccent,
    lightBg: AppColors.faqBg,
    darkBg: AppColors.faqBgDark,
  ),
  AppTab(
    label: 'Contact',
    icon: Icons.support_agent_outlined,
    accent: AppColors.contactAccent,
    lightBg: AppColors.contactBg,
    darkBg: AppColors.contactBgDark,
  ),
];

const _burgerPageCount = 3;
const _settingsIndex = 3;
const _faqIndex = 4;
const _contactIndex = 5;

class AppShell extends StatefulWidget {
  final AppState state;
  const AppShell({super.key, required this.state});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _selected = widget.state.defaultStartupTab.clamp(0, _burgerPageCount - 1);
  bool _menuPinned = false;

  Widget _pageFor(int index) => switch (index) {
        0 => HomePage(state: widget.state),
        1 => InventoryPage(state: widget.state),
        2 => RecipesPage(state: widget.state),
        3 => AccountPage(
            state: widget.state,
            onOpenFaq: () => setState(() => _selected = _faqIndex),
            onOpenContact: () => setState(() => _selected = _contactIndex),
          ),
        4 => FaqPage(
            onOpenContact: () => setState(() => _selected = _contactIndex),
          ),
        _ => ContactPage(
            state: widget.state,
            onOpenFaq: () => setState(() => _selected = _faqIndex),
          ),
      };

  void _closeMenu() => setState(() => _menuPinned = false);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final tab = appTabs[_selected];
        final dark = widget.state.darkMode;
        final custom = widget.state.pageAccents[tab.label];
        final accent = custom ?? tab.accent;
        final background = custom == null
            ? (dark ? tab.darkBg : tab.lightBg)
            : (dark ? AppColors.darkBgFor(custom) : AppColors.lightBgFor(custom));

        final media = MediaQuery.of(context);
        final topInset = media.padding.top;
        final bannerHeight = 56 + topInset;
        final railWidth = media.size.width < narrowBreakpoint ? 64.0 : 112.0;
        final railColor = AppColors.sidebarFor(accent, dark);

        return PopScope(
          canPop: !_menuPinned,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _closeMenu();
          },
          child: AnimatedTheme(
            data: buildAppTheme(accent, dark),
            child: DinerStyle(
              enabled: widget.state.stylizedMenu,
              child: Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    Column(
                      children: [
                        AppBanner(
                          color: accent,
                          topInset: topInset,
                          darkMode: dark,
                          selectedIndex: _selected,
                          diner: widget.state.stylizedMenu,
                          onToggleDarkMode: widget.state.toggleDarkMode,
                          onOpenFaq: () => setState(() => _selected = _faqIndex),
                          onOpenContact: () => setState(() => _selected = _contactIndex),
                          onOpenSettings: () => setState(() => _selected = _settingsIndex),
                        ),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                width: railWidth,
                                color: railColor,
                              ),
                              Expanded(
                                child: TabBackground(
                                  tab: tab,
                                  colors: background,
                                  child: SafeArea(
                                    top: false,
                                    left: false,
                                    child: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 180),
                                      child: KeyedSubtree(
                                        key: ValueKey(_selected),
                                        child: _pageFor(_selected),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_menuPinned)
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _closeMenu,
                        ),
                      ),
                    Positioned(
                      left: 0,
                      top: bannerHeight,
                      right: 0,
                      bottom: 0,
                      child: BurgerFanMenu(
                        railWidth: railWidth,
                        pages: [
                          for (final t in appTabs.take(_burgerPageCount))
                            BurgerPage(t.label, t.icon),
                        ],
                        selected: _selected,
                        pinned: _menuPinned,
                        stylized: widget.state.stylizedMenu,
                        onBurgerTap: () => setState(() => _menuPinned = !_menuPinned),
                        onSelect: (i) => setState(() {
                          _selected = i;
                          _menuPinned = false;
                        }),
                      ),
                    ),
                    if (_menuPinned) ...[
                      Positioned(
                        right: 16,
                        bottom: media.padding.bottom + 16,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Tooltip(
                              message: 'Contact & Feedback',
                              child: FloatingActionButton.small(
                                heroTag: null,
                                backgroundColor: Colors.white,
                                foregroundColor: AppShades.light.ink,
                                onPressed: () => setState(() {
                                  _selected = _contactIndex;
                                  _menuPinned = false;
                                }),
                                child: const Icon(Icons.support_agent_outlined),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Tooltip(
                              message: 'FAQ & Help',
                              child: FloatingActionButton.small(
                                heroTag: null,
                                backgroundColor: Colors.white,
                                foregroundColor: AppShades.light.ink,
                                onPressed: () => setState(() {
                                  _selected = _faqIndex;
                                  _menuPinned = false;
                                }),
                                child: const Icon(Icons.question_mark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class AppBanner extends StatelessWidget {
  final Color color;
  final double topInset;
  final bool darkMode;
  final int selectedIndex;
  final VoidCallback onToggleDarkMode;
  final VoidCallback onOpenFaq;
  final VoidCallback onOpenContact;
  final VoidCallback onOpenSettings;
  final bool diner;

  const AppBanner({
    super.key,
    required this.color,
    required this.topInset,
    required this.darkMode,
    required this.selectedIndex,
    required this.onToggleDarkMode,
    required this.onOpenFaq,
    required this.onOpenContact,
    required this.onOpenSettings,
    this.diner = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = diner ? DinerColors.cream : AppColors.onColor(color);
    final Widget title = diner ? const _DinerLogo() : _LogoText(color: fg);

    final row = Row(
      children: [
        Expanded(
          child: isDesktop
              ? DragToMoveArea(
                  child: SizedBox.expand(
                    child: Align(alignment: Alignment.centerLeft, child: title),
                  ),
                )
              : Align(alignment: Alignment.centerLeft, child: title),
        ),
        IconButton(
          tooltip: 'FAQ & Help',
          onPressed: onOpenFaq,
          color: fg,
          style: IconButton.styleFrom(
            backgroundColor: selectedIndex == _faqIndex
                ? fg.withValues(alpha: 0.2)
                : Colors.transparent,
          ),
          icon: Icon(
            selectedIndex == _faqIndex ? Icons.help : Icons.help_outline,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Contact & Feedback',
          onPressed: onOpenContact,
          color: fg,
          style: IconButton.styleFrom(
            backgroundColor: selectedIndex == _contactIndex
                ? fg.withValues(alpha: 0.2)
                : Colors.transparent,
          ),
          icon: Icon(
            selectedIndex == _contactIndex
                ? Icons.support_agent
                : Icons.support_agent_outlined,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: darkMode ? 'Switch to light mode' : 'Switch to dark mode',
          onPressed: onToggleDarkMode,
          color: fg,
          icon: Icon(darkMode ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Settings and preferences',
          onPressed: onOpenSettings,
          color: fg,
          style: IconButton.styleFrom(
            backgroundColor: selectedIndex == _settingsIndex
                ? fg.withValues(alpha: 0.2)
                : Colors.transparent,
          ),
          icon: Icon(
            selectedIndex == _settingsIndex ? Icons.settings : Icons.settings_outlined,
          ),
        ),
        SizedBox(width: showCustomWindowButtons ? 12 : 16),
        if (showCustomWindowButtons) WindowButtons(color: fg),
      ],
    );

    if (!diner) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 56 + topInset,
        color: color,
        padding: EdgeInsets.only(left: isMac ? 76 : 20, top: topInset),
        child: row,
      );
    }

    final base = Color.lerp(color, Colors.black, 0.12)!;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 56 + topInset,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(base, Colors.white, 0.12)!, base],
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: isMac ? 76 : 20, top: topInset),
              child: row,
            ),
          ),
          Container(
            height: 3,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFF5F5F5), Color(0xFF9E9E9E)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DinerLogo extends StatelessWidget {
  const _DinerLogo();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Food Buddy',
      style: TextStyle(
        fontFamily: DinerColors.fontFamily,
        fontSize: 30,
        height: 1.0,
        color: DinerColors.cream,
        shadows: [Shadow(color: DinerColors.outline, offset: Offset(2, 2))],
      ),
    );
  }
}


class _LogoText extends StatelessWidget {
  final Color color;
  const _LogoText({required this.color});

  static const strokeWidth = 1.8;

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(fontFamily: 'CaveatBrush', fontSize: 28, height: 1.1);
    return Stack(
      children: [
        Text(
          'Food Buddy',
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = color,
          ),
        ),
        Text('Food Buddy', style: base.copyWith(color: color)),
      ],
    );
  }
}

class WindowButtons extends StatelessWidget {
  final Color color;
  const WindowButtons({super.key, this.color = AppColors.bannerText});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _WindowButton(
          color: color,
          icon: Icons.remove,
          tooltip: 'Minimize',
          onTap: () => windowManager.minimize(),
        ),
        _WindowButton(
          color: color,
          icon: Icons.crop_square,
          tooltip: 'Maximize',
          onTap: () async {
            if (await windowManager.isMaximized()) {
              await windowManager.unmaximize();
            } else {
              await windowManager.maximize();
            }
          },
        ),
        _WindowButton(
          color: color,
          icon: Icons.close,
          tooltip: 'Close',
          hoverColor: AppColors.closeHover,
          onTap: () => windowManager.close(),
        ),
      ],
    );
  }
}

class _WindowButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? hoverColor;
  final Color color;

  const _WindowButton({
    required this.color,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.hoverColor,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final hoverBg = widget.hoverColor ?? widget.color.withValues(alpha: 0.12);
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 48,
            height: 56,
            color: _hover ? hoverBg : Colors.transparent,
            child: Icon(widget.icon, size: 18, color: widget.color),
          ),
        ),
      ),
    );
  }
}

class TabBackground extends StatelessWidget {
  final AppTab tab;
  final List<Color> colors;
  final Widget child;
  const TabBackground({
    super.key,
    required this.tab,
    required this.colors,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        image: tab.imageAsset == null
            ? null
            : DecorationImage(
                image: AssetImage(tab.imageAsset!),
                fit: BoxFit.cover,
                opacity: 0.18,
              ),
      ),
      child: child,
    );
  }
}