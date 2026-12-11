// Widget umum yang dipakai lebih dari satu halaman.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Grid card dengan tinggi seragam: semua anak diukur tinggi aslinya
/// (intrinsic height), lalu yang tertinggi dipakai untuk semua anak.
class EqualHeightGrid extends MultiChildRenderObjectWidget {
  final int columns;
  final double spacing;

  const EqualHeightGrid({
    super.key,
    required this.columns,
    required this.spacing,
    required super.children,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderEqualHeightGrid(columns: columns, spacing: spacing);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderEqualHeightGrid renderObject,
  ) {
    renderObject
      ..columns = columns
      ..spacing = spacing;
  }
}

class _GridParentData extends ContainerBoxParentData<RenderBox> {}

class RenderEqualHeightGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _GridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _GridParentData> {
  RenderEqualHeightGrid({required int columns, required double spacing})
      : _columns = columns,
        _spacing = spacing;

  int _columns;
  set columns(int value) {
    if (value == _columns) return;
    _columns = value;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _GridParentData) {
      child.parentData = _GridParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final cellWidth = (width - _spacing * (_columns - 1)) / _columns;

    // 1. Cari tinggi card tertinggi.
    var maxHeight = 0.0;
    var child = firstChild;
    while (child != null) {
      final h = child.getMaxIntrinsicHeight(cellWidth);
      if (h > maxHeight) maxHeight = h;
      child = childAfter(child);
    }

    // 2. Layout semua card dengan tinggi itu, susun per baris.
    var index = 0;
    child = firstChild;
    while (child != null) {
      child.layout(
        BoxConstraints.tightFor(width: cellWidth, height: maxHeight),
      );
      final col = index % _columns;
      final row = index ~/ _columns;
      (child.parentData! as _GridParentData).offset = Offset(
        col * (cellWidth + _spacing),
        row * (maxHeight + _spacing),
      );
      index++;
      child = childAfter(child);
    }

    final rows = (index / _columns).ceil();
    size = constraints.constrain(
      Size(width, rows == 0 ? 0 : rows * maxHeight + (rows - 1) * _spacing),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
