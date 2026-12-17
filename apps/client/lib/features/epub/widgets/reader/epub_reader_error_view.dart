import 'package:material_ui/material_ui.dart';

/// Apresenta falhas de abertura do EPUB sem assumir controle da sessão.
class EpubReaderErrorView extends StatelessWidget {
  const EpubReaderErrorView({
    super.key,
    required this.foregroundColor,
    required this.message,
    required this.onRetry,
    required this.onBack,
  });

  final Color foregroundColor;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.menu_book_outlined,
                size: 48,
                color: foregroundColor.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 16),
              Text(
                'Não foi possível abrir este EPUB',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: foregroundColor),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
              TextButton(
                onPressed: onBack,
                child: const Text('Voltar à biblioteca'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
