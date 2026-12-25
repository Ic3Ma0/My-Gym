import 'package:material_ui/material_ui.dart';

/// The two buttons sit above the canvas and own separate touch targets.
class MotionControls extends StatelessWidget {
  const MotionControls({
    super.key,
    required this.playing,
    required this.toggle,
    this.expand,
  });

  final bool playing;
  final VoidCallback toggle;
  final VoidCallback? expand;

  @override
  Widget build(BuildContext context) => Positioned(
    bottom: 0,
    right: 0,
    child: Row(
      children: [
        IconButton(
          tooltip: playing ? '暂停演示' : '播放演示',
          icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
          onPressed: toggle,
        ),
        if (expand != null)
          IconButton(
            tooltip: '全屏演示',
            icon: const Icon(Icons.fullscreen_rounded),
            onPressed: expand,
          ),
      ],
    ),
  );
}
