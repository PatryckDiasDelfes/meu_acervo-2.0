import 'package:flutter/widgets.dart';

int coverWidth(double width, double ratio) {
  final target = width * ratio;
  if (!target.isFinite || target <= 0) return 320;
  for (final size in const [96, 160, 240, 320, 480]) {
    if (target <= size) return size;
  }
  return 720;
}

class SizedCover extends StatelessWidget {
  const SizedCover(this.builder, {super.key, this.zoom = 1});
  final Widget Function(int width) builder;
  final double zoom;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => builder(
      coverWidth(
        bounds.maxWidth,
        MediaQuery.devicePixelRatioOf(context) * zoom,
      ),
    ),
  );
}
