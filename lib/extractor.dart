import 'package:html/parser.dart' as html;
Set<String> extractLinks(String source, Uri base, Set<String> formats) {
  final doc = html.parse(source);
  final result = <String>{};
  for (final node in doc.querySelectorAll('[href], [src]')) {
    for (final attr in ['href', 'src']) {
      final raw = node.attributes[attr];
      if (raw == null) continue;
      final uri = Uri.tryParse(raw);
      if (uri == null) continue;
      final resolved = base.resolveUri(uri).removeFragment();
      if (!['http','https'].contains(resolved.scheme)) continue;
      if (formats.any((f) => resolved.path.toLowerCase().endsWith('.'+f.toLowerCase()))) {
        result.add(resolved.toString());
      }
    }
  }
  return result;
}
