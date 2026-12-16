import '../../data/epub_meter.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/reading/presentation/controllers/reading_controller.dart';
import 'package:meu_acervo/shared/widgets/page_meter.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

class ReadingPage extends StatefulWidget {
  const ReadingPage({
    super.key,
    this.meterOnly = false,
    this.initialWork,
    this.initialTitle,
  });

  final bool meterOnly;
  final String? initialWork;
  final String? initialTitle;

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  final _search = TextEditingController();
  final _targets = <String, GlobalKey>{};
  final _selected = <String>{};
  bool _selecting = false;
  Offset? _drag;

  late final ReadingController _controller;
  late final _meter = EpubMeter.open(
    context.read<SessionController>().session?.user.id ??
        'offline-epub-preview',
  );

  @override
  void initState() {
    super.initState();
    _controller = ReadingController(context.read<ReadingRepository>());
    _controller.addListener(_onControllerUpdate);
    _controller.initialize(
      meterOnly: widget.meterOnly,
      initialWork: widget.initialWork,
      initialTitle: widget.initialTitle,
    );
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerUpdate);
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _chooseDay() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: today,
      initialDate: _controller.selectedDate ?? today,
    );
    if (date == null || !mounted) return;
    await _controller.changeDay(date);
  }

  void _dragThrough(Offset point) {
    final last = _drag ?? point;
    _drag = point;
    final top = last.dy < point.dy ? last.dy : point.dy;
    final bottom = last.dy > point.dy ? last.dy : point.dy;
    setState(() {
      for (final entry in _targets.entries) {
        final box = entry.value.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final origin = box.localToGlobal(Offset.zero);
        if (origin.dy <= bottom && origin.dy + box.size.height >= top) {
          _selected.add(entry.key);
        }
      }
    });
  }

  Future<void> _range(List<ReadingChapter> chapters) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _RangeDialog(chapters: chapters),
    );
    if (!mounted || result == null) return;
    await _controller.markRange(
      result['firstChapterId'] as String,
      result['lastChapterId'] as String,
      result['read'] as bool,
    );
  }

  Future<void> _editPages(bool isGoal) async {
    final pages = _controller.pages;
    final value = await showDialog<({int pages, bool dailyTotal})>(
      context: context,
      builder: (_) => _PageNumberDialog(
        title: isGoal ? 'Meta diária de páginas' : 'Registro manual',
        manual: !isGoal,
        dailyTotal: pages?.dailyTotal ?? false,
        initial: isGoal ? (pages?.goal ?? 0) : (pages?.manualToday ?? 0),
        hint: isGoal
            ? 'Use 0 para remover a meta.'
            : 'Use 0 para remover o registro manual.',
      ),
    );
    if (!mounted || value == null) return;
    if (isGoal) {
      await _controller.setDailyGoal(value.pages);
    } else {
      await _controller.registerManualPages(value.pages, value.dailyTotal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final premium =
        c.isPremium ||
        context
                .read<SessionController>()
                .session
                ?.user
                .appMetadata['meu_acervo_premium'] ==
            true;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Voltar',
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/leitura'),
        ),
        title: Text(widget.meterOnly ? 'Paginômetro' : 'Capítulos e volumes'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PageIntro(
                eyebrow: widget.meterOnly
                    ? 'Seu ritmo de leitura'
                    : 'Acompanhamento',
                title: widget.meterOnly
                    ? 'Paginômetro'
                    : 'Sua leitura em andamento',
                description: widget.meterOnly
                    ? 'Registre páginas, acompanhe seu histórico e mantenha sua meta diária.'
                    : 'Acompanhe volumes e capítulos concluídos em cada obra.',
                icon: LucideIcons.bookOpen,
              ),
              if (widget.meterOnly)
                OutlinedButton.icon(
                  onPressed: c.busy ? null : _chooseDay,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    c.selectedDate == null
                        ? 'Hoje · mudar data'
                        : MaterialLocalizations.of(context)
                              .formatMediumDate(c.selectedDate!),
                  ),
                ),
              if (widget.meterOnly)
                FutureBuilder<EpubMeter>(
                  future: _meter,
                  builder: (context, snapshot) {
                    final meter = snapshot.data;
                    if (meter == null) {
                      return snapshot.hasError
                          ? const Text('Histórico EPUB indisponível')
                          : const SizedBox.shrink();
                    }
                    return Card(
                      child: ListTile(
                        title: Text(
                          'EPUB · ${meter.total(day: c.day)} páginas no dia',
                        ),
                        subtitle: Text(
                          'Foliate neste aparelho · ${meter.total()} páginas acumuladas. Contagem separada dos registros manuais.',
                        ),
                      ),
                    );
                  },
                ),
              if (c.pages != null)
                PageMeter(
                  isToday: c.day == pageMeterDay(),
                  showHistory: widget.meterOnly,
                  pages: c.pages!,
                  onRegister: c.busy ? null : () => _editPages(false),
                  onGoal: c.busy ? null : () => _editPages(true),
                ),
              if (c.error case final error?)
                Card(
                  child: ListTile(
                    title: Text(error),
                    trailing: TextButton(
                      onPressed: c.busy
                          ? null
                          : () => _controller.initialize(
                              meterOnly: widget.meterOnly,
                              initialWork: c.workId,
                              initialTitle: c.workTitle,
                            ),
                      child: const Text('Tentar novamente'),
                    ),
                  ),
                ),
              if (c.busy) const LinearProgressIndicator(),
              if (!widget.meterOnly) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  maxLength: 200,
                  decoration: InputDecoration(
                    labelText: 'Buscar obra para acompanhar',
                    counterText: '',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      tooltip: 'Buscar obra',
                      onPressed: c.busy
                          ? null
                          : () => _controller.searchWorks(_search.text.trim()),
                    ),
                  ),
                  onSubmitted: (q) => _controller.searchWorks(q.trim()),
                ),
                for (final entry in c.works.entries)
                  ListTile(
                    title: Text(entry.value),
                    selected: c.workId == entry.key,
                    onTap: c.busy
                        ? null
                        : () {
                            _targets.clear();
                            _selected.clear();
                            setState(() => _selecting = false);
                            _controller.selectWork(entry.key, entry.value);
                          },
                  ),
                if (c.progress != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    c.workTitle ?? 'Obra',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  for (final vol in c.progress!.volumes)
                    CheckboxListTile(
                      title: Text(vol.label),
                      subtitle: Text(vol.edition),
                      value: vol.completed,
                      onChanged: c.busy
                          ? null
                          : (v) => _controller.markVolume(vol.id, v!),
                    ),
                  if (c.progress!.chapters.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Esta obra ainda não tem capítulos no catálogo.',
                      ),
                    ),
                  if (c.progress!.chapters.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: c.busy
                              ? null
                              : () => setState(() {
                                  _selecting = !_selecting;
                                  _selected.clear();
                                }),
                          child: Text(
                            _selecting
                                ? 'Concluir seleção'
                                : 'Selecionar capítulos',
                          ),
                        ),
                        if (premium)
                          OutlinedButton(
                            onPressed: c.busy
                                ? null
                                : () => _range(c.progress!.chapters),
                            child: const Text('Marcar intervalo'),
                          ),
                        if (_selecting) ...[
                          FilledButton(
                            onPressed: c.busy || _selected.isEmpty
                                ? null
                                : () => _controller.markChapters([
                                    ..._selected,
                                  ], true),
                            child: Text('Marcar lidos (${_selected.length})'),
                          ),
                          OutlinedButton(
                            onPressed: c.busy || _selected.isEmpty
                                ? null
                                : () => _controller.markChapters([
                                    ..._selected,
                                  ], false),
                            child: const Text('Desmarcar selecionados'),
                          ),
                        ],
                      ],
                    ),
                  if (_selecting)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Selecione cada capítulo ou arraste pelo ícone lateral.',
                      ),
                    ),
                  for (final ch in c.progress!.chapters) _chapter(ch),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chapter(ReadingChapter ch) {
    return Row(
      key: _targets.putIfAbsent(ch.id, GlobalKey.new),
      children: [
        Expanded(
          child: CheckboxListTile(
            title: Text(ch.label),
            subtitle: Text(
              ch.pages == null ? 'Sem paginação' : '${ch.pages} páginas',
            ),
            value: _selecting ? _selected.contains(ch.id) : ch.read,
            onChanged: _controller.busy
                ? null
                : (checked) {
                    if (_selecting) {
                      setState(
                        () => checked!
                            ? _selected.add(ch.id)
                            : _selected.remove(ch.id),
                      );
                    } else {
                      _controller.markChapters([ch.id], checked!);
                    }
                  },
          ),
        ),
        if (ch.read && !_selecting)
          PopupMenuButton<bool>(
            enabled: !_controller.busy,
            tooltip: 'Opções de releitura de ${ch.label}',
            onSelected: (recorded) =>
                _controller.registerReread(ch.id, recorded),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: true,
                child: Text('Registrar releitura hoje'),
              ),
              PopupMenuItem(
                value: false,
                child: Text('Remover releitura de hoje'),
              ),
            ],
          ),
        if (_selecting)
          GestureDetector(
            onPanStart: _controller.busy
                ? null
                : (d) => _dragThrough(d.globalPosition),
            onPanUpdate: _controller.busy
                ? null
                : (d) => _dragThrough(d.globalPosition),
            onPanEnd: (_) => _drag = null,
            onPanCancel: () => _drag = null,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Icon(Icons.drag_handle),
            ),
          ),
      ],
    );
  }
}

