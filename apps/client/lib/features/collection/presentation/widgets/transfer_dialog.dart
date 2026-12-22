import 'dart:convert';
import 'dart:typed_data';

import 'package:meu_acervo/shared/widgets/page_intro.dart';
import 'package:file_saver/file_saver.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';

class TransferDialog extends StatefulWidget {
  const TransferDialog({
    super.key,
    required this.api,
    required this.acervo,
    this.beforeTransfer,
  });

  final AcervoApi api;
  final Acervo acervo;
  final Future<void> Function()? beforeTransfer;

  @override
  State<TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<TransferDialog> {
  late final _path = 'collection/acervos/${widget.acervo.id}/transfer';
  Map<String, dynamic>? _file;
  String? _message;
  int? _newItems;
  bool _busy = false;
  bool _merged = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on LibraryFailure catch (error) {
      _message = error.message;
    } on FormatException {
      _message = 'O arquivo não contém JSON válido.';
    } catch (_) {
      _message = 'Não foi possível acessar o arquivo.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _export(bool csv) => _run(() async {
    final type = csv ? 'csv' : 'json';
    await widget.beforeTransfer?.call();
    final response =
        await widget.api.request('$_path/$type', text: true) as String;
    await FileSaver.instance.saveFile(
      name: 'meu-acervo',
      bytes: Uint8List.fromList(utf8.encode(response)),
      fileExtension: type,
      mimeType: csv ? MimeType.csv : MimeType.json,
    );
    _message = 'Arquivo ${type.toUpperCase()} gerado.';
  });

  void _preview() => _run(() async {
    _file = null;
    _newItems = null;
    final source = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'JSON',
          extensions: ['json'],
          mimeTypes: ['application/json'],
          uniformTypeIdentifiers: ['public.json'],
        ),
      ],
    );
    if (source == null) return;
    if (await source.length() > 8000000) {
      _message = 'O arquivo excede 8 MB.';
      return;
    }
    final raw = jsonDecode(await source.readAsString());
    if (raw is! Map<String, dynamic>) throw const FormatException();
    await widget.beforeTransfer?.call();
    final result = await widget.api.request(
      '$_path/preview',
      body: raw,
    ) as Map<String, dynamic>;
    _file = raw;
    _newItems = result['newItems'] as int;
    _message =
        '${result['newItems']} exemplares novos · ${result['existingItems']} já existentes.';
  });

  void _merge() => _run(() async {
    if (_file == null) return;
    await widget.beforeTransfer?.call();
    final result = await widget.api.request(
      '$_path/merge',
      body: _file,
    ) as Map<String, dynamic>;
    _file = null;
    _newItems = null;
    _merged = true;
    _message =
        '${result['newItems']} exemplares importados. Seus registros existentes foram preservados.';
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('Importar e exportar acervo'),
      scrollable: true,
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageIntro(
              eyebrow: 'Portabilidade',
              title: 'Importar e exportar',
              description: 'Faça uma cópia do acervo ou mescle dados de um arquivo JSON.',
              icon: Icons.swap_horiz_outlined,
            ),
            Text(
              widget.acervo.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy ? null : () => _export(false),
                  child: const Text('Exportar JSON'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _export(true),
                  child: const Text('Exportar CSV'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : _preview,
                  child: const Text('Selecionar JSON'),
                ),
                if ((_newItems ?? 0) > 0)
                  FilledButton(
                    onPressed: _busy ? null : _merge,
                    child: const Text('Confirmar mesclagem'),
                  ),
              ],
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_message case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(liveRegion: true, child: Text(message)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, _merged),
          child: const Text('Fechar'),
        ),
      ],
    ),
  );
}
