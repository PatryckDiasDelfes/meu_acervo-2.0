import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/shared/widgets/collection_selector.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

class BookEditorSection extends StatelessWidget {
  const BookEditorSection({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.description,
  });

  final String title;
  final IconData icon;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, color: colors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: theme.textTheme.titleMedium),
                    ),
                  ),
                ],
              ),
              if (description case final text?) ...[
                const SizedBox(height: 6),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class BookEditorSections extends StatelessWidget {
  const BookEditorSections({
    super.key,
    required this.identity,
    required this.cover,
    required this.organization,
    required this.inventory,
    required this.locationLocked,
    this.editorial,
    this.editMetadata,
  });

  final Widget identity, cover, inventory, organization;
  final Widget? editorial;
  final VoidCallback? editMetadata;
  final bool locationLocked;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      BookEditorSection(
        title: 'Identificação do livro',
        icon: Icons.menu_book_outlined,
        description: editMetadata == null ? null : 'As correções de título, autoria e edição vão para revisão do catálogo.',
        children: [
          identity,
          ?editorial,
          if (editMetadata case final edit?)
            OutlinedButton.icon(
              onPressed: edit,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Sugerir correção no catálogo'),
            ),
        ],
      ),
      BookEditorSection(
        title: 'Capa do livro',
        icon: Icons.image_outlined,
        description: 'A capa é compartilhada pelos exemplares desta edição.',
        children: [cover],
      ),
      BookEditorSection(
        title: 'Organização deste exemplar',
        icon: Icons.shelves,
        description: locationLocked
            ? 'Devolva este exemplar para alterar sua localização.'
            : 'Escolha o acervo, a estante e descreva a conservação.',
        children: [organization],
      ),
      BookEditorSection(
        title: 'Inventário',
        icon: Icons.inventory_2_outlined,
        children: [inventory],
      ),
    ],
  );
}

class BookFormLayout extends StatelessWidget {
  const BookFormLayout({
    super.key,
    required this.editing,
    required this.saving,
    required this.content,
    required this.submit,
  });

  final bool editing, saving;
  final Widget content;
  final VoidCallback? submit;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: Text(editing ? 'Editar livro' : 'Adicionar livro')),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: saving,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                padding: EdgeInsets.all(editing ? 12 : 20),
                child: content,
              ),
            ),
          ),
        ),
      ),
      persistentFooterButtons: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: submit,
            child: Text(
              saving
                  ? 'Salvando…'
                  : editing
                  ? 'Salvar alterações'
                  : 'Salvar livro',
            ),
          ),
        ),
      ],
    ),
  );
}

class BookOrganizationFields extends StatelessWidget {
  const BookOrganizationFields({
    super.key,
    required this.collections,
    required this.destination,
    required this.locations,
    required this.location,
    required this.condition,
    required this.recovering,
    required this.loading,
    required this.locked,
    required this.onDestination,
    required this.onLocation,
    required this.onCondition,
  });

  final Map<String, String> collections;
  final String destination, location, condition;
  final List<String> locations;
  final bool recovering, loading, locked;
  final ValueChanged<String> onDestination, onLocation, onCondition;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (collections.isNotEmpty)
        CollectionSelector(
          options: collections,
          value: destination,
          busy: locked || loading,
          onChanged: onDestination,
        ),
      const SizedBox(height: 10),
      ShelfSelector(
        options: {for (final name in locations) name: name},
        value: location,
        loading: loading,
        onChanged: locked ? null : onLocation,
      ),
      const SizedBox(height: 10),
      TextFormField(
        key: ValueKey('condition-$recovering'),
        initialValue: condition,
        maxLength: 80,
        decoration: const InputDecoration(labelText: 'Estado de conservação'),
        onChanged: onCondition,
      ),
    ],
  );
}

class BookCreationSections extends StatelessWidget {
  const BookCreationSections({
    super.key,
    required this.identity,
    required this.cover,
    required this.quantity,
    required this.recovering,
    required this.onQuantity,
    required this.organization,
    required this.inventory,
    this.editorial,
  });

  final Widget identity, cover, organization, inventory;
  final Widget? editorial;
  final int quantity;
  final bool recovering;
  final ValueChanged<String> onQuantity;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      identity,
      const SizedBox(height: 12),
      cover,
      TextFormField(
        key: ValueKey('quantity-$recovering'),
        initialValue: quantity.toString(),
        decoration: const InputDecoration(labelText: 'Quantidade'),
        keyboardType: TextInputType.number,
        onChanged: onQuantity,
        validator: (value) {
          final number = int.tryParse(value ?? '') ?? 0;
          return number < 1 || number > 1000 ? 'Use de 1 a 1.000.' : null;
        },
      ),
      const SizedBox(height: 12),
      organization,
      if (editorial case final fields?)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Edição e editora'),
          children: [fields],
        ),
      ExpansionTile(
        title: const Text('Inventário'),
        leading: const Icon(Icons.inventory_2_outlined),
        maintainState: true,
        children: [inventory],
      ),
    ],
  );
}
