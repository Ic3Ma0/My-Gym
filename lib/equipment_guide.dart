import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'gym_equipment.dart' show equipmentArtwork;

const _assets = 'assets/equipment-clay/';

typedef _Item = ({String name, String thumb, String image});

Color _imageSurface(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return colors.brightness == Brightness.dark
      ? colors.surfaceContainerHigh
      : const Color(0xffbfc2c7);
}

Future<Map<String, List<_Item>>> _readCatalog(AssetBundle bundle) async {
  final json = await bundle.loadString('${_assets}manifest.json');
  final rows = (jsonDecode(json) as List).cast<Map<String, dynamic>>()
    ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
  final groups = <String, List<_Item>>{};
  for (final row in rows) {
    (groups[row['category'] as String] ??= []).add((
      name: row['name'] as String,
      thumb: '$_assets${row['list_webp']}',
      image: '$_assets${row['png']}',
    ));
  }
  return groups;
}

class EquipmentGuide extends StatefulWidget {
  const EquipmentGuide({super.key});
  @override
  State<EquipmentGuide> createState() => _EquipmentGuideState();
}

class _EquipmentGuideState extends State<EquipmentGuide> {
  late Future<Map<String, List<_Item>>> _catalog;
  AssetBundle? _bundle;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (_bundle != bundle) {
      _bundle = bundle;
      _catalog = _readCatalog(bundle);
    }
  }

  final _anchors = <String, GlobalKey>{};
  String _label(String category) => category == '固定器械' ? '固定器械与绳索' : category;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('器械图鉴')),
    body: SafeArea(
      top: false,
      child: FutureBuilder<Map<String, List<_Item>>>(
        future: _catalog,
        builder: (context, state) {
          if (state.hasError) {
            return Center(
              child: TextButton(
                onPressed: () =>
                    setState(() => _catalog = _readCatalog(_bundle!)),
                child: const Text('未能读取器械清单，点此重试'),
              ),
            );
          }
          final groups = state.data;
          if (groups == null) return const Center(child: Text('正在读取器械…'));
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final category in groups.keys)
                          ActionChip(
                            label: Text(_label(category)),
                            onPressed: () {
                              final target = _anchors[category]?.currentContext;
                              if (target != null) {
                                Scrollable.ensureVisible(
                                  target,
                                  duration: const Duration(milliseconds: 260),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        for (final group in groups.entries) ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              key: _anchors.putIfAbsent(
                                group.key,
                                () => GlobalKey(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  '${_label(group.key)} · ${group.value.length}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverLayoutBuilder(
                              builder: (context, constraints) {
                                final width =
                                    (constraints.crossAxisExtent - 12) / 2;
                                final headingHeight =
                                    MediaQuery.textScalerOf(context).scale(15) *
                                    2.6;
                                return SliverGrid.builder(
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12,
                                        mainAxisExtent:
                                            width * .78 + headingHeight + 12,
                                      ),
                                  itemCount: group.value.length,
                                  itemBuilder: (context, index) =>
                                      _EquipmentCard(item: group.value[index]),
                                );
                              },
                            ),
                          ),
                        ],
                        const SliverToBoxAdapter(child: SizedBox(height: 24)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _EquipmentCard extends StatelessWidget {
  const _EquipmentCard({required this.item});
  final _Item item;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => _ImagePage(item: item))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: _imageSurface(context),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: equipmentArtwork(context, item.thumb),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            child: Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ImagePage extends StatelessWidget {
  const _ImagePage({required this.item});
  final _Item item;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(item.name)),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: _imageSurface(context),
              child: InteractiveViewer(
                maxScale: 4,
                child: equipmentArtwork(
                  context,
                  item.image,
                  label: '${item.name}大图',
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('双指缩放查看细节', textAlign: TextAlign.center),
          ),
        ],
      ),
    ),
  );
}
