/// 密碼加密備份（AES-256-GCM + PBKDF2-HMAC-SHA256，與 PWA mobile/backup_crypto.js 互通）。
/// 純 Dart 實作（FIPS 180-4 / RFC 2104 / RFC 8018 / FIPS 197 / NIST SP 800-38D），零外部套件依賴。
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

class BackupCryptoException extends FormatException {
  const BackupCryptoException(super.message, {required this.kind});
  final String kind; // invalidPassword | corrupted | unsupported | wrongPassword
}

class BackupCrypto {
  static const format = 'tw.dageng.ziwei.backup.encrypted';
  static const schema = 1;
  static const kdf = 'PBKDF2-SHA256';
  static const cipher = 'AES-256-GCM';
  static const defaultIterations = 300000;
  static const minIterations = 10000;
  static const maxIterations = 1000000;
  static const minPasswordLength = 8;
  static const maxBytes = 20 * 1024 * 1024;
  static final Uint8List _aad =
      Uint8List.fromList(utf8.encode('$format:$schema'));

  static bool isEncrypted(String text) {
    final trimmed = text.replaceFirst('\uFEFF', '').trimLeft();
    if (!trimmed.startsWith('{') || !trimmed.contains(format)) return false;
    try {
      final raw = jsonDecode(trimmed);
      return raw is Map && raw['format'] == format;
    } catch (_) {
      return false;
    }
  }

