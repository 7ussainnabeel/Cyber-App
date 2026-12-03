import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class KdbxEntry {
  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;

  const KdbxEntry({
    required this.title,
    required this.username,
    required this.password,
    this.url = '',
    this.notes = '',
  });
}

class KdbxHeader {
  final int majorVersion;
  final int minorVersion;
  final Uint8List masterSeed;
  final Uint8List transformSeed;
  final int transformRounds;
  final Uint8List encryptionIv;
  final Uint8List protectedStreamKey;
  final Uint8List streamStartBytes;
  final int compressionFlags;
  final int innerStreamId;
  final int payloadOffset;

  const KdbxHeader({
    required this.majorVersion,
    required this.minorVersion,
    required this.masterSeed,
    required this.transformSeed,
    required this.transformRounds,
    required this.encryptionIv,
    required this.protectedStreamKey,
    required this.streamStartBytes,
    required this.compressionFlags,
    required this.innerStreamId,
    required this.payloadOffset,
  });
}

/// Pure-Dart KeePass KDBX 3.x decryptor (AES-256-CBC + AES-KDF + GZip + Salsa20).
class KdbxDecryptor {
  static bool isKdbx(Uint8List bytes) {
    return bytes.length >= 12 &&
        bytes[0] == 0x03 &&
        bytes[1] == 0xD9 &&
        bytes[2] == 0xA2 &&
        bytes[3] == 0x9A;
  }

  static KdbxHeader parseHeader(Uint8List bytes) {
    if (!isKdbx(bytes)) {
      throw const FormatException('Not a valid KDBX file (missing magic bytes).');
    }
    final bd = ByteData.sublistView(bytes);
    final minor = bd.getUint16(8, Endian.little);
    final major = bd.getUint16(10, Endian.little);

    if (major >= 4) {
      throw const FormatException(
        'KDBX 4.x (Argon2) detected. Export as KDBX 3.1 or KeePass XML/CSV in KeePassXC for instant mobile unlock.',
      );
    }

    int offset = 12;
    Uint8List masterSeed = Uint8List(0);
    Uint8List transformSeed = Uint8List(0);
    int transformRounds = 6000;
    Uint8List encryptionIv = Uint8List(0);
    Uint8List protectedStreamKey = Uint8List(0);
    Uint8List streamStartBytes = Uint8List(0);
    int compressionFlags = 1;
    int innerStreamId = 2;

    while (offset + 3 <= bytes.length) {
      final fieldId = bytes[offset];
      final len = bd.getUint16(offset + 1, Endian.little);
      offset += 3;
      if (offset + len > bytes.length) break;
      final data = Uint8List.sublistView(bytes, offset, offset + len);
      offset += len;

      switch (fieldId) {
        case 0:
          return KdbxHeader(
            majorVersion: major,
            minorVersion: minor,
            masterSeed: masterSeed,
            transformSeed: transformSeed,
            transformRounds: transformRounds,
            encryptionIv: encryptionIv,
            protectedStreamKey: protectedStreamKey,
            streamStartBytes: streamStartBytes,
            compressionFlags: compressionFlags,
            innerStreamId: innerStreamId,
            payloadOffset: offset,
          );
        case 3:
          if (len >= 4) compressionFlags = ByteData.sublistView(data).getUint32(0, Endian.little);
          break;
        case 4:
          masterSeed = Uint8List.fromList(data);
          break;
        case 5:
          transformSeed = Uint8List.fromList(data);
          break;
        case 6:
          if (len >= 8) transformRounds = ByteData.sublistView(data).getUint64(0, Endian.little);
          break;
        case 7:
          encryptionIv = Uint8List.fromList(data);
          break;
        case 8:
          protectedStreamKey = Uint8List.fromList(data);
          break;
        case 9:
          streamStartBytes = Uint8List.fromList(data);
          break;
        case 10:
          if (len >= 4) innerStreamId = ByteData.sublistView(data).getUint32(0, Endian.little);
          break;
      }
    }
    throw const FormatException('Truncated KDBX header.');
  }

