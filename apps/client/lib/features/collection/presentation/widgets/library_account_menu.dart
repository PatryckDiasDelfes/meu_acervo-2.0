import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';

import '../../../guest_library/presentation/pages/collector_page.dart';
import '../../../guest_library/presentation/controllers/collector.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/data/inventory.dart';
import '../pages/sync_page.dart';
import '../../data/offline_library.dart';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

import '../widgets/catalog_categories.dart';

class LibraryAccountMenu extends StatelessWidget {
  const LibraryAccountMenu({
    super.key,
    required this.library,
    required this.store,
    required this.transfer,
    required this.signOut,
    required this.editShortcut,
  });
  final LibraryController library;
  final OfflineLibrary? store;
  final Future<void> Function(Acervo) transfer;
  final Future<void> Function() signOut, editShortcut;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Configurações',
    onSelected: (value) async {
      if (value == 'incorporate') {
        await context.push('/incorporar-acervo');
        if (context.mounted) await store?.sync();
        if (context.mounted) await library.loadCopies();
      } else if (value == 'transfer' && library.selected != null) {
        await transfer(library.selected!);
      } else if (value == 'category') {
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: CatalogCategories(
              selected: library.collectionCategory,
              change: (category) {
                Navigator.pop(ctx);
                library.collectionCategory = category;
                library.loadCopies();
              },
            ),
          ),
        );
      } else if (value == 'trash') {
        final db = store!;
        final copies = db.trash;
        final id = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: copies.isEmpty
                ? const ListTile(title: Text('A lixeira está vazia.'))
                : ListView.builder(
                    itemCount: copies.length,
                    itemBuilder: (_, i) => ListTile(
                      title: Text(copies[i]['edition']['title']),
                      subtitle: Text('Exemplar ${copies[i]['ordinal']}'),
                      trailing: TextButton(
                        onPressed: () => Navigator.pop(ctx, copies[i]['id']),
                        child: const Text('Restaurar'),
                      ),
                    ),
                  ),
          ),
        );
        if (id != null && context.mounted) {
          try {
            await db.archive(id, false);
            await library.loadCopies();
          } on LibraryFailure catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(e.message)));
            }
          }
        }
      } else if (value == 'collector') {
        final db = store!;
        final all = db.books;
        final versions = {
          for (final row in all)
            "${row['registrationId']}:${row['ordinal']}":
                (row['copyVersion'] ?? 0) as int,
        };
        final rows = [
          for (final row in all)
            GuestCopy(
              id: "${row['registrationId']}:${row['ordinal']}",
              title: row['edition']['title'],
              author: row['edition']['author'] ?? '',
              isbn: row['edition']['isbn'] ?? '',
              location: [
                row['library'],
                row['shelf'],
              ].whereType<String>().join(' • '),
              inventory: Inventory.fromJson(row['inventory'] ?? {}),
            ),
        ];
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CollectorPage(
              Collector(
                rows,
                db.saveCollector,
                annotate: (id, tag, position) async {
                  await db.revise(
                    id,
                    tag: tag,
                    position: position,
                    expected: versions[id],
                  );
                  versions[id] = versions[id]! + 1;
                },
              ),
              () async => db.annotations,
            ),
          ),
        );
      } else if (value == 'sync') {
        final previews = context.read<CoverPreviewsController?>();
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SyncPage(
              store!,
              onCoverResolved: (edition, copy) =>
                  previews?.invalidate(edition, copyId: copy),
            ),
          ),
        );
      } else if (value == 'exit') {
        await signOut();
      } else if (value == 'local') {
        await context.push('/acervo-local');
      } else if (value == 'account') {
        await context.push('/conta');
      } else if (value == 'shortcut') {
        await editShortcut();
      } else if (value == 'premium-admin') {
        await context.push('/admin/premium');
      } else {
        final id = context.read<SessionController>().session?.user.id;
        if (id != null) {
          await Clipboard.setData(ClipboardData(text: id));
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Código copiado.')));
          }
        }
      }
    },
    itemBuilder: (_) => [
      if (store != null)
        const PopupMenuItem(
          value: 'incorporate',
          child: Text('Incorporar acervo local'),
        ),
      if (library.selected != null)
        const PopupMenuItem(
          value: 'transfer',
          child: Text('Importar e exportar'),
        ),
      const PopupMenuItem(
        value: 'category',
        child: Text('Filtrar por categoria'),
      ),
      if (store != null)
        const PopupMenuItem(value: 'trash', child: Text('Lixeira')),
      if (store != null)
        const PopupMenuItem(value: 'collector', child: Text('Colecionador')),
      PopupMenuItem<String>(
        enabled: false,
        child: Text(context.read<SessionController>().account ?? 'Minha conta'),
      ),
      const PopupMenuItem(value: 'code', child: Text('Copiar código de conta')),
      const PopupMenuItem(
        value: 'local',
        child: Text('Acervo neste dispositivo'),
      ),
      const PopupMenuItem(value: 'account', child: Text('Conta e privacidade')),
      const PopupMenuItem(
        value: 'shortcut',
        child: Text('Personalizar atalho'),
      ),
      if (context.read<SessionController>().isPremiumAdmin)
        const PopupMenuItem(
          value: 'premium-admin',
          child: Text('Administração Premium'),
        ),
      if (store != null)
        const PopupMenuItem(value: 'sync', child: Text('Sincronização')),
      const PopupMenuItem(value: 'exit', child: Text('Sair da conta')),
    ],
  );
}
