import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_header_type.dart';

class FloorHeader extends StatelessWidget {
  const FloorHeader({super.key, required this.date, required this.onResults});
  final DateTime date;
  final VoidCallback? onResults;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final weekday = '周${"一二三四五六日"[date.weekday - 1]}';
    return _HeaderWrap(
      children: [
        Tooltip(
          message: '查看今日训练成果',
          child: InkWell(
            onTap: onResults,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xff101010),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Image(
                      image: brandLogo,
                      excludeFromSemantics: true,
                    ),
                  ),
                  Flexible(
                    child: FloorHeaderText(
                      '今日训练',
                      28,
                      color: c.onSurface,
                      heading: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Semantics(
          container: true,
          excludeSemantics: true,
          label: '${date.month} 月 ${date.day} 日，$weekday',
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Text(
                  '${date.month}月${date.day}日',
                  style: TextStyle(
                    fontFamily: brandFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.onSurface,
                    height: 1.25,
                  ),
                ),
                SizedBox.square(
                  dimension: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.tertiary,
                    ),
                  ),
                ),
                Text(
                  weekday,
                  style: TextStyle(
                    fontFamily: brandFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: c.onSurfaceVariant,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderWrap extends MultiChildRenderObjectWidget {
  const _HeaderWrap({required super.children});

  @override
  RenderWrap createRenderObject(BuildContext context) =>
      _RenderHeaderWrap(textDirection: Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderWrap renderObject) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _RenderHeaderWrap extends RenderWrap {
  _RenderHeaderWrap({required super.textDirection})
    : super(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center);

  @override
  void performLayout() {
    super.performLayout();
    // Keep the date at the trailing edge even on a line of its own.
    final date = lastChild!;
    final data = date.parentData! as WrapParentData;
    final x = textDirection == TextDirection.ltr
        ? size.width - date.size.width
        : 0.0;
    data.offset = Offset(x, data.offset.dy);
  }
}

class FloorActions extends StatelessWidget {
  const FloorActions({super.key, required this.count, required this.onClear});
  final int? count;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        FloorHeaderText(
          count == null ? '常用动作' : '筛选结果 · $count',
          16,
          color: c.onSurface,
          heading: true,
        ),
        if (count != null)
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(48, 48),
              foregroundColor: c.onSurfaceVariant,
            ),
            onPressed: onClear,
            child: FloorHeaderText('清空', 14, color: c.onSurfaceVariant),
          ),
      ],
    );
  }
}
