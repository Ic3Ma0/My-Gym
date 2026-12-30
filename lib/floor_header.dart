import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'brand_theme.dart';
import 'floor_header_type.dart';

class FloorHeader extends StatelessWidget {
  const FloorHeader({
    super.key,
    required this.onPlans,
    required this.onResults,
  });
  final VoidCallback? onPlans, onResults;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 8,
      children: [
        Flexible(
          child: Tooltip(
            message: '查看今日训练成果',
            child: InkWell(
              onTap: onResults,
              borderRadius: BorderRadius.circular(12),
              child: const PageHeading('今日训练'),
            ),
          ),
        ),
        RoutineShortcut(onPressed: onPlans),
      ],
    );
  }
}

class RoutineShortcut extends StatelessWidget {
  const RoutineShortcut({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        foregroundColor: ink,
        iconColor: ink,
        minimumSize: const Size.square(48),
        textStyle: const TextStyle(
          fontFamily: brandFont,
          fontWeight: FontWeight.w600,
          fontSize: 16,
          height: 1.25,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: const Icon(Icons.checklist_rounded, size: 23),
      label: const Text('计划'),
    );
  }
}

double pageInset(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 374 ? 12 : 20;

class PageHeading extends StatelessWidget {
  const PageHeading(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 374;
    final side = compact ? 31.0 : 34.0;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: compact ? 5 : 8,
        children: [
          Container(
            width: side,
            height: side,
            decoration: BoxDecoration(
              color: const Color(0xff101010),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Image(image: brandLogo, excludeFromSemantics: true),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: FloorHeaderText(
                title,
                compact ? 24 : 28,
                color: Theme.of(context).colorScheme.onSurface,
                heading: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HeaderDate extends StatelessWidget {
  const HeaderDate(this.date, {super.key});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 374;
    final style = TextStyle(
      fontFamily: brandFont,
      fontSize: compact ? 13 : 15,
      fontWeight: FontWeight.w400,
      color: c.onSurface,
      height: 1.25,
    );
    final weekday = '周${"一二三四五六日"[date.weekday - 1]}';
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '${date.month} 月 ${date.day} 日，$weekday',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: compact ? 3 : 4,
          children: [
            Text('${date.month}月${date.day}日', style: style),
            SizedBox.square(
              dimension: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.tertiary,
                ),
              ),
            ),
            Text(weekday, style: style.copyWith(color: c.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class HeaderWrap extends MultiChildRenderObjectWidget {
  const HeaderWrap({super.key, required super.children});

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
  const FloorActions({
    super.key,
    required this.count,
    required this.onClear,
    this.onSearch,
  });
  final int? count;
  final VoidCallback onClear;
  final VoidCallback? onSearch;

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
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onSearch != null)
              IconButton(
                tooltip: '搜索动作',
                style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.search_rounded),
                onPressed: onSearch,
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
        ),
      ],
    );
  }
}