  static List<KdbxEntry> decryptKdbx(Uint8List bytes, String masterPassword) {
    final hdr = parseHeader(bytes);

    // 1. Composite key = SHA256(SHA256(password))
    final passHash = sha256.convert(utf8.encode(masterPassword)).bytes;
    final compositeKey = Uint8List.fromList(sha256.convert(passHash).bytes);

    // 2. Transform key with AES-256-ECB for transformRounds
    final transformed = _Aes256.transformKey(compositeKey, hdr.transformSeed, hdr.transformRounds);
    final transformedHash = sha256.convert(transformed).bytes;

    // 3. Master key = SHA256(masterSeed || transformedHash)
    final masterKey = Uint8List.fromList(
      sha256.convert([...hdr.masterSeed, ...transformedHash]).bytes,
    );

    // 4. Decrypt payload with AES-256-CBC
    final cipherBytes = Uint8List.sublistView(bytes, hdr.payloadOffset);
    final decrypted = _Aes256.decryptCbc(cipherBytes, masterKey, hdr.encryptionIv);

    if (decrypted.length < 32) {
      throw const FormatException('Invalid master password or corrupted KDBX payload.');
    }
    for (var i = 0; i < 32; i++) {
      if (decrypted[i] != hdr.streamStartBytes[i]) {
        throw const FormatException('Incorrect master password.');
      }
    }

    // 5. Unwrap hashed blocks
    final bodyStream = BytesBuilder();
    int pos = 32;
    final bd = ByteData.sublistView(decrypted);
    while (pos + 40 <= decrypted.length) {
      pos += 4; // blockIndex
      pos += 32; // blockHash
      final blockSize = bd.getUint32(pos, Endian.little);
      pos += 4;
      if (blockSize == 0) break;
      if (pos + blockSize > decrypted.length) break;
      bodyStream.add(Uint8List.sublistView(decrypted, pos, pos + blockSize));
      pos += blockSize;
    }

    var xmlBytes = bodyStream.toBytes();
    if (hdr.compressionFlags == 1) {
      xmlBytes = Uint8List.fromList(gzip.decode(xmlBytes));
    }

    final xmlText = utf8.decode(xmlBytes, allowMalformed: true);
    return parseXmlEntries(xmlText, protectedStreamKey: hdr.protectedStreamKey, innerStreamId: hdr.innerStreamId);
  }

  static List<KdbxEntry> parseXmlEntries(
    String xmlText, {
    Uint8List? protectedStreamKey,
    int innerStreamId = 2,
  }) {
    _Salsa20? salsa;
    if (protectedStreamKey != null && protectedStreamKey.isNotEmpty && innerStreamId == 2) {
      final key = Uint8List.fromList(sha256.convert(protectedStreamKey).bytes);
      final iv = Uint8List.fromList([0xE8, 0x30, 0x09, 0x4B, 0x97, 0x20, 0x5D, 0x2A]);
      salsa = _Salsa20(key, iv);
    }

    final entries = <KdbxEntry>[];
    final entryRegex = RegExp(r'<Entry>([\s\S]*?)<\/Entry>');
    final kvRegex = RegExp(r'<String>\s*<Key>([^<]+)<\/Key>\s*<Value([^>]*)>([\s\S]*?)<\/Value>\s*<\/String>');

    for (final m in entryRegex.allMatches(xmlText)) {
      final block = m.group(1) ?? '';
      // Skip History sub-blocks when collecting top-level fields
      final cleanBlock = block.replaceAll(RegExp(r'<History>[\s\S]*?<\/History>'), '');
      final fields = <String, String>{};
      for (final kv in kvRegex.allMatches(cleanBlock)) {
        final key = kv.group(1) ?? '';
        final attrs = kv.group(2) ?? '';
        var val = kv.group(3) ?? '';
        if (attrs.contains('Protected="True"') && salsa != null && val.isNotEmpty) {
          try {
            final enc = base64Decode(val.trim());
            val = utf8.decode(salsa.xorBytes(enc), allowMalformed: true);
          } catch (_) {}
        }
        fields[key] = _unescapeXml(val);
      }
      if ((fields['Title'] ?? '').isNotEmpty || (fields['UserName'] ?? '').isNotEmpty) {
        entries.add(KdbxEntry(
          title: fields['Title'] ?? 'KeePass Entry',
          username: fields['UserName'] ?? '',
          password: fields['Password'] ?? '',
          url: fields['URL'] ?? '',
          notes: fields['Notes'] ?? '',
        ));
      }
    }
    return entries;
  }

