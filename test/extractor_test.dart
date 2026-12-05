import 'package:flutter_test/flutter_test.dart';
import 'package:linkhunter/extractor.dart';
void main() {
  test('filters and deduplicates authorized sample URLs', () {
    final result = extractLinks('<a href="/a.MKV?x=1">a</a><a href="/a.MKV?x=1">b</a><video src="/b.mp4"></video><a href="/c.jpg">c</a>', Uri.parse('https://example.org'), {'mkv','mp4'});
    expect(result, {'https://example.org/a.MKV?x=1','https://example.org/b.mp4'});
  });
  test('handles lazy attributes, fragments and invalid schemes', () {
    final result = extractLinks(
      '<video data-src="/a.MP4#fragment"></video><a data-href="//example.org/b.mkv">b</a><a href="ftp://example.org/c.mp4">c</a><a href="/d.mp4.jpg">d</a>',
      Uri.parse('https://example.org/'), {'mp4', 'mkv'});
    expect(result, {'https://example.org/a.MP4', 'https://example.org/b.mkv'});
  });
  test('empty format selection returns no links', () {
    expect(extractLinks('<a href="/a.mp4">a</a>', Uri.parse('https://example.org/'), {}), isEmpty);
  });
}
