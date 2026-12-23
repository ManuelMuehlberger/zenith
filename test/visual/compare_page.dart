import 'dart:io';

/// Writes compare.html into [out]: each result beside its reference picture,
/// and the difference of the two. It works when opened from disk.
void writeComparePage(Directory out, {required Directory references}) {
  final names = [
    for (final file in out.listSync().whereType<File>())
      if (file.path.endsWith('.png'))
        file.uri.pathSegments.last.replaceAll('.png', ''),
  ]..sort();
  final base = references.absolute.uri;
  final rows = StringBuffer();
  for (final name in names) {
    final reference = File('${references.path}/$name.webp').existsSync()
        ? base.resolve('$name.webp').toString()
        : null;
    final result = '${Uri.encodeComponent(name)}.png';
    rows.writeln('<h2 id="$name">$name</h2><div class="row">');
    if (reference == null) {
      rows.writeln('<p>No reference picture with this name.</p>');
    } else {
      rows.writeln(
        '<figure><img src="$reference"><figcaption>Reference</figcaption>'
        '</figure>',
      );
    }
    rows.writeln(
      '<figure><img src="$result"><figcaption>Result</figcaption></figure>',
    );
    if (reference != null) {
      rows.writeln(
        '<figure><div class="difference"><img src="$reference">'
        '<img src="$result"></div>'
        '<figcaption>Difference, black is equal</figcaption></figure>',
      );
    }
    rows.writeln('</div>');
  }
  File('${out.path}/compare.html').writeAsStringSync('''
<!doctype html>
<meta charset="utf-8">
<title>Zenith: pictures against the design</title>
<style>
  body { font: 14px system-ui, sans-serif; margin: 24px; background: #777; }
  .row { display: flex; gap: 16px; align-items: flex-start; }
  figure { margin: 0; }
  img { display: block; width: 390px; }
  .difference { position: relative; isolation: isolate; background: #000; }
  .difference img + img {
    position: absolute; left: 0; top: 0; mix-blend-mode: difference;
  }
</style>
<p>${names.map((n) => '<a href="#$n">$n</a>').join(' · ')}</p>
$rows''');
}