  static String _unescapeXml(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
  }
}

/// FIPS-197 AES-256 ECB/CBC implementation for KDBX key transformation & decryption.
class _Aes256 {
  static const _sbox = <int>[
    0x63, 0x7c, 0x77, 0x7b, 0xf2, 0x6b, 0x6f, 0xc5, 0x30, 0x01, 0x67, 0x2b, 0xfe, 0xd7, 0xab, 0x76,
    0xca, 0x82, 0xc9, 0x7d, 0xfa, 0x59, 0x47, 0xf0, 0xad, 0xd4, 0xa2, 0xaf, 0x9c, 0xa4, 0x72, 0xc0,
    0xb7, 0xfd, 0x93, 0x26, 0x36, 0x3f, 0xf7, 0xcc, 0x34, 0xa5, 0xe5, 0xf1, 0x71, 0xd8, 0x31, 0x15,
    0x04, 0xc7, 0x23, 0xc3, 0x18, 0x96, 0x05, 0x9a, 0x07, 0x12, 0x80, 0xe2, 0xeb, 0x27, 0xb2, 0x75,
    0x09, 0x83, 0x2c, 0x1a, 0x1b, 0x6e, 0x5a, 0xa0, 0x52, 0x3b, 0xd6, 0xb3, 0x29, 0xe3, 0x2f, 0x84,
    0x53, 0xd1, 0x00, 0xed, 0x20, 0xfc, 0xb1, 0x5b, 0x6a, 0xcb, 0xbe, 0x39, 0x4a, 0x4c, 0x58, 0xcf,
    0xd0, 0xef, 0xaa, 0xfb, 0x43, 0x4d, 0x33, 0x85, 0x45, 0xf9, 0x02, 0x7f, 0x50, 0x3c, 0x9f, 0xa8,
    0x51, 0xa3, 0x40, 0x8f, 0x92, 0x9d, 0x38, 0xf5, 0xbc, 0xb6, 0xda, 0x21, 0x10, 0xff, 0xf3, 0xd2,
    0xcd, 0x0c, 0x13, 0xec, 0x5f, 0x97, 0x44, 0x17, 0xc4, 0xa7, 0x7e, 0x3d, 0x64, 0x5d, 0x19, 0x73,
    0x60, 0x81, 0x4f, 0xdc, 0x22, 0x2a, 0x90, 0x88, 0x46, 0xee, 0xb8, 0x14, 0xde, 0x5e, 0x0b, 0xdb,
    0xe0, 0x32, 0x3a, 0x0a, 0x49, 0x06, 0x24, 0x5c, 0xc2, 0xd3, 0xac, 0x62, 0x91, 0x95, 0xe4, 0x79,
    0xe7, 0xc8, 0x37, 0x6d, 0x8d, 0xd5, 0x4e, 0xa9, 0x6c, 0x56, 0xf4, 0xea, 0x65, 0x7a, 0xae, 0x08,
    0xba, 0x78, 0x25, 0x2e, 0x1c, 0xa6, 0xb4, 0xc6, 0xe8, 0xdd, 0x74, 0x1f, 0x4b, 0xbd, 0x8b, 0x8a,
    0x70, 0x3e, 0xb5, 0x66, 0x48, 0x03, 0xf6, 0x0e, 0x61, 0x35, 0x57, 0xb9, 0x86, 0xc1, 0x1d, 0x9e,
    0xe1, 0xf8, 0x98, 0x11, 0x69, 0xd9, 0x8e, 0x94, 0x9b, 0x1e, 0x87, 0xe9, 0xce, 0x55, 0x28, 0xdf,
    0x8c, 0xa1, 0x89, 0x0d, 0xbf, 0xe6, 0x42, 0x68, 0x41, 0x99, 0x2d, 0x0f, 0xb0, 0x54, 0xbb, 0x16,
  ];

