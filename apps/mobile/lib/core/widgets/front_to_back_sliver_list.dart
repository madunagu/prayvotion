import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lazy sliver list that preserves normal layout, hit-testing, and scroll
/// extents while painting visible children from last to first so earlier cards
/// overlap later cards.
class FrontToBackSliverList extends SliverMultiBoxAdaptorWidget {
  const FrontToBackSliverList({super.key, required super.delegate});

  @override
  SliverMultiBoxAdaptorElement createElement() =>
      SliverMultiBoxAdaptorElement(this);

  @override
  RenderSliverList createRenderObject(BuildContext context) {
    final element = context as SliverMultiBoxAdaptorElement;
    return _RenderFrontToBackSliverList(childManager: element);
  }
}

class _RenderFrontToBackSliverList extends RenderSliverList {
  _RenderFrontToBackSliverList({required super.childManager});

  @override
  void paint(PaintingContext context, Offset offset) {
    if (firstChild == null) return;

    final children = <RenderBox>[];
    RenderBox? child = firstChild;
    while (child != null) {
      children.add(child);
      child = childAfter(child);
    }

    for (var i = children.length - 1; i >= 0; i--) {
      final current = children[i];
      final mainAxisPos = childMainAxisPosition(current);
      final paintOffset = switch (constraints.axisDirection) {
        AxisDirection.down => Offset(offset.dx, offset.dy + mainAxisPos),
        AxisDirection.up => Offset(offset.dx, offset.dy - mainAxisPos),
        AxisDirection.right => Offset(offset.dx + mainAxisPos, offset.dy),
        AxisDirection.left => Offset(offset.dx - mainAxisPos, offset.dy),
      };
      context.paintChild(current, paintOffset);
    }
  }
}
