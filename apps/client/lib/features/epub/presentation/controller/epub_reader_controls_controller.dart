/// Keeps reader chrome visibility and center-tap gesture state independent
/// from the widget tree.
class EpubReaderControlsController {
  EpubReaderControlsController({
    required bool initiallyVisible,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       isVisible = initiallyVisible;

  final DateTime Function() _clock;

  bool isVisible;
  bool _visibleBeforeSelection = false;
  double? _touchStartX;
  double? _touchStartY;
  DateTime? _touchStartedAt;

  void show() => isVisible = true;

  void toggle() => isVisible = !isVisible;

  void onSelectionStarted({required bool isWeb}) {
    _visibleBeforeSelection = isVisible;
    if (isWeb) isVisible = true;
  }

  void onSelectionCleared({required bool isWeb}) {
    if (isWeb && !_visibleBeforeSelection) isVisible = false;
    _visibleBeforeSelection = false;
  }

  void onTouchDown(double x, double y) {
    _touchStartX = x;
    _touchStartY = y;
    _touchStartedAt = _clock();
  }

  bool onTouchUp(
    double x,
    double y, {
    required bool selectionActive,
  }) {
    final startX = _touchStartX;
    final startY = _touchStartY;
    final startedAt = _touchStartedAt;
    _touchStartX = null;
    _touchStartY = null;
    _touchStartedAt = null;

    if (startX == null ||
        startY == null ||
        startedAt == null ||
        selectionActive) {
      return false;
    }

    final moved = (x - startX).abs() > 0.025 || (y - startY).abs() > 0.025;
    if (moved || _clock().difference(startedAt) > const Duration(milliseconds: 350)) {
      return false;
    }

    return x > 0.35 && x < 0.65 && y > 0.2 && y < 0.8;
  }
}
