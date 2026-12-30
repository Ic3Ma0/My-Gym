part of 'routine_page.dart';

extension _RoutineEditing on _RoutinePageState {
  Future<void> choose() async {
    FocusScope.of(context).unfocus();
    final selected = await widget.pick(draft.keys.toSet());
    if (!mounted || selected == null) return;
    final next = {for (final name in selected) name: draft[name] ?? 3};
    change(
      () => draft
        ..clear()
        ..addAll(next),
    );
  }

  void move(String key, int offset) {
    final keys = draft.keys.toList();
    final index = keys.indexOf(key);
    keys.insert(index + offset, keys.removeAt(index));
    final next = {for (final name in keys) name: draft[name]!};
    change(
      () => draft
        ..clear()
        ..addAll(next),
    );
  }

  Widget editor(BuildContext context) {
    final c = context.floorColors;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              const SizedBox(height: 8),
              TextField(
                controller: title,
                onChanged: (_) => dirty = true,
                maxLength: 30,
                textInputAction: TextInputAction.done,
                style: GymDesign.title,
                decoration: InputDecoration(
                  labelText: '计划名称',
                  hintText: '比如，工作日练背',
                  counterText: '',
                  filled: true,
                  fillColor: c.surfaceContainerLow,
                  suffixIcon: const Icon(Icons.edit_outlined, size: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: c.outlineVariant),
                  ),
                ),
              ),
              if (fromToday)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.selectedFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '只保存动作顺序和目标组数。下次从 0 组开始。',
                    style: GymDesign.caption.copyWith(color: c.tertiary),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${draft.length} 个动作 · ${draft.values.fold(0, (a, b) => a + b)} 组',
                        style: GymDesign.caption,
                      ),
                    ),
                    const Text('调整顺序', style: GymDesign.caption),
                  ],
                ),
              ),
              if (draft.isNotEmpty)
                _card(
                  context,
                  Column(
                    children: [
                      for (final name in draft.keys) ...[
                        if (name != draft.keys.first) const Divider(height: 1),
                        item(context, name),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: choose,
                icon: const Icon(Icons.add_rounded),
                label: const Text('选择动作'),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        _footer(original == null ? '保存计划' : '保存修改', save),
      ],
    );
  }

  Widget item(BuildContext context, String name) {
    final value = draft[name]!;
    Widget action(IconData icon, String label, VoidCallback? tap) => IconButton(
      tooltip: label,
      onPressed: tap,
      icon: Icon(icon, size: 19),
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 44),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
    final arrows = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        action(
          Icons.keyboard_arrow_up_rounded,
          '上移$name',
          draft.keys.first == name ? null : () => move(name, -1),
        ),
        action(
          Icons.keyboard_arrow_down_rounded,
          '下移$name',
          draft.keys.last == name ? null : () => move(name, 1),
        ),
        action(
          Icons.delete_outline_rounded,
          '移除$name',
          () => change(() => draft.remove(name)),
        ),
      ],
    );
    final counter = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        action(
          Icons.remove_rounded,
          '减少$name目标组数',
          value == 1 ? null : () => change(() => draft[name] = value - 1),
        ),
        Text('$value 组', style: GymDesign.action),
        action(
          Icons.add_rounded,
          '增加$name目标组数',
          value == 12 ? null : () => change(() => draft[name] = value + 1),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact =
              box.maxWidth < 310 ||
              MediaQuery.textScalerOf(context).scale(16) > 18;
          final label = Text(name, style: GymDesign.action);
          final image = _picture(name, widget.options, widget.figure, 44);
          if (compact) {
            return Column(
              children: [
                Row(
                  spacing: 8,
                  children: [
                    image,
                    Expanded(child: label),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [counter, arrows],
                ),
              ],
            );
          }
          return Row(
            spacing: 5,
            children: [
              image,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [label, counter],
                ),
              ),
              arrows,
            ],
          );
        },
      ),
    );
  }
}