  static String encryptBackup(
    String plaintext,
    String password, {
    int iterations = defaultIterations,
    Uint8List? salt,
    Uint8List? iv,
    DateTime? now,
  }) {
    if (password.length < minPasswordLength) {
      throw const BackupCryptoException('請輸入至少 $minPasswordLength 個字元的備份密碼',
          kind: 'invalidPassword');
    }
    if (iterations < minIterations || iterations > maxIterations) {
      throw const BackupCryptoException('加密迭代次數超出允許範圍', kind: 'unsupported');
    }
    final plainBytes = Uint8List.fromList(utf8.encode(plaintext));
    if (plainBytes.length > maxBytes) {
      throw const BackupCryptoException('備份超過 20 MB', kind: 'corrupted');
    }
    final actualSalt = salt ?? _randomBytes(16);
    final actualIv = iv ?? _randomBytes(12);
    if (actualSalt.length != 16 || actualIv.length != 12) {
      throw const BackupCryptoException('加密參數長度不正確', kind: 'corrupted');
    }
    final key = pbkdf2HmacSha256(
        Uint8List.fromList(utf8.encode(password)), actualSalt, iterations, 32);
    final sealed = aes256GcmEncrypt(key, actualIv, plainBytes, _aad);
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'schema': schema,
      'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'kdf': kdf,
      'iterations': iterations,
      'cipher': cipher,
      'salt': base64Encode(actualSalt),
      'iv': base64Encode(actualIv),
      'ciphertext': base64Encode(sealed.ciphertext),
      'tag': base64Encode(sealed.tag),
    });
  }

  static String decryptBackup(String encryptedJson, String password) {
    if (utf8.encode(encryptedJson).length > maxBytes * 2) {
      throw const BackupCryptoException('備份超過 20 MB', kind: 'corrupted');
    }
    if (password.isEmpty) {
      throw const BackupCryptoException('請輸入備份密碼', kind: 'invalidPassword');
    }
    final Object? raw;
    try {
      raw = jsonDecode(encryptedJson.replaceFirst('\uFEFF', ''));
    } catch (_) {
      throw const BackupCryptoException('加密備份不是有效的 JSON 或檔案已損毀',
          kind: 'corrupted');
    }
    if (raw is! Map || raw['format'] != format) {
      throw const BackupCryptoException('不是有效的加密備份格式', kind: 'corrupted');
    }
    if (raw['schema'] != schema ||
        raw['kdf'] != kdf ||
        raw['cipher'] != cipher) {
      throw const BackupCryptoException('不支援的加密備份版本或演算法', kind: 'unsupported');
    }
    final iterations = raw['iterations'];
    if (iterations is! int ||
        iterations < minIterations ||
        iterations > maxIterations) {
      throw const BackupCryptoException('加密備份參數不正確或不受支援', kind: 'unsupported');
    }
    final Uint8List salt, iv, ciphertext, tag;
    try {
      if (raw['salt'] is! String ||
          raw['iv'] is! String ||
          raw['ciphertext'] is! String ||
          raw['tag'] is! String) {
        throw const FormatException();
      }
      salt = base64Decode(raw['salt'] as String);
      iv = base64Decode(raw['iv'] as String);
      ciphertext = base64Decode(raw['ciphertext'] as String);
      tag = base64Decode(raw['tag'] as String);
    } catch (_) {
      throw const BackupCryptoException('加密備份欄位損毀或不完整', kind: 'corrupted');
    }
    if (salt.length < 8 ||
        salt.length > 64 ||
        iv.length != 12 ||
        tag.length != 16 ||
        ciphertext.length > maxBytes) {
      throw const BackupCryptoException('加密備份欄位損毀或不完整', kind: 'corrupted');
    }
    final key = pbkdf2HmacSha256(
        Uint8List.fromList(utf8.encode(password)), salt, iterations, 32);
    final plainBytes = aes256GcmDecrypt(key, iv, ciphertext, tag, _aad);
    if (plainBytes == null) {
      throw const BackupCryptoException('密碼不正確或備份檔已損毀', kind: 'wrongPassword');
    }
    try {
      return utf8.decode(plainBytes);
    } catch (_) {
      throw const BackupCryptoException('解密後的備份內容已損毀', kind: 'corrupted');
    }
  }

  static Future<String> encryptBackupAsync(String plaintext, String password,
          {int iterations = defaultIterations}) =>
      Isolate.run(
          () => encryptBackup(plaintext, password, iterations: iterations));

  static Future<String> decryptBackupAsync(
          String encryptedJson, String password) =>
      Isolate.run(() => decryptBackup(encryptedJson, password));

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    final out = Uint8List(length);
    for (var i = 0; i < length; i++) {
      out[i] = rng.nextInt(256);
    }
    return out;
  }

  // ============================================================== SHA-256
  static const List<int> _shaK = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static const List<int> _shaInit = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];

  static int _rotr(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xffffffff;

  static void _sha256Compress(
      Uint32List state, Uint8List block, int offset, Uint32List w) {
    for (var i = 0; i < 16; i++) {
      final j = offset + (i << 2);
      w[i] = (block[j] << 24) |
          (block[j + 1] << 16) |
          (block[j + 2] << 8) |
          block[j + 3];
    }
    for (var i = 16; i < 64; i++) {
      final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = state[0], b = state[1], c = state[2], d = state[3];
    var e = state[4], f = state[5], g = state[6], h = state[7];
    for (var i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (h + s1 + ch + _shaK[i] + w[i]) & 0xffffffff;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    state[0] = (state[0] + a) & 0xffffffff;
    state[1] = (state[1] + b) & 0xffffffff;
    state[2] = (state[2] + c) & 0xffffffff;
    state[3] = (state[3] + d) & 0xffffffff;
    state[4] = (state[4] + e) & 0xffffffff;
    state[5] = (state[5] + f) & 0xffffffff;
    state[6] = (state[6] + g) & 0xffffffff;
    state[7] = (state[7] + h) & 0xffffffff;
  }

  static Uint8List sha256(Uint8List data) {
    final state = Uint32List.fromList(_shaInit);
    final w = Uint32List(64);
    final len = data.length;
    final padLen = ((len + 9 + 63) ~/ 64) * 64;
    final buf = Uint8List(padLen);
    buf.setRange(0, len, data);
    buf[len] = 0x80;
    final bits = len * 8;
    buf[padLen - 8] = (bits ~/ 0x100000000000000) & 0xff;
    buf[padLen - 7] = (bits ~/ 0x1000000000000) & 0xff;
    buf[padLen - 6] = (bits ~/ 0x10000000000) & 0xff;
    buf[padLen - 5] = (bits ~/ 0x100000000) & 0xff;
    buf[padLen - 4] = (bits >>> 24) & 0xff;
    buf[padLen - 3] = (bits >>> 16) & 0xff;
    buf[padLen - 2] = (bits >>> 8) & 0xff;
    buf[padLen - 1] = bits & 0xff;
    for (var o = 0; o < padLen; o += 64) {
      _sha256Compress(state, buf, o, w);
    }
    final out = Uint8List(32);
    for (var i = 0; i < 8; i++) {
      final v = state[i];
      out[i * 4] = (v >>> 24) & 0xff;
      out[i * 4 + 1] = (v >>> 16) & 0xff;
      out[i * 4 + 2] = (v >>> 8) & 0xff;
      out[i * 4 + 3] = v & 0xff;
    }
    return out;
  }

  static Uint8List pbkdf2HmacSha256(
      Uint8List password, Uint8List salt, int iterations, int keyLen) {
    final keyBlock = Uint8List(64);
    if (password.length > 64) {
      keyBlock.setRange(0, 32, sha256(password));
    } else {
      keyBlock.setRange(0, password.length, password);
    }
    final ipad = Uint8List(64);
    final opad = Uint8List(64);
    for (var i = 0; i < 64; i++) {
      ipad[i] = keyBlock[i] ^ 0x36;
      opad[i] = keyBlock[i] ^ 0x5c;
    }
    final w = Uint32List(64);
    final iState0 = Uint32List.fromList(_shaInit);
    final oState0 = Uint32List.fromList(_shaInit);
    _sha256Compress(iState0, ipad, 0, w);
    _sha256Compress(oState0, opad, 0, w);

    final state = Uint32List(8);
    // Single-block padded buffers for 32-byte messages (total 64 + 32 = 96 bytes = 768 bits)
    final msgBlock = Uint8List(64);
    msgBlock[32] = 0x80;
    msgBlock[62] = 0x03; // 768 = 0x300
    msgBlock[63] = 0x00;

    void writeStateTo(Uint32List s, Uint8List dst) {
      for (var i = 0; i < 8; i++) {
        final v = s[i];
        dst[i * 4] = (v >>> 24) & 0xff;
        dst[i * 4 + 1] = (v >>> 16) & 0xff;
        dst[i * 4 + 2] = (v >>> 8) & 0xff;
        dst[i * 4 + 3] = v & 0xff;
      }
    }

    // HMAC of arbitrary-length message (for U1 = HMAC(P, salt || INT(i)))
    void hmacFull(Uint8List msg, Uint8List out) {
      for (var j = 0; j < 8; j++) {
        state[j] = iState0[j];
      }
      final mLen = msg.length;
      final padLen = ((mLen + 9 + 63) ~/ 64) * 64;
      final buf = Uint8List(padLen);
      buf.setRange(0, mLen, msg);
      buf[mLen] = 0x80;
      final totalBits = (64 + mLen) * 8;
      buf[padLen - 4] = (totalBits >>> 24) & 0xff;
      buf[padLen - 3] = (totalBits >>> 16) & 0xff;
      buf[padLen - 2] = (totalBits >>> 8) & 0xff;
      buf[padLen - 1] = totalBits & 0xff;
      for (var o = 0; o < padLen; o += 64) {
        _sha256Compress(state, buf, o, w);
      }
      writeStateTo(state, msgBlock);
      for (var j = 0; j < 8; j++) {
        state[j] = oState0[j];
      }
      _sha256Compress(state, msgBlock, 0, w);
      writeStateTo(state, out);
    }

    // Fast HMAC of 32-byte U_j
    void hmac32(Uint8List u) {
      msgBlock.setRange(0, 32, u);
      for (var j = 0; j < 8; j++) {
        state[j] = iState0[j];
      }
      _sha256Compress(state, msgBlock, 0, w);
      writeStateTo(state, msgBlock);
      for (var j = 0; j < 8; j++) {
        state[j] = oState0[j];
      }
      _sha256Compress(state, msgBlock, 0, w);
      writeStateTo(state, u);
    }

    final blocks = (keyLen + 31) ~/ 32;
    final derived = Uint8List(blocks * 32);
    final saltBlock = Uint8List(salt.length + 4);
    saltBlock.setRange(0, salt.length, salt);
    final u = Uint8List(32);
    final t = Uint8List(32);
    for (var b = 1; b <= blocks; b++) {
      saltBlock[salt.length] = (b >>> 24) & 0xff;
      saltBlock[salt.length + 1] = (b >>> 16) & 0xff;
      saltBlock[salt.length + 2] = (b >>> 8) & 0xff;
      saltBlock[salt.length + 3] = b & 0xff;
      hmacFull(saltBlock, u);
      t.setRange(0, 32, u);
      for (var iter = 1; iter < iterations; iter++) {
        hmac32(u);
        for (var k = 0; k < 32; k++) {
          t[k] ^= u[k];
        }
      }
      derived.setRange((b - 1) * 32, b * 32, t);
    }
    return Uint8List.sublistView(derived, 0, keyLen);
  }

  // ============================================================== AES-256-GCM
  static const List<int> _sbox = [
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

  static const List<int> _rcon = [
    0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40,
  ];

  static int _xtime(int a) => ((a << 1) ^ ((a & 0x80) != 0 ? 0x1b : 0)) & 0xff;

  static Uint8List _aes256ExpandKey(Uint8List key) {
    final rk = Uint8List(240); // 15 round keys * 16 bytes
    rk.setRange(0, 32, key);
    var rconIdx = 1;
    var i = 32;
    while (i < 240) {
      var t0 = rk[i - 4], t1 = rk[i - 3], t2 = rk[i - 2], t3 = rk[i - 1];
      if (i % 32 == 0) {
        final tmp = t0;
        t0 = _sbox[t1] ^ _rcon[rconIdx++];
        t1 = _sbox[t2];
        t2 = _sbox[t3];
        t3 = _sbox[tmp];
      } else if (i % 32 == 16) {
        t0 = _sbox[t0];
        t1 = _sbox[t1];
        t2 = _sbox[t2];
        t3 = _sbox[t3];
      }
      rk[i] = rk[i - 32] ^ t0;
      rk[i + 1] = rk[i - 31] ^ t1;
      rk[i + 2] = rk[i - 30] ^ t2;
      rk[i + 3] = rk[i - 29] ^ t3;
      i += 4;
    }
    return rk;
  }

  static void _aes256EncryptBlock(
      Uint8List rk, Uint8List input, Uint8List out) {
    final s = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      s[i] = input[i] ^ rk[i];
    }
    for (var round = 1; round <= 14; round++) {
      // SubBytes + ShiftRows
      final b0 = _sbox[s[0]], b1 = _sbox[s[5]], b2 = _sbox[s[10]], b3 = _sbox[s[15]];
      final b4 = _sbox[s[4]], b5 = _sbox[s[9]], b6 = _sbox[s[14]], b7 = _sbox[s[3]];
      final b8 = _sbox[s[8]], b9 = _sbox[s[13]], b10 = _sbox[s[2]], b11 = _sbox[s[7]];
      final b12 = _sbox[s[12]], b13 = _sbox[s[1]], b14 = _sbox[s[6]], b15 = _sbox[s[11]];
      final rOff = round * 16;
      if (round < 14) {
        void mixCol(int c, int x0, int x1, int x2, int x3) {
          final t = x0 ^ x1 ^ x2 ^ x3;
          s[c] = (x0 ^ t ^ _xtime(x0 ^ x1)) ^ rk[rOff + c];
          s[c + 1] = (x1 ^ t ^ _xtime(x1 ^ x2)) ^ rk[rOff + c + 1];
          s[c + 2] = (x2 ^ t ^ _xtime(x2 ^ x3)) ^ rk[rOff + c + 2];
          s[c + 3] = (x3 ^ t ^ _xtime(x3 ^ x0)) ^ rk[rOff + c + 3];
        }

        mixCol(0, b0, b1, b2, b3);
        mixCol(4, b4, b5, b6, b7);
        mixCol(8, b8, b9, b10, b11);
        mixCol(12, b12, b13, b14, b15);
      } else {
        out[0] = b0 ^ rk[rOff];
        out[1] = b1 ^ rk[rOff + 1];
        out[2] = b2 ^ rk[rOff + 2];
        out[3] = b3 ^ rk[rOff + 3];
        out[4] = b4 ^ rk[rOff + 4];
        out[5] = b5 ^ rk[rOff + 5];
        out[6] = b6 ^ rk[rOff + 6];
        out[7] = b7 ^ rk[rOff + 7];
        out[8] = b8 ^ rk[rOff + 8];
        out[9] = b9 ^ rk[rOff + 9];
        out[10] = b10 ^ rk[rOff + 10];
        out[11] = b11 ^ rk[rOff + 11];
        out[12] = b12 ^ rk[rOff + 12];
        out[13] = b13 ^ rk[rOff + 13];
        out[14] = b14 ^ rk[rOff + 14];
        out[15] = b15 ^ rk[rOff + 15];
      }
    }
  }

  /// GF(2^128) multiplication per NIST SP 800-38D Algorithm 1 (x *= h in-place)
  static void _gfMul(Uint8List x, Uint8List h) {
    final z = Uint8List(16);
    final v = Uint8List.fromList(h);
    for (var i = 0; i < 128; i++) {
      if ((x[i >> 3] & (0x80 >> (i & 7))) != 0) {
        for (var j = 0; j < 16; j++) {
          z[j] ^= v[j];
        }
      }
      final lsb = (v[15] & 1) != 0;
      for (var j = 15; j > 0; j--) {
        v[j] = (v[j] >> 1) | ((v[j - 1] & 1) << 7);
      }
      v[0] = (v[0] >> 1) ^ (lsb ? 0xe1 : 0);
    }
    x.setRange(0, 16, z);
  }

  static Uint8List _ghash(Uint8List h, Uint8List aad, Uint8List cipher) {
    final y = Uint8List(16);
    void feed(Uint8List data) {
      for (var o = 0; o < data.length; o += 16) {
        final end = o + 16 < data.length ? o + 16 : data.length;
        for (var i = o; i < end; i++) {
          y[i - o] ^= data[i];
        }
        _gfMul(y, h);
      }
    }

    feed(aad);
    feed(cipher);
    final lenBlock = Uint8List(16);
    final aadBits = aad.length * 8;
    final cBits = cipher.length * 8;
    for (var i = 0; i < 8; i++) {
      lenBlock[7 - i] = (aadBits >>> (i * 8)) & 0xff;
      lenBlock[15 - i] = (cBits >>> (i * 8)) & 0xff;
    }
    for (var i = 0; i < 16; i++) {
      y[i] ^= lenBlock[i];
    }
    _gfMul(y, h);
    return y;
  }

  static void _inc32(Uint8List counter) {
    for (var i = 15; i >= 12; i--) {
      final v = (counter[i] + 1) & 0xff;
      counter[i] = v;
      if (v != 0) break;
    }
  }

  static ({Uint8List ciphertext, Uint8List tag}) aes256GcmEncrypt(
      Uint8List key, Uint8List iv, Uint8List plaintext, Uint8List aad) {
    assert(key.length == 32 && iv.length == 12);
    final rk = _aes256ExpandKey(key);
    final h = Uint8List(16);
    _aes256EncryptBlock(rk, Uint8List(16), h);

    final j0 = Uint8List(16);
    j0.setRange(0, 12, iv);
    j0[15] = 1;

    final counter = Uint8List.fromList(j0);
    final keystream = Uint8List(16);
    final ciphertext = Uint8List(plaintext.length);
    for (var o = 0; o < plaintext.length; o += 16) {
      _inc32(counter);
      _aes256EncryptBlock(rk, counter, keystream);
      final end = o + 16 < plaintext.length ? o + 16 : plaintext.length;
      for (var i = o; i < end; i++) {
        ciphertext[i] = plaintext[i] ^ keystream[i - o];
      }
    }

    final s = _ghash(h, aad, ciphertext);
    final tagMask = Uint8List(16);
    _aes256EncryptBlock(rk, j0, tagMask);
    final tag = Uint8List(16);
    for (var i = 0; i < 16; i++) {
      tag[i] = s[i] ^ tagMask[i];
    }
    return (ciphertext: ciphertext, tag: tag);
  }

  static Uint8List? aes256GcmDecrypt(Uint8List key, Uint8List iv,
      Uint8List ciphertext, Uint8List tag, Uint8List aad) {
    assert(key.length == 32 && iv.length == 12 && tag.length == 16);
    final rk = _aes256ExpandKey(key);
    final h = Uint8List(16);
    _aes256EncryptBlock(rk, Uint8List(16), h);

    final j0 = Uint8List(16);
    j0.setRange(0, 12, iv);
    j0[15] = 1;

    final s = _ghash(h, aad, ciphertext);
    final tagMask = Uint8List(16);
    _aes256EncryptBlock(rk, j0, tagMask);
    var diff = 0;
    for (var i = 0; i < 16; i++) {
      diff |= (s[i] ^ tagMask[i]) ^ tag[i];
    }
    if (diff != 0) return null;

    final counter = Uint8List.fromList(j0);
    final keystream = Uint8List(16);
    final plaintext = Uint8List(ciphertext.length);
    for (var o = 0; o < ciphertext.length; o += 16) {
      _inc32(counter);
      _aes256EncryptBlock(rk, counter, keystream);
      final end = o + 16 < ciphertext.length ? o + 16 : ciphertext.length;
      for (var i = o; i < end; i++) {
        plaintext[i] = ciphertext[i] ^ keystream[i - o];
      }
    }
    return plaintext;
  }
}
