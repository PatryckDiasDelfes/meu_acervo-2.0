import 'package:meu_acervo/shared/widgets/form_screen.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_thumbnail.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';
import 'package:meu_acervo/features/loans/presentation/controllers/organization_controller.dart';

String _loanDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

class CopyActionsDialog extends StatefulWidget {
  const CopyActionsDialog({
    super.key,
    required this.acervo,
    required this.copy,
    this.destinations = const [],
  });

  final Acervo acervo;
  final Copy copy;
  final List<Acervo> destinations;

  @override
  State<CopyActionsDialog> createState() => _CopyActionsDialogState();
}

class _CopyActionsDialogState extends State<CopyActionsDialog> {
  final _shelfName = TextEditingController();
  final _borrower = TextEditingController();
  final _loanId = const Uuid().v4();
  String? _lastShelfName;
  String? _newShelfId;
  DateTime? _dueDate;

  late final CopyActionsController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CopyActionsController(
      context.read<OrganizationRepository>(),
      widget.acervo.id,
      widget.copy.id,
    );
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
    _shelfName.dispose();
    _borrower.dispose();
    super.dispose();
  }

  void _createShelf() {
    final name = _shelfName.text.trim();
    if (name.isEmpty) {
      setState(() => _controller.message = 'Informe o nome da estante.');
      return;
    }
    if (_lastShelfName != name) {
      _lastShelfName = name;
      _newShelfId = const Uuid().v4();
    }
    _controller.createShelf(_newShelfId!, name).then((_) {
      if (mounted) _shelfName.clear();
    });
  }

  Future<void> _confirmAndMove() async {
    final dest = _controller.selectedShelfId;
    if (dest == null) return;
    final currentShelf = _controller.location?.shelf;
    final destShelf = _controller.shelves
        .where((s) => s.id == dest)
        .firstOrNull;
    if (destShelf == null) return;

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Confirmar mudança de estante'),
        content: Text(
          'Mover este exemplar de ${currentShelf?.name ?? 'Sem estante'} para ${destShelf.name}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    await _controller.moveCopy();
  }

  Future<void> _pickDueDate() async {
    final today = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 20, today.month, today.day),
      helpText: 'Escolher vencimento',
      cancelText: 'Cancelar',
      confirmText: 'Definir prazo',
    );
    if (mounted && value != null) setState(() => _dueDate = value);
  }

  void _lend() {
    _controller.createLoan(_loanId, _borrower.text, _dueDate);
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final location = c.location;
    final shelf = location?.shelf;
    final loaned = location?.loaned ?? false;

    return PopScope(
      canPop: !c.busy,
      child: FormScreen(
        busy: c.busy,
        title: Text(widget.copy.edition.title),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageIntro(
                eyebrow: 'Detalhes do exemplar',
                title: 'Gerenciar exemplar',
                description:
                    'Organize a localização física ou registre um empréstimo.',
                icon: Icons.inventory_2_outlined,
              ),
              Row(
                children: [
                  SizedBox(
                    width: 88,
                    height: 132,
                    child: CoverThumbnail(
                      editionId: widget.copy.edition.id,
                      allowExternal: widget.copy.edition.allowsExternalCover,
                      coverIsbn: widget.copy.edition.isbn,
                      coverAuthor: widget.copy.edition.author,
                      coverPublisher: widget.copy.edition.publisher,
                      title: widget.copy.edition.title,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.copy.edition.label,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Lote original · ${widget.copy.ordinal} de ${widget.copy.quantity}',
                        ),
                        if (widget.copy.edition.publisher case final publisher?)
                          Text(publisher),
                        if (widget.copy.edition.isbn case final isbn?)
                          Text('ISBN $isbn'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (c.busy) const LinearProgressIndicator(),
              if (c.message case final message?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Semantics(liveRegion: true, child: Text(message)),
                ),
              if (location == null)
                TextButton(
                  onPressed: c.busy ? null : _controller.load,
                  child: const Text('Atualizar'),
                )
              else ...[
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(LucideIcons.mapPin),
                  title: const Text('Localização'),
                  subtitle: Text(shelf?.name ?? 'Sem estante'),
                ),
                const SizedBox(height: 12),
                if (loaned) ...[
                  const Text('Exemplar indisponível durante o empréstimo.'),
                  OutlinedButton(
                    onPressed: c.busy
                        ? null
                        : () {
                            Navigator.pop(context);
                            context.push('/emprestimos');
                          },
                    child: const Text('Ver empréstimos'),
                  ),
                ] else ...[
                  if (widget.destinations.isNotEmpty)
                    PopupMenuButton<Acervo>(
                      enabled: !c.busy,
                      itemBuilder: (_) => [
                        for (final item in widget.destinations)
                          PopupMenuItem(value: item, child: Text(item.name)),
                      ],
                      onSelected: (item) async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (dialog) => AlertDialog(
                            title: Text('Mover para ${item.name}?'),
                            content: const Text(
                              'Somente este exemplar será movido. Ele ficará sem estante.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialog),
                                child: const Text('Cancelar'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(dialog, true),
                                child: const Text('Mover'),
                              ),
                            ],
                          ),
                        );
                        if (context.mounted && ok == true) {
                          Navigator.pop(context, item);
                        }
                      },
                      child: const ListTile(
                        title: Text('Mover para outro acervo'),
                        trailing: Icon(Icons.arrow_drop_down),
                      ),
                    ),
                  ...[
                    DropdownButtonFormField<String>(
                      key: ValueKey(c.selectedShelfId),
                      initialValue: c.selectedShelfId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Estante de destino',
                        hintText: 'Sem estante',
                      ),
                      items: [
                        for (final s in c.shelves)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: c.busy || c.shelves.isEmpty
                          ? null
                          : (v) => _controller.selectShelf(v),
                    ),
                    TextButton(
                      onPressed:
                          c.busy ||
                              c.selectedShelfId == null ||
                              c.selectedShelfId == shelf?.id
                          ? null
                          : _confirmAndMove,
                      child: const Text('Mover exemplar'),
                    ),
                  ],
                  TextField(
                    controller: _shelfName,
                    maxLength: 120,
                    enabled: !c.busy,
                    decoration: const InputDecoration(
                      labelText: 'Nome da nova estante',
                      counterText: '',
                    ),
                  ),
                  TextButton(
                    onPressed: c.busy ? null : _createShelf,
                    child: const Text('Criar estante'),
                  ),
                  const Divider(),
                  Text(
                    'Emprestar exemplar',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _borrower,
                    enabled: !c.busy,
                    decoration: const InputDecoration(
                      labelText: 'Código da conta destinatária',
                      helperText: 'O destinatário pode copiar o código em Configurações.',
                      helperMaxLines: 2,
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: c.busy ? null : _pickDueDate,
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          _dueDate == null
                              ? 'Definir prazo (opcional)'
                              : 'Vence em ${_loanDate(_dueDate!)}',
                        ),
                      ),
                      if (_dueDate != null)
                        IconButton(
                          onPressed: c.busy
                              ? null
                              : () => setState(() => _dueDate = null),
                          tooltip: 'Remover prazo',
                          icon: const Icon(Icons.clear),
                        ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: c.busy ? null : _lend,
                    child: const Text('Registrar empréstimo'),
                  ),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: c.busy ? null : () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}
