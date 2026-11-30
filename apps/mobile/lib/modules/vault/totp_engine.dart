import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Real RFC 6238 / RFC 4226 TOTP generator for 2FAuth integration.
class TotpEngine {
  static const _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static Uint8List decodeBase32(String input) {
    final cleaned = input.toUpperCase().replaceAll(RegExp(r'[^A-Z2-7]'), '');
    final bytes = <int>[];
    var buffer = 0;
    var bitsLeft = 0;

    for (var i = 0; i < cleaned.length; i++) {
      final val = _base32Alphabet.indexOf(cleaned[i]);
      if (val < 0) continue;
      buffer = (buffer << 5) | val;
      bitsLeft += 5;
      if (bitsLeft >= 8) {
        bytes.add((buffer >> (bitsLeft - 8)) & 0xFF);
        bitsLeft -= 8;
      }
    }
    return Uint8List.fromList(bytes);
  }

  static String generateCode({
    required String secretBase32,
    int digits = 6,
    int period = 30,
    String algorithm = 'SHA1',
    DateTime? now,
  }) {
    final key = decodeBase32(secretBase32);
    if (key.isEmpty) return '------';

    final epochSeconds = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    final counter = epochSeconds ~/ period;

    final counterBytes = Uint8List(8);
    var c = counter;
    for (var i = 7; i >= 0; i--) {
      counterBytes[i] = c & 0xFF;
      c >>= 8;
    }

    final hashAlgo = switch (algorithm.toUpperCase()) {
      'SHA256' => sha256,
      'SHA512' => sha512,
      _ => sha1,
    };

    final hmac = Hmac(hashAlgo, key);
    final digest = hmac.convert(counterBytes).bytes;

    final offset = digest.last & 0x0F;
    final binary = ((digest[offset] & 0x7F) << 24) |
        ((digest[offset + 1] & 0xFF) << 16) |
        ((digest[offset + 2] & 0xFF) << 8) |
        (digest[offset + 3] & 0xFF);

    var mod = 1;
    for (var i = 0; i < digits; i++) {
      mod *= 10;
    }
    return (binary % mod).toString().padLeft(digits, '0');
  }

  static int remainingSeconds({int period = 30, DateTime? now}) {
    final epochSeconds = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    return period - (epochSeconds % period);
  }
}
