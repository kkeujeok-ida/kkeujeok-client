// tools.offList / tools.slots (spec/tool-visibility.md).
import 'pen.dart';

/// The tools that are not pen kinds, in the order of the settings list.
const otherTools = {
  'eraser',
  'lasso',
  'text',
  'image',
  'shape',
  'fill',
  'pick',
  'laser',
  'sticky',
};

/// A received brush is turned off by its `productId` (a UUIDv7).
final _brushId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

/// `paper:<id>` and `cover:<id>`; the plain background is always on.
final _artId = RegExp(r'^(paper|cover):.');

bool _isKnown(String id) =>
    penTools.contains(id) ||
    otherTools.contains(id) ||
    _brushId.hasMatch(id) ||
    (_artId.hasMatch(id) && id != 'paper:plain');

/// Whether a picker offers this page background or cover ([kind] `paper` or
/// `cover`): it is on, or it is the current choice.
bool artShown(
  List<String> off,
  String kind,
  String id, [
  bool chosen = false,
]) => chosen || !off.contains('$kind:$id');

/// The stored value as a list of off ids; unknown ids are kept.
List<String> readOffList(Object? stored) =>
    stored is List ? stored.whereType<String>().toSet().toList() : [];

/// The pen kinds that are on; never empty (`pen` when every kind is listed).
List<String> enabledPens(List<String> off) {
  final on = [
    for (final t in penTools)
      if (!off.contains(t)) t,
  ];
  return on.isEmpty ? ['pen'] : on;
}

/// True when [id] (a pen kind or a tool) is not offered.
bool isToolOff(List<String> off, String id) => penTools.contains(id)
    ? !enabledPens(off).contains(id)
    : _isKnown(id) && off.contains(id);

/// False for an unknown id and for the only pen kind that is on.
bool canDisable(List<String> off, String id) {
  final on = enabledPens(off);
  return _isKnown(id) && !(on.length == 1 && on.first == id);
}

/// The list after turning [id] off or on; unchanged when that is not allowed.
List<String> setToolOff(List<String> off, String id, bool turnOff) {
  if (turnOff) {
    return canDisable(off, id) && !off.contains(id) ? [...off, id] : [...off];
  }
  return [
    for (final v in off)
      if (v != id || !_isKnown(v)) v,
  ];
}

({List<int> visible, int? selected, String? add}) toolSlots(
  List<String> slots,
  List<String> off,
  int selected,
) {
  final on = enabledPens(off);
  final visible = [
    for (final (i, kind) in slots.indexed)
      if (!penTools.contains(kind) || on.contains(kind)) i,
  ];
  return (
    visible: visible,
    selected: visible.contains(selected) ? selected : visible.firstOrNull,
    add: visible.isEmpty ? on.first : null,
  );
}
