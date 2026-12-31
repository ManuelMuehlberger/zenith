import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/webdav_address.dart';

void main() {
  String? folder(String text) =>
      WebDavAddress.parse(text).address?.folder.toString();
  AddressProblem? problem(String text) => WebDavAddress.parse(text).problem;

  test('a folder of its own is used in the address', () {
    expect(
      folder(' https://cloud.example.org/remote.php/dav/files/sam '),
      'https://cloud.example.org/remote.php/dav/files/sam/Zenith/',
    );
    expect(folder('https://a.org'), 'https://a.org/Zenith/');
    expect(folder('https://a.org/x/Zenith/'), 'https://a.org/x/Zenith/');
    expect(folder('a.org:8443/dav'), 'https://a.org:8443/dav/Zenith/');
    expect(
      folder('https://a.org/Meine%20Dateien/Übung'),
      'https://a.org/Meine%20Dateien/%C3%9Cbung/Zenith/',
    );
  });

  test('the name of the folder stays in it, whatever it looks like', () {
    expect(
      folder('https://a.org/%zz/..%2Fx'),
      'https://a.org/%25zz/..%2Fx/Zenith/',
    );
    expect(folder('https://a.org/x/../y'), 'https://a.org/y/Zenith/');
  });

  test('what is no address of a folder is refused', () {
    for (final text in [
      '',
      'https://',
      'my server',
      'ftp://a.org/x',
      'file:///etc',
      'https://sam:secret@a.org/dav',
      'https://a.org/dav?x=1',
      'https://a.org/dav#x',
    ]) {
      expect(problem(text), AddressProblem.unreadable, reason: text);
      expect(folder(text), isNull);
    }
  });

  test('without encryption only in the own network, and that is said', () {
    for (final host in [
      '127.0.0.1:8080',
      '192.168.178.20',
      '10.0.0.5',
      '172.16.3.4',
      '172.31.3.4',
      '100.100.1.2',
      '169.254.3.4',
      '[::1]',
      '[fd12::1]',
      '[fe80::1]',
      'nas',
      'nas.local',
      'NAS.LAN',
    ]) {
      final address = WebDavAddress.parse('http://$host/dav').address;
      expect(address?.isOpen, isTrue, reason: host);
    }
    for (final host in [
      'a.org',
      '8.8.8.8',
      '172.32.0.1',
      '172.15.0.1',
      '192.169.0.1',
      '100.128.0.1',
      '11.0.0.1',
      '[2001:db8::1]',
      'local.evil.org',
      'nas.local.org',
    ]) {
      expect(problem('http://$host/dav'), AddressProblem.notSafe, reason: host);
    }
    expect(WebDavAddress.parse('https://nas/dav').address!.isOpen, isFalse);
  });

  test('an address that looks like another one counts as what it is', () {
    expect(WebDavAddress.isNear(InternetAddress('93.184.216.34')), isFalse);
    // An IPv4 address within IPv6.
    expect(WebDavAddress.isNear(InternetAddress('::ffff:8.8.8.8')), isFalse);
  });
}
