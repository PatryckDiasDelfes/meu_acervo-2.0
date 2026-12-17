import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';
import 'package:meu_acervo/features/social/domain/repositories/social_repository.dart';
import 'package:meu_acervo/features/social/presentation/controllers/social_controller.dart';

class SocialForm extends StatefulWidget {
  const SocialForm({
    super.key,
    required this.title,
    required this.settings,
    required this.report,
  });

  final String title;
  final SocialPreferences? settings;
  final bool report;

  @override
  State<SocialForm> createState() => _SocialFormState();
}

class _SocialFormState extends State<SocialForm> {
  final _form = GlobalKey<FormState>();
  late final _input = TextEditingController(text: widget.settings?.displayName);
  late bool _flag = widget.settings?.automatic ?? false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = widget.settings != null;
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _input,
                autofocus: true,
                maxLength: preferences
                    ? 60
                    : widget.report
                    ? 500
                    : 1800,
                maxLines: preferences ? 1 : 4,
                decoration: InputDecoration(
                  labelText: preferences
                      ? 'Nome de exibição'
                      : widget.report
                      ? 'Motivo'
                      : 'Sua mensagem',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Preencha este campo.' : null,
              ),
              if (!widget.report)
                SwitchListTile(
                  value: _flag,
                  title: Text(
                    preferences
                        ? 'Criar atividades automáticas privadas'
                        : 'Visível para a comunidade',
                  ),
                  subtitle: preferences
                      ? const Text('Você escolhe se publica cada atividade.')
                      : null,
                  onChanged: (v) => setState(() => _flag = v),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final text = _input.text.trim();
            Navigator.pop(
              context,
              preferences
                  ? {'displayName': text, 'automatic': _flag}
                  : widget.report
                  ? {'reason': text}
                  : {
                      'caption': text,
                      'visibility': _flag ? 'community' : 'private',
                    },
            );
          },
          child: Text(widget.report ? 'Enviar denúncia' : 'Salvar'),
        ),
      ],
    );
  }
}

// ── CommentsDialog ───────────────────────────────────────────────────────────

class CommentsDialog extends StatefulWidget {
  const CommentsDialog({
    super.key,
    required this.repository,
    required this.postId,
  });
  final SocialRepository repository;
  final String postId;

  @override
  State<CommentsDialog> createState() => _CommentsDialogState();
}

class _CommentsDialogState extends State<CommentsDialog> {
  final _input = TextEditingController();
  String? _pendingId;
  String? _pendingText;
  late final CommentsController _controller;

  @override
  void initState() {
    super.initState();
    _controller = CommentsController(widget.repository, widget.postId);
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
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final message = _input.text.trim();
    if (message.isEmpty) {
      setState(
        () => _controller.error = 'Escreva o comentário antes de enviar.',
      );
      return;
    }
    if (message != _pendingText) {
      _pendingText = message;
      _pendingId = const Uuid().v4();
    }
    _controller.addComment(_pendingId!, message).then((sent) {
      if (!sent || !mounted) return;
      _pendingText = null;
      _pendingId = null;
      if (_input.text.trim() == message) _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return PopScope(
      canPop: !c.busy,
      child: AlertDialog(
        title: const Text('Comentários'),
        scrollable: true,
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _input,
                maxLength: 1000,
                maxLines: 3,
                enabled: !c.busy,
                decoration: const InputDecoration(labelText: 'Seu comentário'),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: c.busy ? null : _send,
                  child: const Text('Comentar'),
                ),
              ),
              if (c.busy) const LinearProgressIndicator(),
              if (c.error case final error?)
                Semantics(liveRegion: true, child: Text(error)),
              if (!c.busy && c.comments.isEmpty && c.error == null)
                const Text('Nenhum comentário.'),
              for (final item in c.comments)
                ListTile(
                  title: Text(item.author),
                  subtitle: Text(item.message),
                  trailing: item.own
                      ? IconButton(
                          tooltip: 'Remover meu comentário',
                          onPressed: c.busy
                              ? null
                              : () => _controller.removeComment(item.id),
                          icon: const Icon(Icons.delete_outline),
                        )
                      : null,
                ),
              if (c.nextOffset != null)
                TextButton(
                  onPressed: c.busy
                      ? null
                      : () => _controller.load(append: true),
                  child: const Text('Carregar mais comentários'),
                ),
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
