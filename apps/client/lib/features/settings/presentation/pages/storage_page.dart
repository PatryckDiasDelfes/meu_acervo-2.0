import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/storage_controller.dart';

class StoragePage extends StatefulWidget {
  const StoragePage({super.key, required this.accountId});

  final String accountId;

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  late StorageController _controller;
  late Future<StorageOverview> _overview;
  final Set<String> _busyBooks = {};
  bool _clearingCovers = false;

  @override
  void initState() {
    super.initState();
    _controller = StorageController(widget.accountId);
    _overview = _controller.load();
  }

  void _reload() {
    setState(() => _overview = _controller.load());
  }

  Future<void> _clearCovers() async {
    final current = await _overview;
    if (!mounted || current.downloadedCoverBytes == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Limpar capas baixadas?'),
        content: Text(
          'Serão removidas ${_formatBytes(current.downloadedCoverBytes)} de capas baixadas de fontes externas. Elas poderão ser baixadas novamente. Capas personalizadas e miniaturas privadas serão preservadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Limpar capas'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _clearingCovers = true);
    try {
      await _controller.clearDownloadedCovers();
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cache de capas externas limpo.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível limpar as capas. Tente novamente.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _clearingCovers = false);
    }
  }

  Future<void> _removeEpub(EpubStorageItem item) async {
    if ((!item.hasLocalFile && !item.pendingCleanup) ||
        _busyBooks.contains(item.id))
      return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remover arquivo local?'),
        content: Text(
          'O arquivo de “${item.title}” será removido deste dispositivo. O livro, o progresso, os checkpoints, as notas e os destaques serão preservados. Para voltar a ler, será necessário selecionar o EPUB original.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remover arquivo'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busyBooks.add(item.id));
    try {
      await _controller.removeEpubFile(item.id);
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Arquivo de “${item.title}” removido.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Não foi possível remover o arquivo. Tente novamente.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      _reload();
    } finally {
      if (mounted) setState(() => _busyBooks.remove(item.id));
    }
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KiB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Armazenamento'),
        leading: IconButton(
          tooltip: 'Voltar',
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: FutureBuilder<StorageOverview>(
            future: _overview,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.hardDrive, size: 36),
                        const SizedBox(height: 12),
                        const Text('Não foi possível medir o armazenamento.'),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _reload,
                          icon: const Icon(LucideIcons.refreshCw),
                          label: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final overview = snapshot.data!;
              final epubs = overview.epubs.items;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(LucideIcons.image),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Capas baixadas de fontes externas',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatBytes(overview.downloadedCoverBytes),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Miniaturas externas usadas para exibir capas sem conexão.',
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed:
                                _clearingCovers ||
                                    overview.downloadedCoverBytes == 0
                                ? null
                                : _clearCovers,
                            icon: _clearingCovers
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(LucideIcons.trash2),
                            label: const Text('Limpar capas baixadas'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(LucideIcons.bookOpen),
                              SizedBox(width: 8),
                              Text(
                                'EPUBs neste dispositivo',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _formatBytes(overview.epubs.totalBytes),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          if (epubs.isEmpty)
                            const Text('Nenhum EPUB salvo neste dispositivo.')
                          else
                            for (final item in epubs) ...[
                              const Divider(),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(item.title),
                                subtitle: Text(
                                  item.pendingCleanup
                                      ? '${_formatBytes(item.bytes ?? 0)} · Exclusão pendente'
                                      : item.hasLocalFile
                                          ? '${_formatBytes(item.bytes ?? 0)} · Arquivo disponível'
                                          : 'Arquivo não disponível neste dispositivo',
                                ),
                                trailing:
                                    item.hasLocalFile || item.pendingCleanup
                                    ? IconButton(
                                        tooltip: item.pendingCleanup
                                            ? 'Tentar remover arquivo novamente'
                                            : 'Remover arquivo local',
                                        onPressed: _busyBooks.contains(item.id)
                                            ? null
                                            : () => _removeEpub(item),
                                        icon: _busyBooks.contains(item.id)
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              )
                                            : const Icon(LucideIcons.trash2),
                                      )
                                    : null,
                              ),
                            ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
