/// PlateLog's encrypted files, `.platelog`: backups, and body photos on their
/// way to another phone. Pure Dart.
///
/// Every step is a published one, from the `cryptography` package:
///
/// 1. The passphrase becomes a key with PBKDF2-HMAC-SHA256 ([SealKey]).
/// 2. Each file gets a key of its own from that one with HKDF-SHA256 and 16
///    random bytes, so no two files are ever sealed with the same.
/// 3. The contents go in pieces of [_piece] bytes, each through AES-256-GCM.
///    The nonce counts the pieces and marks the last one (the STREAM
///    construction, as in the `age` format): a piece changed, moved, left out
///    or cut off is noticed, and only one is in memory at a time.
///
/// The header is two lines of text: what the file is, and what is needed to
/// open it but the passphrase. It is part of what every piece is checked
/// against.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// The first line of every sealed file.
const _title = 'PlateLog encrypted file\n';
const _version = 1;
const _piece = 1 << 20;
const _tagLength = 16;
const _saltLength = 16;

/// More than any header has.
const _maxHeader = 1024;

final _gcm = DartAesGcm.with256bits();

/// What is inside.
enum SealedKind { backup, photos }

enum SealedProblem {
  /// A wrong passphrase, or a file that was damaged: the cipher can't tell
  /// which.
  locked,

  /// Not even the header can be read.
  damaged,

  /// Made by a newer version of the app.
  newer,
}

class SealedFileException implements Exception {
  const SealedFileException(this.problem);

  final SealedProblem problem;

  @override
  String toString() => 'SealedFileException(${problem.name})';
}

/// A key made from a passphrase, with what it takes to make it again.
class SealKey {
  const SealKey({
    required this.bytes,
    required this.salt,
    required this.rounds,
  });

  /// What a guess costs whoever finds a file: OWASP's figure for this
  /// function (2023). A few seconds on a phone, and only when the passphrase
  /// is typed.
  static const defaultRounds = 600000;

  /// A header asking for more is a trap, not a file of ours.
  static const maxRounds = 5000000;

  final Uint8List bytes;
  final Uint8List salt;
  final int rounds;

  /// Slow on purpose: run it on another isolate. Blanks around [passphrase]
  /// don't count, as keyboards add them by themselves.
  static Future<SealKey> derive(
    String passphrase, {
    Uint8List? salt,
    int rounds = defaultRounds,
  }) async {
    final by = salt ?? randomBytes(_saltLength);
    final key =
        await DartPbkdf2(
          macAlgorithm: const DartHmac(DartSha256()),
          iterations: rounds,
          bits: 256,
        ).deriveKey(
          secretKey: SecretKey(utf8.encode(passphrase.trim())),
          nonce: by,
        );
    return SealKey(
      bytes: Uint8List.fromList(await key.extractBytes()),
      salt: by,
      rounds: rounds,
    );
  }

  /// Whether this key was made for the file of [header].
  bool opens(SealedHeader header) =>
      header.rounds == rounds && _same(header.salt, salt);

  @override
  String toString() => 'SealKey';
}