  static const _invSbox = <int>[
    0x52, 0x09, 0x6a, 0xd5, 0x30, 0x36, 0xa5, 0x38, 0xbf, 0x40, 0xa3, 0x9e, 0x81, 0xf3, 0xd7, 0xfb,
    0x7c, 0xe3, 0x39, 0x82, 0x9b, 0x2f, 0xff, 0x87, 0x34, 0x8e, 0x43, 0x44, 0xc4, 0xde, 0xe9, 0xcb,
    0x54, 0x7b, 0x94, 0x32, 0xa6, 0xc2, 0x23, 0x3d, 0xee, 0x4c, 0x95, 0x0b, 0x42, 0xfa, 0xc3, 0x4e,
    0x08, 0x2e, 0xa1, 0x66, 0x28, 0xd9, 0x24, 0xb2, 0x76, 0x5b, 0xa2, 0x49, 0x6d, 0x8b, 0xd1, 0x25,
    0x72, 0xf8, 0xf6, 0x64, 0x86, 0x68, 0x98, 0x16, 0xd4, 0xa4, 0x5c, 0xcc, 0x5d, 0x65, 0xb6, 0x92,
    0x6c, 0x70, 0x48, 0x50, 0xfd, 0xed, 0xb9, 0xda, 0x5e, 0x15, 0x46, 0x57, 0xa7, 0x8d, 0x9d, 0x84,
    0x90, 0xd8, 0xab, 0x00, 0x8c, 0xbc, 0xd3, 0x0a, 0xf7, 0xe4, 0x58, 0x05, 0xb8, 0xb3, 0x45, 0x06,
    0xd0, 0x2c, 0x1e, 0x8f, 0xca, 0x3f, 0x0f, 0x02, 0xc1, 0xaf, 0xbd, 0x03, 0x01, 0x13, 0x8a, 0x6b,
    0x3a, 0x91, 0x11, 0x41, 0x4f, 0x67, 0xdc, 0xea, 0x97, 0xf2, 0xcf, 0xce, 0xf0, 0xb4, 0xe6, 0x73,
    0x96, 0xac, 0x74, 0x22, 0xe7, 0xad, 0x35, 0x85, 0xe2, 0xf9, 0x37, 0xe8, 0x1c, 0x75, 0xdf, 0x6e,
    0x47, 0xf1, 0x1a, 0x71, 0x1d, 0x29, 0xc5, 0x89, 0x6f, 0xb7, 0x62, 0x0e, 0xaa, 0x18, 0xbe, 0x1b,
    0xfc, 0x56, 0x3e, 0x4b, 0xc6, 0xd2, 0x79, 0x20, 0x9a, 0xdb, 0xc0, 0xfe, 0x78, 0xcd, 0x5a, 0xf4,
    0x1f, 0xdd, 0xa8, 0x33, 0x88, 0x07, 0xc7, 0x31, 0xb1, 0x12, 0x10, 0x59, 0x27, 0x80, 0xec, 0x5f,
    0x60, 0x51, 0x7f, 0xa9, 0x19, 0xb5, 0x4a, 0x0d, 0x2d, 0xe5, 0x7a, 0x9f, 0x93, 0xc9, 0x9c, 0xef,
    0xa0, 0xe0, 0x3b, 0x4d, 0xae, 0x2a, 0xf5, 0xb0, 0xc8, 0xeb, 0xbb, 0x3c, 0x83, 0x53, 0x99, 0x61,
    0x17, 0x2b, 0x04, 0x7e, 0xba, 0x77, 0xd6, 0x26, 0xe1, 0x69, 0x14, 0x63, 0x55, 0x21, 0x0c, 0x7d,
  ];

