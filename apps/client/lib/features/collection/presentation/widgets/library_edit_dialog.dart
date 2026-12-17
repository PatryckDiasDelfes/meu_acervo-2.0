import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

class LibraryEditDialog extends StatefulWidget {
  final Widget? extra;
  const LibraryEditDialog({
    super.key,
    this.extra,
    required this.title,
    this.subtitle,
    required this.label,
    this.initialValue = '',
    this.maximumLength,
    this.keyboard,
    required this.button,
    required this.validate,
    required this.submit,
  });

  final String title;
  final String? subtitle;
  final String label;
  final String initialValue;
  final int? maximumLength;
  final TextInputType? keyboard;
  final String button;
  final String? Function(String) validate;
  final Future<void> Function(String) submit;

  @override
  State<LibraryEditDialog> createState() => _LibraryEditDialogState();
}

class _LibraryEditDialogState extends State<LibraryEditDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _input = TextEditingController(
    text: widget.initialValue,
  );
  bool _saving = false;
  String? _error;
  String? _attemptedValue;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final value = _input.text.trim();
    setState(() {
      _saving = true;
      _error = null;
      _attemptedValue = value;
    });
    try {
      await widget.submit(value);
      if (mounted) Navigator.of(context).pop(true);
    } on LibraryFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageIntro(
              eyebrow: 'Organização da biblioteca',
              title: widget.title,
              description:
                  widget.subtitle ??
                  'Preencha os dados para atualizar sua coleção.',
              icon: Icons.library_books_outlined,
            ),
            if (widget.subtitle case final text?) ...[
              Text(text),
              const SizedBox(height: 12),
            ],
            TextFormField(
              autofocus: true,
              enabled: _attemptedValue == null,
              controller: _input,
              maxLength: widget.maximumLength,
              keyboardType: widget.keyboard,
              decoration: InputDecoration(
                labelText: widget.label,
                counterText: '',
              ),
              validator: (value) => widget.validate((value ?? '').trim()),
              onFieldSubmitted: (_) => _save(),
            ),
            if (widget.extra != null)
              IgnorePointer(ignoring: _saving, child: widget.extra!),
            if (_error case final message?) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(message)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Salvando…' : widget.button),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }
}
