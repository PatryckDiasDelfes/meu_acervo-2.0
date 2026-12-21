import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/domain/registration_policy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/registration_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/library_edit_dialog.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

class WorkspaceRegistrationDialogs {
  const WorkspaceRegistrationDialogs._();

  static Future<void> createCollection(BuildContext context) async {
    final library = context.read<LibraryController>();
    final id = const Uuid().v4();
    await showDialog<bool>(
      context: context,
      builder: (_) => LibraryEditDialog(
        title: 'Novo acervo',
        label: 'Nome do acervo',
        maximumLength: 120,
        button: 'Criar acervo',
        validate: (value) => value.isEmpty ? 'Informe um nome.' : null,
        submit: (name) => library.createAcervo(id, name),
      ),
    );
  }

  static Future<void> registerEdition({
    required BuildContext context,
    required Edition edition,
    required OfflineLibrary? store,
    required bool catalogDialogOpen,
    required VoidCallback openCatalog,
  }) async {
    final library = context.read<LibraryController>();
    final acervo = library.selected;
    if (acervo == null) return;
    final registration = RegistrationController(
      library,
      acervo,
      loadShelves: store == null
          ? null
          : () async {
              final rows = await store.request(
                'collection/acervos/${acervo.id}/shelves',
              ) as List;
              return {
                for (final row in rows)
                  row['id'] as String: row['name'] as String,
              };
            },
    );
    final ({bool duplicate, Map<String, String> options, String id}) draft;
    try {
      draft = await registration.prepare(edition);
    } on LibraryFailure catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }
    if (!context.mounted || library.selected?.id != acervo.id) return;
    final (:duplicate, :options, :id) = draft;
    var shelf = '';
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => LibraryEditDialog(
        title: duplicate ? 'Edição já cadastrada' : 'Adicionar ao acervo',
        subtitle: '${edition.title} · ${edition.label} · ${acervo.name}',
        extra: store == null
            ? null
            : ShelfSelector(
                value: '',
                options: options,
                onChanged: (value) => shelf = value,
              ),
        label: 'Quantidade',
        initialValue: '1',
        maximumLength: 4,
        keyboard: TextInputType.number,
        button: duplicate ? 'Adicionar exemplar' : 'Salvar no acervo',
        validate: RegistrationPolicy.validateQuantity,
        submit: (value) => registration.submit(
          id,
          edition,
          RegistrationPolicy.parseQuantity(value),
          shelf,
        ),
      ),
    );
    if (context.mounted && added == true) {
      if (catalogDialogOpen) Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${edition.title} salvo em ${acervo.name}.'),
          action: SnackBarAction(
            label: 'Adicionar outro',
            onPressed: openCatalog,
          ),
        ),
      );
    }
  }
}