Uint8List randomBytes(int length) {
  final random = Random.secure();
  return Uint8List.fromList([
    for (var i = 0; i < length; i++) random.nextInt(256),
  ]);
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The two lines at the start of a sealed file.
class SealedHeader {
  SealedHeader._({
    required this.kind,
    required this.salt,
    required this.rounds,
    required this.fileSalt,
    required this.bytes,
  });

  factory SealedHeader.make(
    SealedKind kind,
    SealKey key,
    Uint8List fileSalt,
  ) => SealedHeader._(
    kind: kind,
    salt: key.salt,
    rounds: key.rounds,
    fileSalt: fileSalt,
    bytes: utf8.encode(
      '$_title${jsonEncode({'version': _version, 'kind': kind.name, 'cipher': 'aes-256-gcm', 'piece': _piece, 'kdf': 'pbkdf2-hmac-sha256', 'rounds': key.rounds, 'salt': base64.encode(key.salt), 'file': base64.encode(fileSalt)})}\n',
    ),
  );

  final SealedKind kind;
  final Uint8List salt;
  final int rounds;
  final Uint8List fileSalt;

  /// As they are in the file.
  final Uint8List bytes;

  /// Whether [start] begins like a sealed file; null while there are too few
  /// bytes to say.
  static bool? isStartOf(List<int> start) {
    final title = ascii.encode(_title);
    for (var i = 0; i < title.length; i++) {
      if (i == start.length) return null;
      if (start[i] != title[i]) return false;
    }
    return true;
  }

  /// The header of [file], which begins like one ([isStartOf]); null while it
  /// isn't there whole. Throws a [SealedFileException].
  static SealedHeader? read(Uint8List file) {
    final end = file.indexOf(0x0a, _title.length);
    if (end < 0) {
      if (file.length > _maxHeader) throw _damaged;
      return null;
    }
    if (end >= _maxHeader) throw _damaged;
    try {
      final fields = jsonDecode(
        utf8.decode(Uint8List.sublistView(file, _title.length, end)),
      ) as Map<String, dynamic>;
      final version = fields['version'] as int;
      if (version > _version) {
        throw const SealedFileException(SealedProblem.newer);
      }
      final kind = SealedKind.values.asNameMap()[fields['kind']];
      final salt = base64.decode(fields['salt'] as String);
      final fileSalt = base64.decode(fields['file'] as String);
      final rounds = fields['rounds'] as int;
      if (kind == null ||
          fields['cipher'] != 'aes-256-gcm' ||
          fields['kdf'] != 'pbkdf2-hmac-sha256' ||
          fields['piece'] != _piece ||
          salt.length != _saltLength ||
          fileSalt.length != _saltLength ||
          rounds < 1 ||
          rounds > SealKey.maxRounds) {
        throw _damaged;
      }
      return SealedHeader._(
        kind: kind,
        salt: salt,
        rounds: rounds,
        fileSalt: fileSalt,
        bytes: Uint8List.sublistView(file, 0, end + 1),
      );
    } on SealedFileException {
      rethrow;
    } catch (_) {
      throw _damaged;
    }
  }
}

const _damaged = SealedFileException(SealedProblem.damaged);
const _locked = SealedFileException(SealedProblem.locked);

/// Seals or opens the pieces of one file, in order.
class _Pieces {
  _Pieces._(this._key, this._header);

  static Future<_Pieces> of(SealedHeader header, SealKey key) async =>
      _Pieces._(
        await const DartHkdf(
          hmac: DartHmac(DartSha256()),
          outputLength: 32,
        ).deriveKey(
          secretKey: SecretKey(key.bytes),
          nonce: header.fileSalt,
          info: utf8.encode('PlateLog ${header.kind.name}'),
        ),
        header.bytes,
      );

  final SecretKey _key;
  final Uint8List _header;
  int _count = 0;

  Uint8List _nonce({required bool isLast}) =>
      (ByteData(12)
            // Eleven bytes for the count, one for the mark.
            ..setUint32(7, _count++)
            ..setUint8(11, isLast ? 1 : 0))
          .buffer
          .asUint8List();

  Future<Uint8List> seal(Uint8List piece, {required bool isLast}) async {
    final box = await _gcm.encrypt(
      piece,
      secretKey: _key,
      nonce: _nonce(isLast: isLast),
      aad: _header,
    );
    return Uint8List(piece.length + _tagLength)
      ..setAll(0, box.cipherText)
      ..setAll(piece.length, box.mac.bytes);
  }

  Future<Uint8List> open(Uint8List sealed, {required bool isLast}) async {
    if (sealed.length < _tagLength) throw _locked;
    final length = sealed.length - _tagLength;
    try {
      final piece = await _gcm.decrypt(
        SecretBox(
          Uint8List.sublistView(sealed, 0, length),
          nonce: _nonce(isLast: isLast),
          mac: Mac(Uint8List.sublistView(sealed, length)),
        ),
        secretKey: _key,
        aad: _header,
      );
      return piece is Uint8List ? piece : Uint8List.fromList(piece);
    } on SecretBoxAuthenticationError {
      throw _locked;
    }
  }
}

/// Cuts [stream] into pieces of [size] and hands each on once it is known
/// whether another follows. An empty stream is one empty piece.
Stream<(Uint8List, bool isLast)> _cut(
  Stream<List<int>> stream,
  int size,
) async* {
  var rest = BytesBuilder(copy: false);
  await for (final chunk in stream) {
    rest.add(chunk);
    if (rest.length <= size) continue;
    final all = rest.takeBytes();
    var at = 0;
    // Strictly more: a last piece that is full must still be marked.
    for (; all.length - at > size; at += size) {
      yield (Uint8List.sublistView(all, at, at + size), false);
    }
    rest = BytesBuilder(copy: false)..add(Uint8List.sublistView(all, at));
  }
  yield (rest.takeBytes(), true);
}

/// [contents] as a sealed file.
Stream<Uint8List> sealStream(
  Stream<List<int>> contents, {
  required SealedKind kind,
  required SealKey key,
  Uint8List? fileSalt,
}) async* {
  final header = SealedHeader.make(
    kind,
    key,
    fileSalt ?? randomBytes(_saltLength),
  );
  final pieces = await _Pieces.of(header, key);
  yield header.bytes;
  await for (final (piece, isLast) in _cut(contents, _piece)) {
    yield await pieces.seal(piece, isLast: isLast);
  }
}

/// The contents of a sealed file whose [header] has been read: [body] is what
/// follows it. Each piece comes out only once it is known to be right, but the
/// file is whole only when the stream has ended without an error. Throws a
/// [SealedFileException].
Stream<Uint8List> openStream(
  Stream<List<int>> body, {
  required SealedHeader header,
  required SealKey key,
}) async* {
  final pieces = await _Pieces.of(header, key);
  await for (final (piece, isLast) in _cut(body, _piece + _tagLength)) {
    yield await pieces.open(piece, isLast: isLast);
  }
}

/// [sealStream] for contents that are in memory.
Future<Uint8List> sealBytes(
  Uint8List contents, {
  required SealedKind kind,
  required SealKey key,
  Uint8List? fileSalt,
}) => _joined(
  sealStream(Stream.value(contents), kind: kind, key: key, fileSalt: fileSalt),
);

/// [openStream] for a whole [file] in memory.
Future<Uint8List> openBytes(Uint8List file, SealKey key) async {
  if (SealedHeader.isStartOf(file) != true) throw _damaged;
  final header = SealedHeader.read(file);
  if (header == null) throw _damaged;
  return _joined(
    openStream(
      Stream.value(Uint8List.sublistView(file, header.bytes.length)),
      header: header,
      key: key,
    ),
  );
}

Future<Uint8List> _joined(Stream<Uint8List> stream) async {
  final all = BytesBuilder(copy: false);
  await stream.forEach(all.add);
  return all.takeBytes();
}
