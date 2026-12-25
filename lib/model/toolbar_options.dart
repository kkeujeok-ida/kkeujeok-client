// toolbar.options (spec/toolbar-split.md).

/// The stored value (any JSON) with every bad or missing field defaulted.
Map<String, dynamic> readToolbarOptions(Object? stored) {
  final m = stored is Map ? stored : const {};
  final area = m['toolArea'] is Map ? m['toolArea'] as Map : const {};
  String pick(Object? v, List<String> ok, String or) =>
      v is String && ok.contains(v) ? v : or;
  const modes = ['inline', 'popup'];
  return {
    'style': pick(m['style'], const ['slots', 'split'], 'slots'),
    'toolArea': {
      'slots': pick(area['slots'], modes, 'inline'),
      'split': pick(area['split'], modes, 'popup'),
    },
  };
}

/// Where the current style shows the tools: `inline` or `popup`.
String toolAreaOf(Map<String, dynamic> options) =>
    (options['toolArea'] as Map)[options['style']] as String;
