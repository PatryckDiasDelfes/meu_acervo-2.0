import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../account/data/account_personal_content.dart';

class BookReview extends StatefulWidget {
  const BookReview({
    super.key,
    required this.storageId,
    this.preferences,
    this.accountId,
    this.editionId,
  }) : assert((accountId == null) == (editionId == null));
  final String? accountId;
  final String? editionId;
  final SharedPreferencesAsync? preferences;
  final String storageId;
  @override
  State<BookReview> createState() => _BookReviewState();
}

class _BookReviewState extends State<BookReview> {
  late final _preferences = widget.preferences ?? SharedPreferencesAsync();
  String get _key => 'book_review:${widget.storageId}';
  String _review = '';
  bool _busy = true;
  bool _loadFailed = false;
  String? _failedDraft;

  AccountPersonalContent? get _content {
    final owner = widget.accountId;
    if (owner == null) return null;
    return AccountPersonalContent(
      api: context.read<AcervoApi>(),
      preferences: _preferences,
      owner: owner,
      cacheKey: _key,
      editionId: widget.editionId,
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      String? cached;
      try {
        cached = await _preferences.getString(_key);
      } catch (_) {
        if (widget.accountId == null) rethrow;
      }
      if (!mounted) return;
      setState(() => _review = cached ?? '');
      final content = _content;
      final value = content == null ? cached : await content.load(cached);
      if (mounted) {
        setState(() {
          _review = value ?? '';
          _loadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Não foi possível acessar a resenha.')),
  );

  Future<void> _edit() async {
    var draft = _failedDraft ?? _review;
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Minha resenha'),
        content: TextFormField(
          initialValue: draft,
          decoration: const InputDecoration(labelText: 'O que achou do livro?'),
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          onChanged: (value) => draft = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (!mounted || text == null) return;
    setState(() => _busy = true);
    try {
      final content = _content;
      if (content != null) {
        await content.save(text);
      } else if (text.isEmpty) {
        await _preferences.remove(_key);
      } else {
        await _preferences.setString(_key, text);
      }
      if (mounted) {
        setState(() {
          _review = text;
          _failedDraft = null;
          _loadFailed = false;
        });
      }
    } catch (_) {
      _failedDraft = text;
      if (mounted) _showError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Minha resenha', style: Theme.of(context).textTheme.titleMedium),
          if (_review.isNotEmpty) Text(_review),
          if (_loadFailed)
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() => _busy = true);
                      _load();
                    },
              child: const Text('Tentar sincronizar a resenha'),
            ),
          TextButton.icon(
            onPressed: _busy ? null : _edit,
            icon: const Icon(Icons.edit_note),
            label: Text(
              _review.isEmpty ? 'Adicionar resenha' : 'Editar resenha',
            ),
          ),
        ],
      ),
    ),
  );
}
