import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/book_reading_profile_store.dart';
import '../../data/saved_acervo_filters.dart';
import 'saved_acervo_filter_menu.dart';

typedef ReadingFilter = bool Function(String id);

class BookReadingFilters extends StatefulWidget {
  const BookReadingFilters({
    super.key,
    required this.scope,
    required this.onFilter,
    required this.count,
    required this.clearSearchAndShelf,
    required this.collectionId,
    required this.query,
    required this.shelf,
    required this.onRestoreSearchAndShelf,
    this.more = false,
  });

  final String scope, collectionId, query;
  final String? shelf;
  final void Function(String query, String? shelf) onRestoreSearchAndShelf;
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
  AcervoFilter? _pendingRestore;
  late final _saved = SavedAcervoFilters(
    '${widget.scope}${widget.collectionId}',
  );
  Map<String, AcervoFilter> _filters = {};
  bool _saving = true;
  bool _saveFailed = false;
  bool _loaded = false;

  Future<void> _loadSaved() async {
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final result = await _saved.read();
      if (mounted) {
        setState(() {
          _filters = result;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editSaved(String name, bool remove) async {
    if (!mounted || _saving || !_loaded) return;
    final next = Map.of(_filters);
    if (remove) {
      next.remove(name);
    } else {
      next[name] = (
        query: widget.query,
        shelf: widget.shelf,
        status: _status,
        favorites: _favorites,
        rating: _rating,
      );
    }
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await _saved.write(next);
      if (mounted) setState(() => _filters = next);
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _restore(AcervoFilter filter) {
    _status = filter.status;
    _favorites = filter.favorites;
    _rating = filter.rating;
    _apply(restore: filter);
  }

  bool get _active => _status != null || _favorites || _rating != null;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSaved());
    _changes = BookReadingProfileStore.changes.listen((key) {
      if (_active && key.startsWith(widget.scope)) {
        unawaited(_apply(restore: _pendingRestore));
      }
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _apply({AcervoFilter? restore}) async {
    final revision = ++_revision;
    _pendingRestore = restore;
    final status = _status;
    final favorites = _favorites;
    final rating = _rating;
    setState(() {
      _busy = _active;
      _failed = false;
    });
    if (!_active) {
      if (restore != null) {
        widget.onRestoreSearchAndShelf(restore.query, restore.shelf);
      }
      _pendingRestore = null;
      widget.onFilter(null);
      return;
    }
    try {
      final profiles = await _store.readScope(widget.scope);
      if (!mounted || revision != _revision) return;
      if (restore != null) {
        widget.onRestoreSearchAndShelf(restore.query, restore.shelf);
      }
      _pendingRestore = null;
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
          if (_active || widget.query.isNotEmpty || widget.shelf != null)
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
      SavedAcervoFilterMenu(
        filters: _filters,
        active: _active || widget.query.isNotEmpty || widget.shelf != null,
        busy: _saving || !_loaded,
        onApply: _restore,
        onEdit: _editSaved,
      ),
      if (_saveFailed)
        TextButton(
          onPressed: _saving ? null : _loadSaved,
          child: const Text(
            'Falha ao acessar filtros salvos. Tentar novamente',
          ),
        ),
      if (_busy)
        const LinearProgressIndicator(semanticsLabel: 'Aplicando filtros'),
      if (_failed)
        TextButton(
          onPressed: () => _apply(restore: _pendingRestore),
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