  static const _rcon = <int>[0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36];

  static Uint8List _expandKey(Uint8List key) {
    final w = Uint8List(240);
    w.setRange(0, 32, key);
    int bytesGenerated = 32;
    int rconIter = 0;
    final temp = Uint8List(4);
    while (bytesGenerated < 240) {
      temp.setRange(0, 4, w.sublist(bytesGenerated - 4, bytesGenerated));
      if (bytesGenerated % 32 == 0) {
        final t = temp[0];
        temp[0] = _sbox[temp[1]] ^ _rcon[rconIter++];
        temp[1] = _sbox[temp[2]];
        temp[2] = _sbox[temp[3]];
        temp[3] = _sbox[t];
      } else if (bytesGenerated % 32 == 16) {
        for (var i = 0; i < 4; i++) {
          temp[i] = _sbox[temp[i]];
        }
      }
      for (var i = 0; i < 4; i++) {
        w[bytesGenerated] = w[bytesGenerated - 32] ^ temp[i];
        bytesGenerated++;
      }
    }
    return w;
  }

  static int _xtime(int a) => ((a << 1) ^ ((a & 0x80) != 0 ? 0x1b : 0)) & 0xFF;

  static int _mul(int a, int b) {
    int p = 0;
    for (var i = 0; i < 8; i++) {
      if ((b & 1) != 0) p ^= a;
      a = _xtime(a);
      b >>= 1;
    }
    return p;
  }

  static void _encryptBlock(Uint8List state, Uint8List roundKeys) {
    for (var i = 0; i < 16; i++) {
      state[i] ^= roundKeys[i];
    }
    for (var round = 1; round <= 14; round++) {
      for (var i = 0; i < 16; i++) {
        state[i] = _sbox[state[i]];
      }
      // ShiftRows
      var t = state[1]; state[1] = state[5]; state[5] = state[9]; state[9] = state[13]; state[13] = t;
      t = state[2]; state[2] = state[10]; state[10] = t; t = state[6]; state[6] = state[14]; state[14] = t;
      t = state[15]; state[15] = state[11]; state[11] = state[7]; state[7] = state[3]; state[3] = t;
      if (round < 14) {
        for (var c = 0; c < 4; c++) {
          final i = c * 4;
          final a0 = state[i], a1 = state[i + 1], a2 = state[i + 2], a3 = state[i + 3];
          state[i] = _mul(a0, 2) ^ _mul(a1, 3) ^ a2 ^ a3;
          state[i + 1] = a0 ^ _mul(a1, 2) ^ _mul(a2, 3) ^ a3;
          state[i + 2] = a0 ^ a1 ^ _mul(a2, 2) ^ _mul(a3, 3);
          state[i + 3] = _mul(a0, 3) ^ a1 ^ a2 ^ _mul(a3, 2);
        }
      }
      final rkOff = round * 16;
      for (var i = 0; i < 16; i++) {
        state[i] ^= roundKeys[rkOff + i];
      }
    }
  }

