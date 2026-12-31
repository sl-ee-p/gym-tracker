// The encrypted file format (plan 13, E3): the building blocks against their
// published test vectors, the whole against a second implementation
// (tool/sealed_file.py), and every way a file can be wrong.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/crypto/sealed_file.dart';

Uint8List hex(String text) => Uint8List.fromList([
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
]);

void main() {
  const piece = 1 << 20;

  Uint8List contents(int length) => Uint8List.fromList([
    for (var i = 0; i < length; i++) (i * 7 + i ~/ 251) % 256,
  ]);

  late SealKey key;

  setUpAll(() async {
    key = await SealKey.derive('correct horse', rounds: 10);
  });

  Future<Uint8List> seal(Uint8List contents, {SealKey? by}) =>
      sealBytes(contents, kind: SealedKind.backup, key: by ?? key);

  Matcher fails(SealedProblem problem) => throwsA(
    isA<SealedFileException>().having((e) => e.problem, 'problem', problem),
  );

  group('published vectors', () {
    // RFC 7914 § 11.
    test('PBKDF2-HMAC-SHA256', () async {
      for (final (passphrase, salt, rounds, out) in [
        (
          'passwd',
          'salt',
          1,
          '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
              '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
        ),
        (
          'Password',
          'NaCl',
          80000,
          '4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56'
              'a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d',
        ),
      ]) {
        final derived =
            await DartPbkdf2(
              macAlgorithm: const DartHmac(DartSha256()),
              iterations: rounds,
              bits: 512,
            ).deriveKey(
              secretKey: SecretKey(utf8.encode(passphrase)),
              nonce: utf8.encode(salt),
            );
        expect(await derived.extractBytes(), hex(out));
      }
    });

    // RFC 5869 A.1.
    test('HKDF-SHA256', () async {
      final derived =
          await const DartHkdf(
            hmac: DartHmac(DartSha256()),
            outputLength: 42,
          ).deriveKey(
            secretKey: SecretKey(hex('0b' * 22)),
            nonce: hex('000102030405060708090a0b0c'),
            info: hex('f0f1f2f3f4f5f6f7f8f9'),
          );
      expect(
        await derived.extractBytes(),
        hex(
          '3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf'
          '34007208d5b887185865',
        ),
      );
    });

    // Test case 16 of the GCM specification (McGrew and Viega).
    test('AES-256-GCM', () async {
      final box = await DartAesGcm.with256bits().encrypt(
        hex(
          'd9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a72'
          '1c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39',
        ),
        secretKey: SecretKey(
          hex(
            'feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308',
          ),
        ),
        nonce: hex('cafebabefacedbaddecaf888'),
        aad: hex('feedfacedeadbeeffeedfacedeadbeefabaddad2'),
      );
      expect(
        box.cipherText,
        hex(
          '522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa'
          '8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662',
        ),
      );
      expect(box.mac.bytes, hex('76fc6ece0f4e1768cddf8853bb2d551b'));
    });
  });

  test('opens what the Python script sealed, also years from now', () async {
    final file = File('test/fixtures/sealed_v1.platelog').readAsBytesSync();
    final header = SealedHeader.read(file)!;
    expect(header.kind, SealedKind.backup);
    final theirs = await SealKey.derive(
      ' città à la carte 2026 ',
      salt: header.salt,
      rounds: header.rounds,
    );
    expect(theirs.opens(header), isTrue);
    expect(await openBytes(file, theirs), contents(2 * piece + 12345));

    // And byte for byte what this one makes of the same, but for the spaces
    // Python writes in the header, which every piece is checked against.
    final ours = await sealBytes(
      contents(100),
      kind: SealedKind.backup,
      key: theirs,
      fileSalt: header.fileSalt,
    );
    expect(await openBytes(ours, theirs), contents(100));
  });

  test('any length comes back as it was', () async {
    for (final length in [0, 1, piece - 1, piece, piece + 1, 2 * piece]) {
      final sealed = await seal(contents(length));
      expect(await openBytes(sealed, key), contents(length), reason: '$length');
      // A last piece that is full has none after it, or another
      // implementation would take the empty one for a file cut short.
      final header = SealedHeader.read(sealed)!.bytes.length;
      final pieces = length == 0 ? 1 : (length / piece).ceil();
      expect(sealed.length, header + length + 16 * pieces, reason: '$length');
    }
  });

  test('in pieces from any stream', () async {
    final all = contents(piece + 5000);
    final chunks = [
      for (var i = 0; i < all.length; i += 70001)
        all.sublist(i, i + 70001 > all.length ? all.length : i + 70001),
    ];
    final sealed = BytesBuilder();
    await sealStream(
      Stream.fromIterable(chunks),
      kind: SealedKind.photos,
      key: key,
    ).forEach(sealed.add);
    expect(await openBytes(sealed.toBytes(), key), all);
  });

  test('the same contents never give the same file', () async {
    final once = await seal(contents(100));
    final again = await seal(contents(100));
    expect(
      once.sublist(once.length - 116),
      isNot(again.sublist(again.length - 116)),
    );
  });

  test('nothing of the contents or the key is in it', () async {
    final sealed = latin1.decode(await seal(utf8.encode('Bench Press ' * 50)));
    expect(sealed, isNot(contains('Bench')));
    expect(sealed, isNot(contains(base64.encode(key.bytes))));
    expect('$key', isNot(contains('${key.bytes.first}')));
  });

  test('one byte changed anywhere is refused', () async {
    final sealed = await seal(contents(300));
    for (var i = 0; i < sealed.length; i++) {
      final changed = Uint8List.fromList(sealed)..[i] ^= 1;
      await expectLater(
        openBytes(changed, key),
        throwsA(isA<SealedFileException>()),
        reason: 'byte $i',
      );
    }
  });

  test('cut short, also between two pieces, and pieces out of order', () async {
    final sealed = await seal(contents(2 * piece + 10));
    final start = SealedHeader.read(sealed)!.bytes.length;
    const whole = piece + 16;
    for (final end in [start, start + 10, start + whole, start + 2 * whole]) {
      await expectLater(
        openBytes(Uint8List.sublistView(sealed, 0, end), key),
        fails(SealedProblem.locked),
        reason: '$end',
      );
    }
    final swapped = Uint8List.fromList([
      ...sealed.sublist(0, start),
      ...sealed.sublist(start + whole, start + 2 * whole),
      ...sealed.sublist(start, start + whole),
      ...sealed.sublist(start + 2 * whole),
    ]);
    await expectLater(openBytes(swapped, key), fails(SealedProblem.locked));
  });

  test('a wrong passphrase, and a file for something else', () async {
    final sealed = await seal(contents(10));
    final header = SealedHeader.read(sealed)!;
    final wrong = await SealKey.derive(
      'correct Horse',
      salt: header.salt,
      rounds: header.rounds,
    );
    await expectLater(openBytes(sealed, wrong), fails(SealedProblem.locked));
    final text = latin1.decode(sealed).replaceFirst('backup', 'photos');
    await expectLater(
      openBytes(latin1.encode(text), key),
      fails(SealedProblem.locked),
    );
  });

  group('the header', () {
    Uint8List changed(Map<String, Object?> change) {
      final made = SealedHeader.make(SealedKind.backup, key, randomBytes(16));
      final lines = utf8.decode(made.bytes).split('\n');
      final fields = jsonDecode(lines[1]) as Map<String, dynamic>
        ..addAll(change);
      return utf8.encode('${lines[0]}\n${jsonEncode(fields)}\n');
    }

    test('a newer version says so', () {
      expect(
        () => SealedHeader.read(changed({'version': 2, 'cipher': 'other'})),
        fails(SealedProblem.newer),
      );
    });

    test('one that makes no sense is damaged, and so is one that asks for '
        'hours of work', () {
      for (final change in [
        {'rounds': SealKey.maxRounds + 1},
        {'rounds': 0},
        {'rounds': 'many'},
        {'salt': 'AAAA'},
        {'file': '%'},
        {'kind': 'film'},
        {'cipher': 'rot13'},
        {'piece': 1 << 40},
      ]) {
        expect(
          () => SealedHeader.read(changed(change)),
          fails(SealedProblem.damaged),
          reason: '$change',
        );
      }
      expect(
        () => SealedHeader.read(
          utf8.encode('PlateLog encrypted file\n${'x' * 2000}'),
        ),
        fails(SealedProblem.damaged),
      );
    });

    test('is known by its first bytes', () {
      expect(SealedHeader.isStartOf(utf8.encode('Plate')), isNull);
      expect(SealedHeader.isStartOf(utf8.encode('{"format"')), isFalse);
      expect(SealedHeader.isStartOf(changed({})), isTrue);
      expect(
        SealedHeader.read(utf8.encode('PlateLog encrypted file\n{')),
        isNull,
      );
    });
  });
}
