import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/book_reading_profile_store.dart';

typedef ReadingFilter = bool Function(String id);

class BookReadingFilters extends StatefulWidget {
  const BookReadingFilters({
    super.key,
    required this.scope,
    required this.onFilter,
    required this.count,
    required this.clearSearchAndShelf,
    this.more = false,
  });

  final String scope;
  final ValueChanged<ReadingFilter?> onFilter;
  final int count;
  final VoidCallback clearSearchAndShelf;
  final bool more;

  @override
  State<BookReadingFilters> createState() => _BookReadingFiltersState();
}

class _BookReadingFiltersState extends State<BookReadingFilters> {
  late final _store = BookReadingProfileStore();
  StreamSubscription<String>? _changes;
  BookReadingStatus? _status;
  bool _favorites = false;
  int? _rating;
  bool _busy = false;
  bool _failed = false;
  int _revision = 0;

  bool get _active => _status != null || _favorites || _rating != null;

  @override
  void initState() {
    super.initState();
    _changes = BookReadingProfileStore.changes.listen((key) {
      if (_active && key.startsWith(widget.scope)) unawaited(_apply());
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _apply() async {
    final revision = ++_revision;
    final status = _status;
    final favorites = _favorites;
    final rating = _rating;
    setState(() {
      _busy = _active;
      _failed = false;
    });
    if (!_active) {
      widget.onFilter(null);
      return;
    }
    try {
      final profiles = await _store.readScope(widget.scope);
      if (!mounted || revision != _revision) return;
      widget.onFilter((id) {
        final profile = profiles[id];
        final readingStatus = profile?.status ?? BookReadingStatus.unread;
        return (status == null || status == readingStatus) &&
            (!favorites || profile?.favorite == true) &&
            (rating == null ||
                (readingStatus == BookReadingStatus.finished &&
                    (profile?.rating ?? 0) >= rating));
      });
    } catch (_) {
      if (mounted && revision == _revision) setState(() => _failed = true);
    } finally {
      if (mounted && revision == _revision) setState(() => _busy = false);
    }
  }

  Widget _filterChip(
    BuildContext context,
    String label, {
    required bool active,
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: active,
      child: Chip(
        avatar: Icon(active ? Icons.check : icon),
        label: Text(label),
        backgroundColor: active ? colors.primaryContainer : null,
        labelStyle: active ? TextStyle(color: colors.onPrimaryContainer) : null,
        side: active
            ? BorderSide(color: colors.primary.withValues(alpha: .4))
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PopupMenuButton<String>(
            tooltip: 'Filtrar por status de leitura',
            onSelected: (value) {
              _status = BookReadingStatus.values
                  .where((status) => status.name == value)
                  .firstOrNull;
              _apply();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'all', child: Text('Todos os status')),
              for (final status in BookReadingStatus.values)
                PopupMenuItem(value: status.name, child: Text(status.label)),
            ],
            child: _filterChip(
              context,
              _status?.label ?? 'Status de leitura',
              active: _status != null,
              icon: Icons.auto_stories_outlined,
            ),
          ),
          FilterChip(
            label: const Text('Favoritos'),
            selected: _favorites,
            onSelected: (value) {
              _favorites = value;
              _apply();
            },
          ),
          PopupMenuButton<int>(
            tooltip: 'Filtrar por avaliação',
            onSelected: (value) {
              _rating = value == 0 ? null : value;
              _apply();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 0, child: Text('Qualquer avaliação')),
              for (final value in [1, 2, 3, 4, 5])
                PopupMenuItem(
                  value: value,
                  child: Text(
                    value == 1
                        ? '1 estrela ou mais'
                        : '$value estrelas ou mais',
                  ),
                ),
            ],
            child: _filterChip(
              context,
              _rating == null ? 'Avaliação' : '${_rating!}+',
              active: _rating != null,
              icon: Icons.star_outline,
            ),
          ),
          if (_active)
            TextButton(
              onPressed: () {
                _status = null;
                _favorites = false;
                _rating = null;
                widget.clearSearchAndShelf();
                _apply();
              },
              child: const Text('Limpar filtros'),
            ),
        ],
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_failed)
        TextButton(
          onPressed: _apply,
          child: const Text('Falha ao filtrar. Tentar novamente'),
        )
      else if (_active && !_busy)
        Text(
          widget.more
              ? '${widget.count} títulos exibidos · mais resultados disponíveis'
              : '${widget.count} ${widget.count == 1 ? 'título' : 'títulos'}',
        ),
    ],
  );
}
