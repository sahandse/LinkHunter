import 'package:flutter_test/flutter_test.dart';
import 'package:linkhunter/extractor.dart';
void main() {
  test('filters and deduplicates authorized sample URLs', () {
    final result = extractLinks('<a href="/a.MKV?x=1">a</a><a href="/a.MKV?x=1">b</a><video src="/b.mp4"></video><a href="/c.jpg">c</a>', Uri.parse('https://example.org'), {'mkv','mp4'});
    expect(result, {'https://example.org/a.MKV?x=1','https://example.org/b.mp4'});
  });
}
