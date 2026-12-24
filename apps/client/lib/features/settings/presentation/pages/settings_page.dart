import '../widgets/book_currency_settings_card.dart';
import '../widgets/account_settings_card.dart';
import '../widgets/appearance_settings_card.dart';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.offlineMode = false});

  final bool offlineMode;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageIntro(
                eyebrow: 'Preferências',
                title: 'Personalize seu espaço',
                description: 'Ajuste a experiência de leitura, sua conta e os recursos da comunidade.',
                icon: LucideIcons.settings,
              ),
              Text('Aparência', style: text.titleLarge),
              const SizedBox(height: 8),
              const AppearanceSettingsCard(),
              const SizedBox(height: 24),
              Text('Acervo', style: text.titleLarge),
              const SizedBox(height: 8),
              const BookCurrencySettingsCard(),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(LucideIcons.hardDrive),
                  title: const Text('Armazenamento'),
                  subtitle: const Text(
                    'Consulte o espaço usado por capas baixadas e arquivos EPUB.',
                  ),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => context.push('/configuracoes/armazenamento'),
                ),
              ),
              const SizedBox(height: 24),
              if (!offlineMode) Text('Leitura', style: text.titleLarge),
              if (!offlineMode) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(LucideIcons.target),
                    title: const Text('Meta diária'),
                    subtitle: const Text('Abrir o Paginômetro'),
                    onTap: () => context.push('/paginometro'),
                    trailing: const Icon(LucideIcons.chevronRight),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Conta e comunidade', style: text.titleLarge),
              ] else ...[
                const SizedBox(height: 24),
                Text('Modo local', style: text.titleLarge),
                const SizedBox(height: 8),
                const Card(
                  child: ListTile(
                    leading: Icon(LucideIcons.wifiOff),
                    title: Text('Configurações disponíveis neste dispositivo'),
                    subtitle: Text(
                      'Suas preferências de aparência são salvas localmente. Recursos de conta e sincronização ficam disponíveis após entrar.',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (!offlineMode) const AccountSettingsCard(),
              const SizedBox(height: 24),
              Text('Sobre o Meu Acervo', style: text.titleLarge),
              const SizedBox(height: 8),
              const Card(
                child: ListTile(
                  leading: Icon(LucideIcons.bookOpen),
                  title: Text('Meu Acervo'),
                  subtitle: Text(
                    'Biblioteca pessoal, leitura e comunidade literária.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
