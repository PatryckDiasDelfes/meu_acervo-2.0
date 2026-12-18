import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

import '../../data/admin_repository.dart';
import '../../domain/entities/admin_account.dart';
import '../../domain/entities/catalog_health.dart';
import '../controllers/admin_controller.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key, required this.api});
  final AcervoApi api;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AdminController(RestAdminRepository(api))..load(),
    child: const _AdminDashboardContent(),
  );
}

class _AdminDashboardContent extends StatelessWidget {
  const _AdminDashboardContent();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AdminController>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saúde do Catálogo'),
        actions: [
          IconButton(
            tooltip: 'Atualizar indicadores',
            onPressed: controller.loading ? null : controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageIntro(
                eyebrow: 'Área administrativa',
                title: 'Saúde do Catálogo',
                description: 'Acompanhe a qualidade do catálogo global e controle quem pode administrar a plataforma.',
                icon: Icons.health_and_safety_outlined,
              ),
              if (controller.loading) const LinearProgressIndicator(),
              if (controller.error != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.error_outline),
                    title: const Text('Não foi possível carregar os dados'),
                    subtitle: Text(controller.error!),
                    trailing: IconButton(
                      onPressed: controller.load,
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                ),
              if (controller.message != null)
                Semantics(liveRegion: true, child: Text(controller.message!)),
              if (controller.health case final health?) ...[
                _HealthSummary(health: health),
                const SizedBox(height: 20),
                Text(
                  'Completude dos metadados',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                _MetricRow(
                  label: 'ISBN ausente',
                  value: health.missingIsbn,
                  total: health.editions,
                ),
                _MetricRow(
                  label: 'Autor ausente',
                  value: health.missingAuthor,
                  total: health.editions,
                ),
                _MetricRow(
                  label: 'Editora ausente',
                  value: health.missingPublisher,
                  total: health.editions,
                ),
                _MetricRow(
                  label: 'Formato não identificado',
                  value: health.missingFormat,
                  total: health.editions,
                ),
                const SizedBox(height: 20),
                Text(
                  'Saúde das fontes ISBN',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Métricas agregadas das consultas externas; consultas atendidas pelo cache não entram nesta contagem.',
                ),
                if (health.sources.isEmpty)
                  const Card(
                    child: ListTile(
                      title: Text('Nenhuma consulta externa registrada ainda.'),
                    ),
                  ),
                for (final source in health.sources)
                  Card(
                    child: ListTile(
                      title: Text(_sourceName(source.provider)),
                      subtitle: Text(
                        '${source.successRate.toStringAsFixed(1)}% de sucesso · ${source.averageLatencyMs} ms médios · ${source.failures} falhas · ${source.misses} ISBNs ausentes',
                      ),
                      trailing: Text('${source.requests} consultas'),
                    ),
                  ),
                const SizedBox(height: 20),
                Text('Fila de revisão', style: theme.textTheme.titleLarge),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.fact_check_outlined),
                        title: const Text('Correções bibliográficas pendentes'),
                        trailing: Text('${health.pendingCorrections}'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.publish_outlined),
                        title: const Text('Publicações aguardando moderação'),
                        trailing: Text('${health.pendingPublications}'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Administradores e usuários',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                controller.isOwner
                    ? 'Novas contas recebem acesso comum. Somente esta conta proprietária pode conceder ou revogar o papel administrativo.'
                    : 'Você pode consultar os papéis, mas somente delfesne@gmail.com pode conceder ou revogar o papel administrativo.',
              ),
              if (controller.accounts.isEmpty && !controller.loading)
                const Card(
                  child: ListTile(title: Text('Nenhuma conta encontrada.')),
                ),
              for (final account in controller.accounts)
                _AccountTile(account: account, canManage: controller.isOwner),
            ],
          ),
        ),
      ),
    );
  }
}

String _sourceName(String provider) => switch (provider) {
  'open_library' => 'Open Library',
  'brasil_api' => 'Brasil API',
  'google_books' => 'Google Books',
  _ => provider,
};

class _HealthSummary extends StatelessWidget {
  const _HealthSummary({required this.health});
  final CatalogHealth health;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: MediaQuery.sizeOf(context).width > 620 ? 4 : 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 1.65,
    children: [
      _MetricCard(label: 'Obras publicadas', value: health.works),
      _MetricCard(label: 'Edições', value: health.editions),
      _MetricCard(label: 'Edições completas', value: health.completeMetadata),
      _MetricCard(label: 'Metadados externos', value: health.externalMetadata),
      _MetricCard(label: 'Cadastros manuais', value: health.manualMetadata),
      _MetricCard(
        label: 'Origem desconhecida',
        value: health.unknownMetadataOrigin,
      ),
      _MetricCard(
        label: 'Pendências',
        value: health.pendingCorrections + health.pendingPublications,
      ),
    ],
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.total,
  });
  final String label;
  final int value;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : (value / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text('$value de $total'),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: ratio),
        ],
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({required this.account, required this.canManage});
  final AdminAccount account;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<AdminController>();
    return Card(
      child: ListTile(
        leading: Icon(
          account.isAdmin ? Icons.admin_panel_settings : Icons.person_outline,
        ),
        title: Text(account.email),
        subtitle: Text(
          account.isOwner
              ? 'Administrador proprietário'
              : account.isAdmin
              ? 'Administrador'
              : 'Usuário comum',
        ),
        trailing: canManage && !account.isOwner
            ? PopupMenuButton<String>(
                enabled: !controller.saving,
                tooltip: 'Alterar permissões',
                onSelected: (role) async {
                  final makeAdmin = role == 'admin';
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(
                        makeAdmin
                            ? 'Conceder administração?'
                            : 'Revogar administração?',
                      ),
                      content: Text(
                        makeAdmin
                            ? 'A conta ${account.email} poderá acessar o painel global e administrar permissões.'
                            : 'A conta ${account.email} perderá o acesso administrativo.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Confirmar'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    await controller.setRole(
                      email: account.email,
                      admin: makeAdmin,
                    );
                  }
                },
                itemBuilder: (_) => [
                  if (!account.isAdmin)
                    const PopupMenuItem(
                      value: 'admin',
                      child: Text('Conceder administrador'),
                    )
                  else
                    const PopupMenuItem(
                      value: 'user',
                      child: Text('Revogar administrador'),
                    ),
                ],
              )
            : null,
      ),
    );
  }
}
