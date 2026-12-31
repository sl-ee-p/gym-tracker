#!/usr/bin/env python3
"""PlateLog's encrypted files (.platelog) without PlateLog.

    tool/sealed_file.py open <file.platelog> <out>       asks for the passphrase
    tool/sealed_file.py fixture                          writes test/fixtures/sealed_v1.platelog

A second implementation of lib/crypto/sealed_file.dart, on another library
(pip install cryptography): what one seals the other must open. The fixture is
frozen: every later version of the app has to open it. A backup is gzipped
JSON inside; body photos are a zip.
"""
import base64, getpass, gzip, json, os, sys

from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.hashes import SHA256
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC

TITLE = b"PlateLog encrypted file\n"
PIECE, TAG = 1 << 20, 16


def file_key(passphrase, kind, rounds, salt, file_salt):
    key = PBKDF2HMAC(SHA256(), 32, salt, rounds).derive(passphrase.strip().encode())
    return AESGCM(HKDF(SHA256(), 32, file_salt, b"PlateLog " + kind.encode()).derive(key))


def nonce(count, last):
    return count.to_bytes(11, "big") + bytes([last])


def seal(contents, passphrase, kind, rounds, salt, file_salt):
    header = TITLE + json.dumps({
        "version": 1, "kind": kind, "cipher": "aes-256-gcm", "piece": PIECE,
        "kdf": "pbkdf2-hmac-sha256", "rounds": rounds,
        "salt": base64.b64encode(salt).decode(), "file": base64.b64encode(file_salt).decode(),
    }).encode() + b"\n"
    cipher = file_key(passphrase, kind, rounds, salt, file_salt)
    pieces = [contents[i:i + PIECE] for i in range(0, len(contents), PIECE)] or [b""]
    return header + b"".join(
        cipher.encrypt(nonce(i, i == len(pieces) - 1), piece, header) for i, piece in enumerate(pieces))


def unseal(file, passphrase):
    assert file.startswith(TITLE), "not an encrypted PlateLog file"
    end = file.index(b"\n", len(TITLE)) + 1
    header, body, h = file[:end], file[end:], json.loads(file[len(TITLE):end])
    cipher = file_key(passphrase, h["kind"], h["rounds"], base64.b64decode(h["salt"]), base64.b64decode(h["file"]))
    size = h["piece"] + TAG
    pieces = [body[i:i + size] for i in range(0, len(body), size)]
    return b"".join(cipher.decrypt(nonce(i, i == len(pieces) - 1), piece, header) for i, piece in enumerate(pieces))


if __name__ == "__main__":
    if sys.argv[1:2] == ["open"] and len(sys.argv) == 4:
        contents = unseal(open(sys.argv[2], "rb").read(), getpass.getpass("Passphrase: "))
        if contents[:2] == b"\x1f\x8b":
            contents = gzip.decompress(contents)
        open(sys.argv[3], "wb").write(contents)
    elif sys.argv[1:] == ["fixture"]:
        # Over two pieces, the last one short.
        contents = bytes((i * 7 + i // 251) % 256 for i in range(2 * PIECE + 12345))
        path = os.path.join(os.path.dirname(__file__), "../test/fixtures/sealed_v1.platelog")
        open(path, "wb").write(seal(
            contents, "città à la carte 2026", "backup", 1000, bytes(range(16)), bytes(range(100, 116))))
    else:
        sys.exit(__doc__)
