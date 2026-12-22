import 'manual_cover_actions.dart';

import 'package:meu_acervo/features/catalog/presentation/widgets/cover_options.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import '../../data/manual_cover_file.dart';

import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

class CoverDialog extends StatefulWidget {
  const CoverDialog({super.key, required this.edition, required this.api});

  final Edition edition;
  final AcervoApi api;

  @override
  State<CoverDialog> createState() => _CoverDialogState();
}

class _CoverDialogState extends State<CoverDialog> {
  final _picker = ImagePicker();
  Uint8List? _image;
  Uint8List? _candidate;
  String? _message;
  bool _busy = false;
  int? _maxBytes;

  String get _path => 'catalog/editions/${widget.edition.id}/cover';

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  Future<void> _load() async {
    final settings = await widget.api.request(
      'catalog/covers/settings',
    ) as Map<String, dynamic>;
    _maxBytes = (settings['maxBytes'] as num).toInt();
    _image = await widget.api.request(
      _path,
      bytes: true,
      acceptMissing: true,
    ) as Uint8List?;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on FormatException catch (failure) {
      _message = failure.message;
    } on LibraryFailure catch (failure) {
      _message = failure.message;
    } catch (_) {
      _message = 'Não foi possível abrir a câmera ou ler a imagem.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _pick(ImageSource source) => _run(() async {
    final chosen = await _picker.pickImage(
      source: source,
      maxWidth: 1500,
      maxHeight: 1800,
      imageQuality: 90,
    );
    if (chosen == null) return;
    _candidate = await readManualCoverFile(
      chosen,
      _maxBytes ?? defaultCoverMaxBytes,
    );
  });

  void _save() => _run(() async {
    await widget.api.request(_path, body: {'data': base64Encode(_candidate!)});
    _image = _candidate;
    _candidate = null;
    _message = 'Capa privada salva.';
  });

  Future<void> _share() async {
    final consent = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Contribuir com esta capa'),
        content: const Text(
          'Autorizo o envio da capa salva para revisão. Confirmo que posso compartilhar a imagem e que ela corresponde a esta edição. A capa só ficará visível no catálogo após aprovação. Posso retirar a contribuição em Solicitações do catálogo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Autorizar e enviar'),
          ),
        ],
      ),
    );
    if (!mounted || consent != true) return;
    await _run(() async {
      await widget.api.request(
        'catalog/shared-covers/${widget.edition.id}',
        body: {'consent': true},
      );
      _message =
          'Capa enviada para revisão. Acompanhe em Solicitações do catálogo.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _candidate ?? _image;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Capa privada da edição'),
        scrollable: true,
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PageIntro(
                eyebrow: 'Personalização da edição',
                title: 'Capa privada',
                description:
                    'Adicione uma imagem visível apenas na sua biblioteca.',
                icon: Icons.image_outlined,
              ),
              Text(widget.edition.title),
              const SizedBox(height: 12),
              if (image != null)
                Image.memory(
                  image,
                  height: 210,
                  fit: BoxFit.contain,
                  semanticLabel: 'Capa da edição',
                  errorBuilder: (_, _, _) =>
                      const Text('A imagem não pôde ser exibida.'),
                ),
              if (image == null && !_busy)
                const Text('Esta edição ainda não tem uma capa na sua conta.'),
              if (_busy) const LinearProgressIndicator(),
              if (_message case final message?)
                Semantics(liveRegion: true, child: Text(message)),
              if (!_busy && widget.edition.allowsExternalCover)
                CoverOptions(
                  isbn: widget.edition.isbn ?? '',
                  title: widget.edition.title,
                  author: widget.edition.author ?? '',
                  publisher: widget.edition.publisher ?? '',
                  maxBytes: _maxBytes ?? defaultCoverMaxBytes,
                  select: (bytes) => setState(() => _candidate = bytes),
                ),
              ManualCoverActions(
                enabled: !_busy,
                maxBytes: _maxBytes ?? defaultCoverMaxBytes,
                select: (bytes) => setState(() => _candidate = bytes),
                identity: widget.edition.allowsExternalCover
                    ? () => (
                        isbn: widget.edition.isbn ?? '',
                        title: widget.edition.title,
                        author: widget.edition.author ?? '',
                        publisher: widget.edition.publisher ?? '',
                      )
                    : null,
              ),
              if (_image != null &&
                  _candidate == null &&
                  !widget.edition.isPrivate)
                TextButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Contribuir com a capa salva'),
                ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galeria'),
                  ),
                  if (kIsWeb ||
                      defaultTargetPlatform == TargetPlatform.android ||
                      defaultTargetPlatform == TargetPlatform.iOS)
                    TextButton.icon(
                      onPressed: _busy ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Câmera'),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
          FilledButton(
            onPressed: _busy || _candidate == null ? null : _save,
            child: const Text('Salvar capa'),
          ),
        ],
      ),
    );
  }
}
