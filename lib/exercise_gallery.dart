part of 'exercise_library.dart';

class _ExerciseGallery extends StatelessWidget {
  const _ExerciseGallery({
    required this.rows,
    required this.three,
    required this.figure,
    required this.options,
    required this.latest,
    required this.query,
    required this.onSelect,
    required this.onVariants,
  });

  final List<ExerciseFamily> rows;
  final bool three;
  final DemoFigure figure;
  final GymOptions options;
  final Map<String, TrainingSet> latest;
  final String query;
  final ValueChanged<Exercise> onSelect;
  final ValueChanged<ExerciseFamily> onVariants;

  String _subtitle(Exercise e) {
    final last = latest[e.name];
    if (last == null) return requiredEquipment(e).firstOrNull ?? e.equipment;
    final prefix = e.equipment == '哑铃' && last.kg > 0 ? '单只 ' : '';
    if (last.kg == 0 && e.equipment == '自重' && !last.measured) {
      return '自重 × ${last.reps} 次';
    }
    return prefix + last.result(options.weight(last.kg), options.unit);
  }

  Widget _name(Exercise e, ColorScheme c) {
    final text = e.name;
    final index = text.toLowerCase().indexOf(query.toLowerCase());
    final style = TextStyle(
      fontSize: three ? 13 : 15,
      fontWeight: FontWeight.w700,
      height: 1.32,
      color: c.onSurface,
    );
    if (index < 0 || query.isEmpty) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, index)),
          TextSpan(
            text: text.substring(index, index + query.length),
            style: TextStyle(color: c.tertiary),
          ),
          TextSpan(text: text.substring(index + query.length)),
        ],
      ),
      style: style,
    );
  }

  Widget _tile(BuildContext context, ExerciseFamily family, double imageSize) {
    final e = family.preferred;
    final c = context.floorColors;
    final inset = three ? 7.0 : 12.0;
    return Material(
      key: ValueKey(e.name),
      color: c.surfaceContainerLow,
      borderRadius: BorderRadius.circular(three ? 16 : 19),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          InkWell(
            onTap: () => onSelect(e),
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset, 9, inset, inset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: ExercisePicture(
                      e,
                      figure,
                      size: imageSize,
                      // Share decoded images when the same cards change columns.
                      cacheWidth: 340,
                    ),
                  ),
                  SizedBox(height: three ? 4 : 7),
                  _name(e, c),
                  const SizedBox(height: 3),
                  Text(
                    _subtitle(e),
                    style: TextStyle(
                      height: 1.35,
                      color: c.onSurfaceVariant,
                      fontSize: three ? 11.5 : 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (family.members.length > 1)
            Positioned(
              top: 0,
              right: 0,
              child: VariantButton(
                family,
                () => onVariants(family),
                compact: true,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final columns = three ? 3 : 2;
    final gap = three ? 8.0 : 11.0;
    // Size each row to the tallest label, including custom names and large type.
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final width =
              (constraints.crossAxisExtent - (columns - 1) * gap) / columns;
          final size = (width - (three ? 14 : 24)).clamp(
            50.0,
            three ? 98.0 : 123.0,
          );
          return SliverList.separated(
            itemCount: (rows.length / columns).ceil(),
            separatorBuilder: (_, _) => SizedBox(height: gap),
            itemBuilder: (context, index) => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (var i = index * columns; i < (index + 1) * columns; i++)
                    Expanded(
                      child: i < rows.length
                          ? _tile(context, rows[i], size)
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BodyPicker extends StatelessWidget {
  const _BodyPicker({
    required this.figure,
    required this.selected,
    required this.count,
    required this.onSelected,
    required this.close,
  });
  final DemoFigure figure;
  final GuideCategory? selected;
  final int count;
  final ValueChanged<GuideCategory> onSelected;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final c = context.floorColors;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 5),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: c.surfaceContainerLow,
      ),
      child: Column(
        children: [
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: '肌群图，点选身体部位',
            child: SizedBox(
              height: (MediaQuery.sizeOf(context).height * .26).clamp(
                175.0,
                245.0,
              ),
              width: double.infinity,
              child: ExerciseAtlas(
                figure: figure,
                selected: selected,
                onSelected: onSelected,
              ),
            ),
          ),
          Row(
            children: [
              if (selected != null) ...[
                Icon(Icons.circle, size: 8, color: context.accentGold),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  selected == null
                      ? '点选正面或背面的肌群'
                      : '${_label(selected)} · $count 项',
                  style: TextStyle(
                    fontSize: 13,
                    color: c.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: close,
                label: const Text('收起'),
                icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 18),
                iconAlignment: IconAlignment.end,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
