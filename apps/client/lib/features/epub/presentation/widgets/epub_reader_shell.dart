import 'package:material_ui/material_ui.dart';

/// Estrutura visual comum da experiência de leitura EPUB.
///
/// A página mantém o estado e os callbacks; este widget apenas organiza
/// AppBar, viewer, régua de leitura e rodapé dentro do Scaffold.
class EpubReaderShell extends StatelessWidget {
  const EpubReaderShell({
    super.key,
    required this.backgroundColor,
    required this.appBar,
    required this.reader,
    required this.showRuler,
    required this.rulerHeight,
    required this.rulerColor,
    required this.showFooter,
    required this.footer,
  });

  final Color backgroundColor;
  final PreferredSizeWidget? appBar;
  final Widget reader;
  final bool showRuler;
  final double rulerHeight;
  final Color rulerColor;
  final bool showFooter;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: appBar,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            reader,
            if (showRuler)
              Center(
                child: IgnorePointer(
                  child: Container(
                    height: rulerHeight,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: rulerColor,
                      border: const Border.symmetric(
                        horizontal: BorderSide(
                          color: Color(0x99D6A600),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: showFooter ? footer : null,
    );
  }
}
