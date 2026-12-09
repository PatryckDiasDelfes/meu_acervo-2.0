import 'package:material_ui/material_ui.dart';

class GuestHomePage extends StatelessWidget {
  const GuestHomePage({
    super.key,
    required this.onOpenLibrary,
    this.onSignIn,
    this.notice,
  });

  final VoidCallback onOpenLibrary;
  final VoidCallback? onSignIn;
  final String? notice;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Home')),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Meu Acervo',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              const Text('Cadastre e organize seus livros neste dispositivo.'),
              if (notice case final message?) ...[
                const SizedBox(height: 12),
                Text(message),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onOpenLibrary,
                icon: const Icon(Icons.library_books_outlined),
                label: const Text('Abrir meu acervo'),
              ),
              if (onSignIn != null)
                TextButton(onPressed: onSignIn, child: const Text('Entrar')),
            ],
          ),
        ),
      ),
    ),
  );
}
