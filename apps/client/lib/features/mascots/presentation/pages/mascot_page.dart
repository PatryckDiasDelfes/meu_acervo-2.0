import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/features/loans/presentation/controllers/organization_controller.dart';

class MascotPage extends StatefulWidget {
  const MascotPage({super.key});

  @override
  State<MascotPage> createState() => _MascotPageState();
}

class _MascotPageState extends State<MascotPage> {
  late final MascotController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MascotController(context.read<OrganizationRepository>());
    _controller.addListener(_onUpdate);
    _controller.load();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    _controller.dispose();
    super.dispose();
  }

  IconData _rewardIcon(String id) => switch (id) {
    'bronze_paw' => Icons.pets,
    'blue_scarf' => Icons.checkroom,
    'golden_crown' => Icons.workspace_premium,
    _ => Icons.auto_awesome,
  };

  Color _rewardColor(String? id) => switch (id) {
    'bronze_paw' => const Color(0xff955d30),
    'blue_scarf' => const Color(0xff275cc6),
    'golden_crown' => const Color(0xffb58113),
    _ => Theme.of(context).colorScheme.primary,
  };

  Widget _avatar(String? equipped, String? stage) {
    final accent = _rewardColor(equipped ?? stage);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 152,
      height: 152,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          accent.withValues(alpha: 0.19),
          Theme.of(context).colorScheme.surface,
        ),
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: stage == null ? 2 : 4),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const ExcludeSemantics(
            child: Text('🐈', style: TextStyle(fontSize: 78)),
          ),
          if (equipped == 'golden_crown')
            const Positioned(
              top: 3,
              child: ExcludeSemantics(
                child: Text('👑', style: TextStyle(fontSize: 33)),
              ),
            ),
          if (equipped == 'blue_scarf')
            Positioned(
              bottom: 41,
              right: 32,
              child: Transform.rotate(
                angle: -.18,
                child: Container(
                  width: 36,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          if (equipped == 'bronze_paw')
            Positioned(
              bottom: 9,
              right: 16,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: accent,
                child: const Icon(Icons.pets, color: Colors.white, size: 17),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Mascote')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Builder(
            builder: (_) {
              if (c.busy && c.mascot == null) {
                return const CircularProgressIndicator();
              }
              if (c.error != null && c.mascot == null) {
                return OutlinedButton(
                  onPressed: _controller.load,
                  child: const Text('Tentar carregar o mascote novamente'),
                );
              }
              final mascot = c.mascot!;
              final earned = mascot.xp % mascot.xpPerLevel;
              final unlocked = mascot.rewards.where((r) => r.unlocked).toList()
                ..sort((a, b) => a.level.compareTo(b.level));
              final stage = unlocked.isEmpty ? null : unlocked.last.id;

              return SingleChildScrollView(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const PageIntro(
                          eyebrow: 'Companheiro de leitura',
                          title: 'Seu mascote',
                          description:
                              'Acompanhe sua evolução, desbloqueie recompensas e personalize seu companheiro.',
                          icon: Icons.pets_outlined,
                        ),
                        _avatar(mascot.equippedReward, stage),
                        Text(
                          mascot.name,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text('${mascot.breed} · ${mascot.coat}'),
                        Text('Nível ${mascot.level} · ${mascot.xp} XP'),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: earned / mascot.xpPerLevel,
                          semanticsLabel: 'Progresso até o próximo nível',
                          semanticsValue: '$earned de ${mascot.xpPerLevel} XP',
                        ),
                        Text(
                          '${mascot.xpPerLevel - earned} XP para o próximo nível',
                        ),
                        const SizedBox(height: 12),
                        Text(mascot.personality, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Recompensas',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        for (final reward in mascot.rewards)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              _rewardIcon(reward.id),
                              color: reward.unlocked
                                  ? _rewardColor(reward.id)
                                  : Theme.of(context).disabledColor,
                            ),
                            title: Text(reward.name),
                            subtitle: Text(
                              mascot.equippedReward == reward.id
                                  ? 'Equipada'
                                  : reward.unlocked
                                  ? 'Desbloqueada'
                                  : 'Desbloqueia no nível ${reward.level}',
                            ),
                            trailing: reward.unlocked
                                ? TextButton(
                                    onPressed: () => _controller.equipReward(
                                      mascot.equippedReward == reward.id
                                          ? null
                                          : reward.id,
                                    ),
                                    child: Text(
                                      mascot.equippedReward == reward.id
                                          ? 'Retirar'
                                          : 'Equipar',
                                    ),
                                  )
                                : const Icon(
                                    Icons.lock_outline,
                                    semanticLabel: 'Bloqueada',
                                  ),
                          ),
                        TextButton(
                          onPressed: () => context.go('/'),
                          child: const Text('Voltar ao acervo'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
