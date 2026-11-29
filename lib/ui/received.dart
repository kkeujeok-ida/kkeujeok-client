// What the tool lists and pickers offer from the received items (Story 65.6,
// spec/market.md market.choices).
import 'package:flutter/widgets.dart';

import '../model/brush_preset.dart';
import '../model/market_record.dart';
import '../model/pen.dart';
import '../model/tool_icon.dart';
import '../render/tool_icons.dart';
import '../storage/user_assets.dart';

/// [preset] puts the brush into a pen slot; it is never stored as a preset.
typedef ReceivedBrush = ({
  String id,
  String name,
  ToolIcon? icon,
  BrushPreset preset,
});

List<Map<String, Object?>> _chosen(
  List<Map<String, Object?>> records,
  String kind,
  List<String> local,
) {
  final byId = {for (final r in records) r['productId']: r};
  return [
    for (final i in marketChoices(kind, local, records)['items'] as List)
      if ((i as Map)['productId'] != null) byId[i['productId']]!,
  ];
}

/// The brushes of a tool this app knows, with the default width of the tool.
List<ReceivedBrush> receivedBrushes(List<Map<String, Object?>> records) => [
  for (final r in _chosen(records, 'brush', const []))
    if (penTools.contains(r['tool'])) _brush(r),
];

ReceivedBrush _brush(Map<String, Object?> r) {
  final id = r['productId'] as String, name = r['name'] as String;
  final tool = r['tool'] as String, d = defaultPenOf(tool);
  final brush = (r['brush'] as Map).cast<String, Object?>();
  final icon = r['icon'];
  return (
    id: id,
    name: name,
    // Null unless `toolicon.validate` passes.
    icon: icon is String ? parseToolIcon(icon) : null,
    preset: BrushPreset(
      id: id,
      name: name,
      tool: tool,
      width: d.width,
      usePressure: d.usePressure,
      brush: brush.isEmpty ? null : brush,
    ),
  );
}

/// The received brush a pen slot holds; null for a built-in kind or a removed
/// record.
ReceivedBrush? slotBrush(List<Map<String, Object?>> records, Pen pen) {
  if (pen.market == null) return null;
  for (final b in receivedBrushes(records)) {
    if (b.id == pen.market && b.preset.tool == pen.tool) return b;
  }
  return null;
}

/// The received papers or covers a picker adds after the device's [mine].
List<({String hash, String name})> receivedImages(
  List<Map<String, Object?>> records,
  CustomKind kind,
  List<UserAsset> mine,
) => [
  for (final r in _chosen(records, kind.name, [for (final a in mine) a.hash]))
    (hash: (r['assets'] as List).first as String, name: r['name'] as String),
];

/// The brush's own icon, else its tool's; 24 dp high.
class ReceivedBrushIcon extends StatelessWidget {
  const ReceivedBrushIcon(this.brush, this.color, {super.key});

  final ReceivedBrush brush;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final own = brush.icon;
    return CustomPaint(
      size: Size(own == null ? 16 : 24 * own.width / own.height, 24),
      painter: ToolIconPainter(
        penIcon(brush.preset.tool, '#000000', 1).silhouette,
        color,
        custom: own,
      ),
    );
  }
}
