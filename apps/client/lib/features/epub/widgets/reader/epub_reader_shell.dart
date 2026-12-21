import 'package:material_ui/material_ui.dart';

/// Estrutura imersiva do leitor EPUB.
///
/// As barras são sobrepostas ao documento: sua abertura/fechamento não altera
/// a área de layout do WebView e, portanto, não provoca reflow ou paginação.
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

  static const _controlsDuration = Duration(milliseconds: 180);
  static const _controlsCurve = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    final topVisible = appBar != null;
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: reader),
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
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: appBar?.preferredSize.height ?? kToolbarHeight,
              child: IgnorePointer(
                ignoring: !topVisible,
                child: AnimatedSlide(
                  duration: _controlsDuration,
                  curve: _controlsCurve,
                  offset: topVisible ? Offset.zero : const Offset(0, -0.12),
                  child: AnimatedOpacity(
                    duration: _controlsDuration,
                    curve: _controlsCurve,
                    opacity: topVisible ? 1 : 0,
                    child: appBar ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !showFooter,
                child: AnimatedSlide(
                  duration: _controlsDuration,
                  curve: _controlsCurve,
                  offset: showFooter ? Offset.zero : const Offset(0, 0.12),
                  child: AnimatedOpacity(
                    duration: _controlsDuration,
                    curve: _controlsCurve,
                    opacity: showFooter ? 1 : 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Material(
                          color: Theme.of(context).colorScheme.surface,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text(
                              'Modo clássico: a leitura não conta no paginômetro.',
                            ),
                          ),
                        ),
                        footer,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gives dialogs and sheets above the reader priority when handling Back.
class EpubReaderBackNavigation extends StatelessWidget {
  const EpubReaderBackNavigation({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Router.maybeOf(context) == null) return child;
    return BackButtonListener(
      onBackButtonPressed: () async {
        // Let dialogs, sheets and other routes above the reader handle Back first.
        if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
          return false;
        }
        final navigator = Navigator.of(context);
        if (!navigator.canPop()) return false;
        navigator.pop();
        return true;
      },
      child: child,
    );
  }
}