  static void _decryptBlock(Uint8List state, Uint8List roundKeys) {
    for (var i = 0; i < 16; i++) {
      state[i] ^= roundKeys[14 * 16 + i];
    }
    for (var round = 13; round >= 0; round--) {
      // InvShiftRows
      var t = state[13]; state[13] = state[9]; state[9] = state[5]; state[5] = state[1]; state[1] = t;
      t = state[2]; state[2] = state[10]; state[10] = t; t = state[6]; state[6] = state[14]; state[14] = t;
      t = state[3]; state[3] = state[7]; state[7] = state[11]; state[11] = state[15]; state[15] = t;
      for (var i = 0; i < 16; i++) {
        state[i] = _invSbox[state[i]];
      }
      final rkOff = round * 16;
      for (var i = 0; i < 16; i++) {
        state[i] ^= roundKeys[rkOff + i];
      }
      if (round > 0) {
        for (var c = 0; c < 4; c++) {
          final i = c * 4;
          final a0 = state[i], a1 = state[i + 1], a2 = state[i + 2], a3 = state[i + 3];
          state[i] = _mul(a0, 0x0e) ^ _mul(a1, 0x0b) ^ _mul(a2, 0x0d) ^ _mul(a3, 0x09);
          state[i + 1] = _mul(a0, 0x09) ^ _mul(a1, 0x0e) ^ _mul(a2, 0x0b) ^ _mul(a3, 0x0d);
          state[i + 2] = _mul(a0, 0x0d) ^ _mul(a1, 0x09) ^ _mul(a2, 0x0e) ^ _mul(a3, 0x0b);
          state[i + 3] = _mul(a0, 0x0b) ^ _mul(a1, 0x0d) ^ _mul(a2, 0x09) ^ _mul(a3, 0x0e);
        }
      }
    }
  }

  static Uint8List transformKey(Uint8List key32, Uint8List seed32, int rounds) {
    final rk = _expandKey(seed32);
    final left = Uint8List.fromList(key32.sublist(0, 16));
    final right = Uint8List.fromList(key32.sublist(16, 32));
    for (var r = 0; r < rounds; r++) {
      _encryptBlock(left, rk);
      _encryptBlock(right, rk);
    }
    return Uint8List.fromList([...left, ...right]);
  }

  static Uint8List decryptCbc(Uint8List cipher, Uint8List key32, Uint8List iv16) {
    if (cipher.isEmpty || cipher.length % 16 != 0) return Uint8List(0);
    final rk = _expandKey(key32);
    final out = Uint8List(cipher.length);
    var prev = Uint8List.fromList(iv16);
    for (var off = 0; off < cipher.length; off += 16) {
      final block = Uint8List.fromList(cipher.sublist(off, off + 16));
      final nextPrev = Uint8List.fromList(block);
      _decryptBlock(block, rk);
      for (var i = 0; i < 16; i++) {
        out[off + i] = block[i] ^ prev[i];
      }
      prev = nextPrev;
    }
    // Strip PKCS7 padding if valid
    final pad = out.last;
    if (pad >= 1 && pad <= 16 && out.length >= pad) {
      bool validPad = true;
      for (var i = out.length - pad; i < out.length; i++) {
        if (out[i] != pad) {
          validPad = false;
          break;
        }
      }
      if (validPad) return Uint8List.sublistView(out, 0, out.length - pad);
    }
    return out;
  }
}

class _Salsa20 {
  final Uint32List _state = Uint32List(16);
  final Uint8List _keystream = Uint8List(64);
  int _ksPos = 64;

  _Salsa20(Uint8List key32, Uint8List iv8) {
    final k = ByteData.sublistView(key32);
    final iv = ByteData.sublistView(iv8);
    _state[0] = 0x61707865;
    _state[1] = k.getUint32(0, Endian.little);
    _state[2] = k.getUint32(4, Endian.little);
    _state[3] = k.getUint32(8, Endian.little);
    _state[4] = k.getUint32(12, Endian.little);
    _state[5] = 0x3320646e;
    _state[6] = iv.getUint32(0, Endian.little);
    _state[7] = iv.getUint32(4, Endian.little);
    _state[8] = 0;
    _state[9] = 0;
    _state[10] = 0x79622d32;
    _state[11] = k.getUint32(16, Endian.little);
    _state[12] = k.getUint32(20, Endian.little);
    _state[13] = k.getUint32(24, Endian.little);
    _state[14] = k.getUint32(28, Endian.little);
    _state[15] = 0x6b206574;
  }

  static int _rotl(int v, int n) => ((v << n) | ((v & 0xFFFFFFFF) >> (32 - n))) & 0xFFFFFFFF;

