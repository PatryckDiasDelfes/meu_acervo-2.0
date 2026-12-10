import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class AcervoNavigation extends StatelessWidget {
  const AcervoNavigation({
    super.key,
    required this.location,
    required this.child,
    this.guest = false,
  });

  final String location;
  final bool guest;
  final StatefulNavigationShell child;

  static const _destinations = [
    (path: '/acervo', label: 'Acervo', icon: LucideIcons.library),
    (path: '/leitura', label: 'Leitura', icon: LucideIcons.bookOpen),
    (path: '/', label: 'Home', icon: LucideIcons.house),
    (path: '/perfil', label: 'Perfil', icon: LucideIcons.userRound),
    (
      path: '/configuracoes',
      label: 'Configurações',
      icon: LucideIcons.settings,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final branches = guest ? const [0, 2] : const [0, 1, 2, 3, 4];
    final destinations = branches.map((index) => _destinations[index]).toList();
    final current = destinations.indexWhere(
      (item) =>
          location == item.path ||
          (item.path != '/' && location.startsWith('${item.path}/')),
    );
    final selectedIndex = current < 0 ? branches.indexOf(2) : current;
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        return Scaffold(
          backgroundColor: colors.surface,
          body: Row(
            children: [
              if (desktop) ...[
                SafeArea(
                  right: false,
                  child: Container(
                    width: 248,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      border: Border(
                        right: BorderSide(color: colors.outlineVariant),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 26, 18, 22),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: colors.primary,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  LucideIcons.bookOpen,
                                  color: colors.onPrimary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Meu Acervo',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Text(
                                      'Sua vida entre livros',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: colors.outlineVariant),
                        const SizedBox(height: 12),
                        Expanded(
                          child: NavigationRail(
                            backgroundColor: Colors.transparent,
                            extended: true,
                            minExtendedWidth: 248,
                            selectedIndex: selectedIndex,
                            onDestinationSelected: (index) =>
                                child.goBranch(branches[index]),
                            labelType: NavigationRailLabelType.none,
                            useIndicator: true,
                            indicatorColor: colors.primaryContainer,
                            leading: const SizedBox(height: 4),
                            destinations: [
                              for (final item in destinations)
                                NavigationRailDestination(
                                  icon: Icon(item.icon),
                                  selectedIcon: Icon(
                                    item.icon,
                                    color: colors.onPrimaryContainer,
                                  ),
                                  label: Text(item.label),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                          child: Text(
                            'Organize. Leia. Colecione.',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              Expanded(
                child: ColoredBox(color: colors.surface, child: child),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(
                      top: BorderSide(color: colors.outlineVariant),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: NavigationBar(
                          animationDuration:
                              MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          selectedIndex: selectedIndex,
                          onDestinationSelected: (index) =>
                              child.goBranch(branches[index]),
                          destinations: [
                            for (final item in destinations)
                              NavigationDestination(
                                label: item.label,
                                icon: Icon(item.icon),
                                selectedIcon: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.primaryContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Icon(
                                      item.icon,
                                      color: colors.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
