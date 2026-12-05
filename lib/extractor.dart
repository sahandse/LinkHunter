import 'package:html/parser.dart' as html;

Set<String> extractLinks(String source, Uri base, Set<String> formats) {
  final doc = html.parse(source);
  final result = <String>{};
  final extensions = formats.map((f) => f.toLowerCase()).toSet();
  for (final node in doc.querySelectorAll('[href], [src], [data-src], [data-href]')) {
    for (final attr in ['href', 'src', 'data-src', 'data-href']) {
      final raw = node.attributes[attr]?.trim();
      if (raw == null || raw.isEmpty) continue;
      final uri = Uri.tryParse(raw);
      if (uri == null) continue;
      final resolved = base.resolveUri(uri).removeFragment();
      if (!['http', 'https'].contains(resolved.scheme) || resolved.host.isEmpty) continue;
      if (extensions.any((f) => resolved.path.toLowerCase().endsWith('.$f'))) {
        result.add(resolved.toString());
      }
    }
  }
  return result;
}