  void _nextBlock() {
    final x = Uint32List.fromList(_state);
    for (var i = 0; i < 10; i++) {
      x[4] ^= _rotl((x[0] + x[12]) & 0xFFFFFFFF, 7);
      x[8] ^= _rotl((x[4] + x[0]) & 0xFFFFFFFF, 9);
      x[12] ^= _rotl((x[8] + x[4]) & 0xFFFFFFFF, 13);
      x[0] ^= _rotl((x[12] + x[8]) & 0xFFFFFFFF, 18);
      x[9] ^= _rotl((x[5] + x[1]) & 0xFFFFFFFF, 7);
      x[13] ^= _rotl((x[9] + x[5]) & 0xFFFFFFFF, 9);
      x[1] ^= _rotl((x[13] + x[9]) & 0xFFFFFFFF, 13);
      x[5] ^= _rotl((x[1] + x[13]) & 0xFFFFFFFF, 18);
      x[14] ^= _rotl((x[10] + x[6]) & 0xFFFFFFFF, 7);
      x[2] ^= _rotl((x[14] + x[10]) & 0xFFFFFFFF, 9);
      x[6] ^= _rotl((x[2] + x[14]) & 0xFFFFFFFF, 13);
      x[10] ^= _rotl((x[6] + x[2]) & 0xFFFFFFFF, 18);
      x[3] ^= _rotl((x[15] + x[11]) & 0xFFFFFFFF, 7);
      x[7] ^= _rotl((x[3] + x[15]) & 0xFFFFFFFF, 9);
      x[11] ^= _rotl((x[7] + x[3]) & 0xFFFFFFFF, 13);
      x[15] ^= _rotl((x[11] + x[7]) & 0xFFFFFFFF, 18);

      x[1] ^= _rotl((x[0] + x[3]) & 0xFFFFFFFF, 7);
      x[2] ^= _rotl((x[1] + x[0]) & 0xFFFFFFFF, 9);
      x[3] ^= _rotl((x[2] + x[1]) & 0xFFFFFFFF, 13);
      x[0] ^= _rotl((x[3] + x[2]) & 0xFFFFFFFF, 18);
      x[6] ^= _rotl((x[5] + x[4]) & 0xFFFFFFFF, 7);
      x[7] ^= _rotl((x[6] + x[5]) & 0xFFFFFFFF, 9);
      x[4] ^= _rotl((x[7] + x[6]) & 0xFFFFFFFF, 13);
      x[5] ^= _rotl((x[4] + x[7]) & 0xFFFFFFFF, 18);
      x[11] ^= _rotl((x[10] + x[9]) & 0xFFFFFFFF, 7);
      x[8] ^= _rotl((x[11] + x[10]) & 0xFFFFFFFF, 9);
      x[9] ^= _rotl((x[8] + x[11]) & 0xFFFFFFFF, 13);
      x[10] ^= _rotl((x[9] + x[8]) & 0xFFFFFFFF, 18);
      x[12] ^= _rotl((x[15] + x[14]) & 0xFFFFFFFF, 7);
      x[13] ^= _rotl((x[12] + x[15]) & 0xFFFFFFFF, 9);
      x[14] ^= _rotl((x[13] + x[12]) & 0xFFFFFFFF, 13);
      x[15] ^= _rotl((x[14] + x[13]) & 0xFFFFFFFF, 18);
    }
    final bd = ByteData.sublistView(_keystream);
    for (var i = 0; i < 16; i++) {
      bd.setUint32(i * 4, (x[i] + _state[i]) & 0xFFFFFFFF, Endian.little);
    }
    _state[8] = (_state[8] + 1) & 0xFFFFFFFF;
    if (_state[8] == 0) _state[9] = (_state[9] + 1) & 0xFFFFFFFF;
    _ksPos = 0;
  }

  Uint8List xorBytes(List<int> input) {
    final out = Uint8List(input.length);
    for (var i = 0; i < input.length; i++) {
      if (_ksPos >= 64) _nextBlock();
      out[i] = input[i] ^ _keystream[_ksPos++];
    }
    return out;
  }
}
