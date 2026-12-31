import 'package:xml/xml.dart' show XmlException;
import 'package:xml/xml_events.dart';

import 'place.dart';

/// Reads the files of one folder out of the answer to a PROPFIND. Whatever the
/// server says is only taken as names and sizes. Throws a [FormatException] if
/// it is not such an answer.
// policy: allow-public-api what a server says is in the folder.
List<PlaceFile> readWebDavListing(String text) => _Listing().read(text);

/// Names that this app gives its files, and nothing that leads elsewhere.
// policy: allow-public-api no other name ever gets into an address.
bool isPlainName(String name) =>
    name.length <= 200 &&
    RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$').hasMatch(name);

final class _Entry {
  final href = StringBuffer();
  var isFolder = false;
  int? size;

  /// Whether the server found any of what was asked.
  var isThere = false;

  /// The path in words, or null if it cannot be read.
  List<String>? get path {
    try {
      return [
        for (final word in Uri.parse('$href'.trim()).pathSegments)
          if (word.isNotEmpty) word,
      ];
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}

final class _Listing {
  static const _deepest = 32;

  final _entries = <_Entry>[];
  final _stack = <String>[];

  /// Of one group of properties, which counts if its status is good.
  final _status = StringBuffer();
  final _size = StringBuffer();
  var _isFolder = false;

  List<PlaceFile> read(String text) {
    try {
      final events = parseEvents(text, withParent: true, validateNesting: true);
      for (final event in events) {
        switch (event) {
          // Nothing of what can be declared there is needed.
          case XmlDoctypeEvent():
            throw const FormatException('doctype');
          case XmlStartElementEvent():
            _start(event.namespaceUri == 'DAV:' ? event.localName : '');
            if (event.isSelfClosing) _end();
          case XmlEndElementEvent():
            _end();
          case XmlTextEvent(:final value) || XmlCDATAEvent(:final value):
            _text(value);
        }
      }
    } on XmlException {
      // Not what is around the error, it could hold a name.
      throw const FormatException('not XML');
    }
    return _files();
  }

  void _start(String name) {
    if (_stack.isEmpty && name != 'multistatus') {
      throw const FormatException('not a listing');
    }
    _stack.add(name);
    if (_stack.length > _deepest) throw const FormatException('too deep');
    if (_isAt(['response'])) _entries.add(_Entry());
    if (_isAt(['response', 'propstat'])) {
      _status.clear();
      _size.clear();
      _isFolder = false;
    }
    if (_isAt(_inProp(['resourcetype', 'collection']))) _isFolder = true;
  }

  static List<String> _inProp(List<String> path) => [
    'response',
    'propstat',
    'prop',
    ...path,
  ];

  bool _isAt(List<String> path) {
    if (_stack.length != path.length + 1) return false;
    for (final (index, name) in path.indexed) {
      if (_stack[index + 1] != name) return false;
    }
    return true;
  }

  void _text(String value) {
    if (_isAt(['response', 'href'])) _entries.last.href.write(value);
    if (_isAt(['response', 'propstat', 'status'])) _status.write(value);
    if (_isAt(_inProp(['getcontentlength']))) _size.write(value);
  }

  void _end() {
    if (_isAt(['response', 'propstat']) &&
        RegExp(r'^\s*HTTP/\S+\s+200\b').hasMatch('$_status')) {
      _entries.last
        ..isThere = true
        ..isFolder |= _isFolder
        ..size ??= _sizeOf('$_size');
    }
    _stack.removeLast();
  }

  static int? _sizeOf(String text) {
    final size = int.tryParse(text.trim());
    return size == null || size < 0 ? null : size;
  }

  List<PlaceFile> _files() {
    final found = [
      for (final entry in _entries)
        if (entry.isThere)
          if (entry.path case final path?) (entry: entry, path: path),
    ];
    // The folder itself. Its path can be another one than was asked for, if the
    // server is behind something that changes addresses.
    final folders = [
      for (final one in found)
        if (one.entry.isFolder) one.path,
    ]..sort((a, b) => a.length.compareTo(b.length));
    if (folders.isEmpty) throw const FormatException('no folder');
    final folder = folders.first;
    return [
      for (final (:entry, :path) in found)
        if (!entry.isFolder && _isIn(folder, path) && isPlainName(path.last))
          (name: path.last, size: entry.size),
    ];
  }

  static bool _isIn(List<String> folder, List<String> path) =>
      path.length == folder.length + 1 &&
      path.take(folder.length).join('/') == folder.join('/');
}
