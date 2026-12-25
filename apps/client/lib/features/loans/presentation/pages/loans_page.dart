import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/loans/domain/entities/organization.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';
import 'package:meu_acervo/features/loans/presentation/controllers/organization_controller.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

String _loanDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

class LoansPage extends StatefulWidget {
  const LoansPage({super.key});

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  late final LoansController _controller;
  String _query = '';
  String _stateFilter = 'all';

  @override
  void initState() {
    super.initState();
    _controller = LoansController(context.read<OrganizationRepository>());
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

  Future<void> _act(String id, String action) async {
    if (action == 'request_cancellation' || action == 'confirm_cancellation') {
      final request = action == 'request_cancellation';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(
            request ? 'Solicitar cancelamento?' : 'Confirmar cancelamento?',
          ),
          content: Text(
            request
                ? 'O exemplar fica reservado até o destinatário confirmar.'
                : 'A confirmação encerra o empréstimo e libera o exemplar.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Voltar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    await _controller.updateState(id, action);
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final code = context.read<SessionController>().session?.user.id;
    final pending = c.notifications.where((n) => !n.read).toList();

    final activeAll =
        c.loans
            .where(
              (loan) => loan.state != 'returned' && loan.state != 'cancelled',
            )
            .toList()
          ..sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue));
    final overdue = activeAll.where((loan) => loan.isOverdue).length;
    final filtered = c.loans.where((loan) {
      final query = _query.trim().toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          loan.title.toLowerCase().contains(query) ||
          loan.edition.toLowerCase().contains(query);
      final matchesState = switch (_stateFilter) {
        'overdue' => loan.isOverdue,
        'all' => true,
        _ => loan.state == _stateFilter,
      };
      return matchesQuery && matchesState;
    }).toList();
    final active =
        filtered
            .where(
              (loan) => loan.state != 'returned' && loan.state != 'cancelled',
            )
            .toList()
          ..sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue));
    final history = filtered.where(
      (loan) => loan.state == 'returned' || loan.state == 'cancelled',
    );
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Empréstimos'),
        actions: [
          IconButton(
            tooltip: 'Atualizar empréstimos',
            onPressed: c.busy ? null : _controller.load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PageIntro(
                eyebrow: 'Compartilhe histórias',
                title: 'Empréstimos',
                description: 'Acompanhe livros emprestados, recebimentos, devoluções e seu histórico.',
                icon: LucideIcons.arrowLeftRight,
              ),
              if (c.loans.isNotEmpty) ...[
                Card(
                  child: ListTile(
                    leading: const Icon(LucideIcons.arrowLeftRight),
                    title: Text(
                      '${activeAll.length} ${activeAll.length == 1 ? 'empréstimo ativo' : 'empréstimos ativos'}',
                    ),
                    subtitle: Text(
                      overdue == 0
                          ? 'Acompanhe recebimentos e devoluções'
                          : '$overdue ${overdue == 1 ? 'empréstimo atrasado' : 'empréstimos atrasados'}',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Buscar por livro ou edição',
                  prefixIcon: Icon(Icons.search),
                  counterText: '',
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final option in const [
                    ('all', 'Todos'),
                    ('pending_receipt', 'Aguardando'),
                    ('borrowed', 'Emprestados'),
                    ('return_requested', 'Devolução'),
                    ('cancel_requested', 'Cancelamento'),
                    ('overdue', 'Atrasados'),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: _stateFilter == option.$1,
                      onSelected: (_) =>
                          setState(() => _stateFilter = option.$1),
                    ),
                ],
              ),
              if (code != null)
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Código copiado.')),
                      );
                    }
                  },
                  child: const Text('Copiar meu código de conta'),
                ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.error case final error?) Text(error),
              if (pending.isNotEmpty) ...[
                Text(
                  'Notificações',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final n in pending)
                  ListTile(
                    title: Text(n.title),
                    subtitle: Text(switch (n.kind) {
                      'pending_receipt' =>
                        'Há um empréstimo aguardando seu recebimento.',
                      'borrowed' => 'O destinatário confirmou o recebimento.',
                      'return_requested' =>
                        'O destinatário solicitou a devolução.',
                      'returned' => 'O proprietário confirmou a devolução.',
                      'cancel_requested' =>
                        'O proprietário solicitou o cancelamento.',
                      'cancelled' => 'O destinatário confirmou o cancelamento.',
                      'overdue' => 'O prazo do empréstimo venceu.',
                      _ => 'O empréstimo foi atualizado.',
                    }),
                    trailing: IconButton(
                      onPressed: c.busy
                          ? null
                          : () => _controller.markNotificationRead(n.id),
                      tooltip: 'Marcar notificação como lida',
                      icon: const Icon(Icons.done),
                    ),
                  ),
              ],
              if (c.loans.isEmpty && !c.busy)
                const ListTile(title: Text('Nenhum empréstimo registrado.')),
              if (active.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Em andamento', style: text.titleLarge),
                const SizedBox(height: 8),
                for (final loan in active) _loanCard(loan),
              ],
              if (filtered.isEmpty && c.loans.isNotEmpty)
                const ListTile(
                  title: Text('Nenhum empréstimo corresponde aos filtros.'),
                ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Histórico', style: text.titleLarge),
                const SizedBox(height: 8),
                for (final loan in history) _loanCard(loan),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _loanCard(Loan loan) {
    final title = switch (loan.state) {
      'pending_receipt' => 'Aguardando recebimento',
      'borrowed' => 'Emprestado',
      'overdue' => 'Atrasado',
      'return_requested' => 'Devolução solicitada',
      'cancel_requested' => 'Aguardando confirmação do cancelamento',
      'cancelled' => 'Cancelado',
      'returned' => 'Devolvido',
      _ => 'Estado indisponível',
    };
    final (action, label) = switch ((loan.state, loan.isLender)) {
      ('pending_receipt', false) => ('received', 'Confirmar recebimento'),
      ('borrowed', false) => ('request_return', 'Solicitar devolução'),
      ('return_requested', true) => ('confirm_return', 'Confirmar devolução'),
      ('pending_receipt', true) => (
        'request_cancellation',
        'Solicitar cancelamento',
      ),
      ('cancel_requested', false) => (
        'confirm_cancellation',
        'Confirmar cancelamento',
      ),
      _ => (null, null),
    };
    return Card(
      child: ListTile(
        title: Text(loan.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${loan.edition} · ${loan.isLender ? 'Enviado' : 'Recebido'}'),
            Text(title),
            if (loan.dueAt != null)
              Text(
                loan.isOverdue
                    ? 'Atrasado há ${loan.daysOverdue} ${loan.daysOverdue == 1 ? 'dia' : 'dias'} · venceu em ${_loanDate(loan.dueAt!)}'
                    : 'Vencimento em ${_loanDate(loan.dueAt!)}',
                style: loan.isOverdue
                    ? TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      )
                    : null,
              ),
            if (action != null)
              FilledButton(
                onPressed: _controller.busy
                    ? null
                    : () => _act(loan.id, action),
                child: Text(label!),
              ),
          ],
        ),
      ),
    );
  }
}
