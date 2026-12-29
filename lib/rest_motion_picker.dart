import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'floor_header_type.dart';
import 'rest_motion.dart';

class RestMotionPicker extends StatefulWidget {
  const RestMotionPicker({super.key});
  @override
  State<RestMotionPicker> createState() => _RestMotionPickerState();
}

class _RestMotionPickerState extends State<RestMotionPicker>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
    value: .28,
  );
  RestMotion? selected;
  ui.Image? atlas;
  String? error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => error = null);
    try {
      final current = await RestMotion.read();
      final image = await RestMotion.atlas();
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        selected = current;
        atlas = image;
      });
    } catch (_) {
      if (mounted) setState(() => error = '未能载入休息动效');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      clock.stop();
      clock.value = .5;
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    atlas?.dispose();
    super.dispose();
  }

  Future<void> choose(RestMotion motion) async {
    if (saving || motion == selected) return;
    saving = true;
    try {
      await motion.save();
      if (mounted) setState(() => selected = motion);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('未能保存休息动效，请重试')));
      }
    } finally {
      saving = false;
    }
  }

  Widget preview(RestMotion motion, {bool mini = false}) => RepaintBoundary(
    child: CustomPaint(
      size: const Size(double.infinity, 48),
      painter: RestMotionPainter(motion, atlas!, clock, mini: mini),
    ),
  );
  Widget tile(RestMotion motion) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final active = motion == selected;
    final accent = dark ? colors.tertiary : const Color(0xffedc982);
    final label = dark ? colors.onSurfaceVariant : const Color(0xffd1d2d6);
    final selectedFill = dark ? colors.selectedFill : const Color(0xff322c22);
    final fill = dark ? colors.surfaceContainer : const Color(0xff1b1c20);
    final edge = dark ? colors.outlineVariant : const Color(0xff36383d);
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active ? selectedFill : fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: active ? accent : edge),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => choose(motion),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Column(
              children: [
                preview(motion, mini: true),
                Text(
                  motion.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: active ? accent : label,
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    const groups = ['训练器械', '力量与体能', '运动节奏'];
    return Scaffold(
      appBar: AppBar(title: const Text('休息动效')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: error != null
                ? TextButton(onPressed: load, child: Text('$error，点击重试'))
                : selected == null
                ? const CircularProgressIndicator()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: dark
                              ? colors.surfaceContainerHigh
                              : const Color(0xff2b2d31),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '组间休息  ·  ${selected!.label}',
                                style: TextStyle(
                                  color: dark
                                      ? colors.onSurface
                                      : const Color(0xfff1f3f6),
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              preview(selected!),
                              Text(
                                '平板杠铃卧推 · 已达目标',
                                style: TextStyle(
                                  color: dark
                                      ? colors.onSurfaceVariant
                                      : const Color(0xffd1d2d6),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      for (int g = 0; g < 3; g++) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 20, bottom: 10),
                          child: Text(
                            groups[g],
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        LayoutBuilder(
                          builder: (context, box) {
                            final columns =
                                box.maxWidth <
                                    MediaQuery.textScalerOf(context).scale(13) *
                                        18
                                ? 2
                                : 3;
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final m
                                    in RestMotion.values.skip(g * 3).take(3))
                                  SizedBox(
                                    width:
                                        (box.maxWidth - (columns - 1) * 8) /
                                        columns,
                                    child: tile(m),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 16),
                      tile(RestMotion.original),
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Text(
                          Platform.isIOS
                              ? '锁屏实时活动显示所选样式，动作随状态更新。未开启实时活动时，可在训练页查看倒计时。'
                              : '点选即应用到组间休息通知。下拉通知栏即可查看。',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
