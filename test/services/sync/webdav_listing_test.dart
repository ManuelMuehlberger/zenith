import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/webdav_listing.dart';

import 'dav_server.dart';

void main() {
  const folder = '/dav/Zenith/';
  String text(List<String> entries) =>
      '${readWebDavListing(multistatus([folderEntry(folder), ...entries]))}';

  test('the files of the folder with their sizes, and not the folder', () {
    expect(
      text([
        fileEntry('${folder}a.zen', 12),
        fileEntry('${folder}b.zen', null),
        fileEntry('${folder}c.zen', 'much'),
        fileEntry('${folder}d.zen', -4),
        folderEntry('${folder}more/'),
      ]),
      '[(name: a.zen, size: 12), (name: b.zen, size: null), '
      '(name: c.zen, size: null), (name: d.zen, size: null)]',
    );
  });

  test('addresses in every form that servers use', () {
    for (final href in [
      '/dav/Zenith/a.zen',
      'https://cloud.example.org/dav/Zenith/a.zen',
      '//cloud.example.org/dav/Zenith/a.zen',
      '/dav//Zenith/a%2Ezen',
      '\n /dav/%5Aenith/a.zen \n',
    ]) {
      expect(text([fileEntry(href, 1)]), '[(name: a.zen, size: 1)]');
    }
  });

  test('another path than was asked for, as behind a proxy', () {
    final answer = multistatus([
      fileEntry('/inner/x/Zenith/a.zen', 1),
      folderEntry('/inner/x/Zenith/'),
      fileEntry('/dav/Zenith/b.zen', 1),
    ]);
    expect('${readWebDavListing(answer)}', '[(name: a.zen, size: 1)]');
  });

  test('names that lead elsewhere are left out', () {
    expect(
      text([
        for (final name in [
          '../a.zen',
          '..',
          '%2e%2e',
          '..%2Fa.zen',
          '%2e%2e%2fa.zen',
          'x/a.zen',
          'x%2Fa.zen',
          'a%00.zen',
          'a b.zen',
          '.hidden',
          'a%0d%0aHost:%20x',
          'ü.zen',
          'a.zen?x=/../b.zen#y',
          '%',
          '%zz',
          '%ff%fe',
          'a' * 201,
          '',
        ])
          fileEntry('$folder$name', 1),
        fileEntry('/dav/Other/other.zen', 1),
      ]),
      // Only what is in front of the question mark.
      '[(name: a.zen, size: 1)]',
    );
  });

  test('other prefixes, several groups, and texts that are no address', () {
    const answer = '''
<multistatus xmlns="DAV:" xmlns:o="http://owncloud.org/ns">
  <response>
    <href>/Zenith/</href>
    <propstat><status>HTTP/1.1 200 OK</status>
      <prop><resourcetype><collection/></resourcetype></prop></propstat>
  </response>
  <response>
    <href>/Zenith/a&#46;zen</href>
    <propstat><prop><getcontentlength>9</getcontentlength></prop>
      <status>HTTP/1.1 404 Not Found</status></propstat>
    <propstat><prop><o:size>7</o:size><getcontentlength><![CDATA[8]]></getcontentlength>
      <resourcetype/>
      <lockdiscovery><activelock><lockroot><href>/Zenith/lock.zen</href>
      </lockroot></activelock></lockdiscovery></prop>
      <status>HTTP/2 200</status></propstat>
  </response>
  <o:response><href>/Zenith/foreign.zen</href></o:response>
  <response><href>/Zenith/gone.zen</href>
    <status>HTTP/1.1 404 Not Found</status></response>
</multistatus>''';
    expect('${readWebDavListing(answer)}', '[(name: a.zen, size: 8)]');
  });

  test('anything else is refused', () {
    final good = multistatus([folderEntry(folder), fileEntry('${folder}a', 1)]);
    for (final answer in [
      '',
      'OK',
      '{"files": []}',
      '<html><body>Please sign in</body></html>',
      '<!DOCTYPE html><html></html>',
      // Not even the folder that was asked for.
      multistatus([]),
      multistatus([fileEntry('${folder}a.zen', 1)]),
      // Of another kind.
      good.replaceAll('multistatus', 'error'),
      good.replaceAll('DAV:', 'http://example.org'),
      // Cut off.
      good.substring(0, good.length ~/ 2),
      good.substring(0, good.length - 5),
      // Things that make a reader fetch files, or run out of memory.
      '<!DOCTYPE x [<!ENTITY a SYSTEM "file:///etc/passwd">]>$good',
      '<!DOCTYPE x [<!ENTITY a "aa"><!ENTITY b "&a;&a;">]>$good',
      '<D:multistatus xmlns:D="DAV:">${'<a>' * 100000}',
      good.replaceFirst(
        '<D:response>',
        '${'<a>' * 99}${'</a>' * 99}<D:response>',
      ),
    ]) {
      expect(
        () => readWebDavListing(answer),
        throwsFormatException,
        reason: answer.substring(0, answer.length.clamp(0, 60)),
      );
    }
  });

  test('ten thousand files are read in a moment', () {
    final answer = multistatus([
      folderEntry(folder),
      for (var i = 0; i < 10000; i++) fileEntry('${folder}a$i.zen', i),
    ]);
    final watch = Stopwatch()..start();
    expect(readWebDavListing(answer), hasLength(10000));
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
