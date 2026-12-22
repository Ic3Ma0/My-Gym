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
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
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
        FloorHeaderText(
          '${date.month}月${date.day}日 · $weekday',
          14,
          color: c.onSurface,
          semanticsLabel: '${date.month} 月 ${date.day} 日，$weekday',
        ),
      ],
    );
  }
}

class FloorActions extends StatelessWidget {
  const FloorActions({
    super.key,
    required this.count,
    required this.onClear,
    required this.onAdd,
  });
  final int? count;
  final VoidCallback onClear;
  final VoidCallback? onAdd;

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
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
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
            TextButton.icon(
              onPressed: onAdd,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 48),
                foregroundColor: c.brightness == Brightness.dark
                    ? gold
                    : const Color(0xffa6780c),
              ),
              icon: const Icon(Icons.add_rounded, size: 21),
              label: const FloorHeaderText('添加动作', 15),
            ),
          ],
        ),
      ],
    );
  }
}
