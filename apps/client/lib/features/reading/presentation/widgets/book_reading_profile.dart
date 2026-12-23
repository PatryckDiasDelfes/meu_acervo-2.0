import 'package:material_ui/material_ui.dart';

import '../../data/book_reading_profile_store.dart';

/// Personal reading state for a catalog edition on this device.
class BookReadingProfile extends StatefulWidget {
  const BookReadingProfile({
    super.key,
    required this.storageId,
    this.store,
    this.openReading,
  });
  final BookReadingProfileStore? store;
  final String storageId;
  final VoidCallback? openReading;

  @override
  State<BookReadingProfile> createState() => _BookReadingProfileState();
}

class _BookReadingProfileState extends State<BookReadingProfile> {
  late final _store = widget.store ?? BookReadingProfileStore();
  BookReadingStatus _status = BookReadingStatus.unread;
  bool _favorite = false;
  int _rating = 0;
  bool _loading = true;
  bool _saving = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final values = await _store.load(widget.storageId);
      if (!mounted) return;
      setState(() {
        final profile = readBookReadingState(values);
        _status = profile.status;
        _favorite = profile.favorite;
        _rating = profile.rating;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Future<void> _save({
    BookReadingStatus? status,
    bool? favorite,
    int? rating,
  }) async {
    if (_saving) return;
    final nextStatus = status ?? _status;
    final nextFavorite = favorite ?? _favorite;
    final nextRating = rating ?? _rating;
    setState(() => _saving = true);
    try {
      await _store.save(widget.storageId, [
        nextStatus.name,
        nextFavorite.toString(),
        nextRating.toString(),
      ]);
      if (mounted) {
        setState(() {
          _status = nextStatus;
          _favorite = nextFavorite;
          _rating = nextRating;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a leitura.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Minha leitura', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            if (_loading)
              const LinearProgressIndicator()
            else if (_failed)
              TextButton(onPressed: _load, child: const Text('Tentar carregar'))
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final status in BookReadingStatus.values)
                    ChoiceChip(
                      label: Text(status.label),
                      selected: _status == status,
                      onSelected: _saving ? null : (_) => _save(status: status),
                    ),
                  FilterChip(
                    avatar: Icon(
                      _favorite ? Icons.favorite : Icons.favorite_border,
                    ),
                    label: const Text('Favorito'),
                    selected: _favorite,
                    onSelected: _saving
                        ? null
                        : (value) => _save(favorite: value),
                  ),
                ],
              ),
              if (_status == BookReadingStatus.finished) ...[
                const SizedBox(height: 8),
                Text('Sua avaliação', style: theme.textTheme.labelLarge),
                Wrap(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      IconButton(
                        tooltip: star == 1 ? '1 estrela' : '$star estrelas',
                        color: theme.colorScheme.primary,
                        icon: Icon(
                          star <= _rating ? Icons.star : Icons.star_outline,
                        ),
                        onPressed: _saving
                            ? null
                            : () => _save(rating: star == _rating ? 0 : star),
                      ),
                  ],
                ),
              ],
            ],
            if (widget.openReading case final open?) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: open,
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Acompanhar leitura desta obra'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
