import 'dart:io';

import 'place_names.dart';

/// Why an address cannot be used.
// policy: allow-public-api what the page says about an address.
enum AddressProblem {
  /// Not the address of a folder.
  unreadable,

  /// Without encryption, and not in the own network.
  notSafe,
}

/// The folder on a WebDAV server that the files are kept in.
// policy: allow-public-api what a person enters.
final class WebDavAddress {
  const WebDavAddress._(this.folder);

  /// Ends with [PlaceNames.folder] and a slash.
  final Uri folder;

  /// Whether everything, also the password, can be read on the way. Only in the
  /// own network, and only after a person was asked.
  bool get isOpen => folder.scheme == 'http';

  /// Null with a [problem] if [text] cannot be used.
  static ({WebDavAddress? address, AddressProblem? problem}) parse(
    String text,
  ) {
    const unreadable = (address: null, problem: AddressProblem.unreadable);
    final typed = text.trim();
    final uri = Uri.tryParse(typed.contains('://') ? typed : 'https://$typed');
    if (uri == null || uri.host.isEmpty || typed.contains(RegExp(r'\s'))) {
      return unreadable;
    }
    // A password in the address would get into places where it is shown.
    if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
      return unreadable;
    }
    if (uri.scheme != 'https' && uri.scheme != 'http') return unreadable;
    if (uri.scheme == 'http' && !_canBeNear(uri.host)) {
      return (address: null, problem: AddressProblem.notSafe);
    }
    final List<String> segments;
    try {
      segments = [
        for (final segment in uri.pathSegments)
          if (segment.isNotEmpty) segment,
      ];
    } on FormatException {
      return unreadable;
    } on ArgumentError {
      return unreadable;
    }
    if (segments.lastOrNull != PlaceNames.folder) {
      segments.add(PlaceNames.folder);
    }
    return (
      address: WebDavAddress._(uri.replace(pathSegments: [...segments, ''])),
      problem: null,
    );
  }

  /// Whether a name can belong to the own network. Where it leads is only known
  /// when it is called, see [isNear].
  static bool _canBeNear(String host) {
    if (InternetAddress.tryParse(host) case final address?) {
      return isNear(address);
    }
    return !host.contains('.') ||
        const [
          '.local',
          '.lan',
          '.home.arpa',
          '.internal',
        ].any(host.toLowerCase().endsWith);
  }

  /// Whether [address] is this phone, or in a private network.
  // policy: allow-public-api looked at again for every connection.
  static bool isNear(InternetAddress address) {
    if (address.isLoopback || address.isLinkLocal) return true;
    final [a, b, ...] = address.rawAddress;
    if (address.type == InternetAddressType.IPv6) return a & 0xfe == 0xfc;
    return a == 10 ||
        a == 172 && b >= 16 && b < 32 ||
        a == 192 && b == 168 ||
        // Between the devices of a private network such as Tailscale.
        a == 100 && b >= 64 && b < 128;
  }
}