// ── Dialogs (sem lógica de negócio — permanecem como estão) ──────────────────

class _PageNumberDialog extends StatefulWidget {
  const _PageNumberDialog({
    required this.title,
    required this.initial,
    required this.hint,
    required this.manual,
    required this.dailyTotal,
  });

  final String title;
  final int initial;
  final String hint;
  final bool manual;
  final bool dailyTotal;

  @override
  State<_PageNumberDialog> createState() => _PageNumberDialogState();
}

class _PageNumberDialogState extends State<_PageNumberDialog> {
  final _form = GlobalKey<FormState>();
  late bool _dailyTotal = widget.dailyTotal;
  late final _number = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.manual)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Total do dia'),
              subtitle: Text(
                _dailyTotal
                    ? 'Inclui as páginas que o app já contou.'
                    : 'Some apenas páginas que o app ainda não contou.',
              ),
              value: _dailyTotal,
              onChanged: (v) => setState(() => _dailyTotal = v),
            ),
          TextFormField(
            controller: _number,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Páginas',
              helperText: widget.hint,
              helperMaxLines: 3,
            ),
            validator: (value) {
              final n = int.tryParse(value ?? '');
              return n == null || n < 0 || n > 1000000
                  ? 'Informe uma quantidade válida.'
                  : null;
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, (
              pages: int.parse(_number.text),
              dailyTotal: _dailyTotal,
            ));
          }
        },
        child: const Text('Salvar'),
      ),
    ],
  );
}

