import 'package:material_ui/material_ui.dart';

class LibraryNotice extends StatelessWidget {
  const LibraryNotice({super.key, required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Tentar novamente')),
        ],
      ),
    ),
  );
}

class LibraryResultsState extends StatelessWidget {
  const LibraryResultsState({
    super.key,
    required this.loading,
    required this.error,
    required this.retry,
    this.noMatches = false,
  });
  final bool loading, noMatches;
  final String? error;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const LinearProgressIndicator(semanticsLabel: 'Carregando acervo');
    }
    if (error case final message?) {
      return LibraryNotice(message: message, retry: retry);
    }
    if (noMatches) {
      return const LibraryNotice(message: 'Nenhum livro encontrado.');
    }
    return const SizedBox.shrink();
  }
}