class _RangeDialog extends StatefulWidget {
  const _RangeDialog({required this.chapters});
  final List<ReadingChapter> chapters;

  @override
  State<_RangeDialog> createState() => _RangeDialogState();
}

class _RangeDialogState extends State<_RangeDialog> {
  int _start = 0;
  late int _end = widget.chapters.length - 1;
  bool _read = true;

  Widget _field(String label, int index, ValueChanged<int> change) =>
      DropdownButtonFormField<int>(
        initialValue: index,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (var i = 0; i < widget.chapters.length; i++)
            DropdownMenuItem(value: i, child: Text(widget.chapters[i].label)),
        ],
        onChanged: (v) {
          if (v != null) setState(() => change(v));
        },
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Marcar intervalo de capítulos'),
    scrollable: true,
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field('Início', _start, (v) => _start = v),
          const SizedBox(height: 10),
          _field('Fim', _end, (v) => _end = v),
          SwitchListTile(
            title: Text(_read ? 'Marcar como lidos' : 'Desmarcar capítulos'),
            value: _read,
            onChanged: (v) => setState(() => _read = v),
          ),
          if (_start > _end) const Text('Selecione o início antes do fim.'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _start > _end
            ? null
            : () => Navigator.pop(context, {
                'firstChapterId': widget.chapters[_start].id,
                'lastChapterId': widget.chapters[_end].id,
                'read': _read,
              }),
        child: const Text('Aplicar intervalo'),
      ),
    ],
  );
}
