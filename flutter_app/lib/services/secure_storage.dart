import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/security.dart';

/// UID-scoped, AES-GCM (256-bit) + PBKDF2 encrypted local storage with synchronous
/// in-memory mirror matching src/services/secureStorage.ts.
class SecureStorageService {
  SecureStorageService._();

  static final SecureStorageService instance = SecureStorageService._();

  static const String _deviceKeyStorage = 'smartfit_sec_device_seed_v1';
  static const String _storagePrefix = 'smartfit_sec_';

  static final AesGcm _aesGcm = AesGcm.with256bits();
  static final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 20000,
    bits: 256,
  );
  static final Sha256 _sha256 = Sha256();
  static const FlutterSecureStorage _keychain = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  String _activeScopeUid = 'anon';
  String? _cachedSeed;
  final Map<String, dynamic> _sessionMemoryCache = {};
  final Object _decryptSentinel = Object();

  String _getMemoryMapKey(String uid, String key) => '$uid::$key';

  String _generateRandomSeed() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64Encode(bytes);
  }

  Future<String> _getOrCreateDeviceSeed() async {
    if (_cachedSeed != null && _cachedSeed!.length >= 32) {
      return _cachedSeed!;
    }
    try {
      final existing = await _keychain.read(key: _deviceKeyStorage);
      if (existing != null && existing.length >= 32) {
        _cachedSeed = existing;
        return existing;
      }
      final seed = _generateRandomSeed();
      await _keychain.write(key: _deviceKeyStorage, value: seed);
      _cachedSeed = seed;
      return seed;
    } catch (_) {
      // Fallback via SharedPreferences if Keystore/Keychain unavailable in tests
      try {
        final prefs = await SharedPreferences.getInstance();
        final existing = prefs.getString(_deviceKeyStorage);
        if (existing != null && existing.length >= 32) {
          _cachedSeed = existing;
          return existing;
        }
        final seed = _generateRandomSeed();
        await prefs.setString(_deviceKeyStorage, seed);
        _cachedSeed = seed;
        return seed;
      } catch (_) {
        // Ephemeral cryptographically random per-session in-memory seed
        final ephemeralSeed = _generateRandomSeed();
        _cachedSeed = ephemeralSeed;
        return ephemeralSeed;
      }
    }
  }

  Future<String> _computeScopeDigest(String uid) async {
    try {
      final hash = await _sha256.hash(utf8.encode('smartfit-scope:$uid'));
      final prefixBytes = hash.bytes.take(10);
      return prefixBytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
    } catch (_) {
      final safe = uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      return safe.length > 24 ? safe.substring(0, 24) : safe;
    }
  }

  Future<SecretKey?> _deriveAesKey(String uid) async {
    try {
      final seed = await _getOrCreateDeviceSeed();
      return await _pbkdf2.deriveKeyFromPassword(
        password: '$seed:$uid',
        nonce: utf8.encode('smartfit_salt_$uid'),
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> _encryptPayload(String uid, dynamic value) async {
    try {
      final key = await _deriveAesKey(uid);
      if (key == null) return null;
      final plaintext = utf8.encode(jsonEncode(value));
      final secretBox = await _aesGcm.encrypt(plaintext, secretKey: key);
      return jsonEncode({
        'v': 1,
        'iv': base64Encode(secretBox.nonce),
        'ct': base64Encode(secretBox.cipherText),
        'mac': base64Encode(secretBox.mac.bytes),
      });
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _decryptPayload(
    String uid,
    String rawEnvelope,
    dynamic fallback,
  ) async {
    final parsed = safeJsonParse(rawEnvelope);
    if (parsed is! Map<String, dynamic>) return fallback;
    if (parsed['v'] != 1 ||
        parsed['iv'] is! String ||
        parsed['ct'] is! String ||
        parsed['mac'] is! String) {
      return fallback;
    }
    try {
      final key = await _deriveAesKey(uid);
      if (key == null) return fallback;
      final secretBox = SecretBox(
        base64Decode(parsed['ct'] as String),
        nonce: base64Decode(parsed['iv'] as String),
        mac: Mac(base64Decode(parsed['mac'] as String)),
      );
      final decrypted = await _aesGcm.decrypt(secretBox, secretKey: key);
      final decoded = safeJsonParse(utf8.decode(decrypted), fallback);
      return decoded;
    } catch (_) {
      return fallback;
    }
  }

  Future<void> hydrateSecureStorageForUser(
    String uid,
    List<String> keys,
  ) async {
    _activeScopeUid = uid.isNotEmpty ? uid : 'anon';
    final prefs = await SharedPreferences.getInstance();
    final scopeId = await _computeScopeDigest(_activeScopeUid);

    await Future.wait(
      keys.map((logicalKey) async {
        final storageKey = '$_storagePrefix${scopeId}_$logicalKey';
        try {
          final encrypted = prefs.getString(storageKey);
          if (encrypted != null && encrypted.isNotEmpty) {
            final value = await _decryptPayload(
              _activeScopeUid,
              encrypted,
              _decryptSentinel,
            );
            if (!identical(value, _decryptSentinel)) {
              _sessionMemoryCache[_getMemoryMapKey(_activeScopeUid, logicalKey)] =
                  value;
              return;
            }
          }

          // One-time safe migration if legacy plaintext key exists, then scrub plaintext
          final legacyRaw = prefs.getString(logicalKey);
          if (legacyRaw != null && legacyRaw.isNotEmpty) {
            final parsed = safeJsonParse(legacyRaw);
            if (parsed != null) {
              _sessionMemoryCache[
                  _getMemoryMapKey(_activeScopeUid, logicalKey)] = parsed;
              final sealed = await _encryptPayload(_activeScopeUid, parsed);
              if (sealed != null) {
                await prefs.setString(storageKey, sealed);
              }
            }
            await prefs.remove(logicalKey);
          }
        } catch (_) {
          // Ignore storage restrictions
        }
      }),
    );
  }

  void clearSecureStorageSession() {
    _sessionMemoryCache.clear();
    _activeScopeUid = 'anon';
  }

  T getSecureItemSync<T>(
    String logicalKey,
    T defaultValue, [
    String? uidOverride,
  ]) {
    final scopeUid =
        (uidOverride != null && uidOverride.isNotEmpty) ? uidOverride : _activeScopeUid;
    final memKey = _getMemoryMapKey(scopeUid, logicalKey);
    if (_sessionMemoryCache.containsKey(memKey)) {
      final cached = _sessionMemoryCache[memKey];
      if (cached is T) return cached;
    }
    return defaultValue;
  }

  void setSecureItem<T>(
    String logicalKey,
    T value, [
    String? uidOverride,
  ]) {
    final scopeUid =
        (uidOverride != null && uidOverride.isNotEmpty) ? uidOverride : _activeScopeUid;
    _sessionMemoryCache[_getMemoryMapKey(scopeUid, logicalKey)] = value;

    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final scopeId = await _computeScopeDigest(scopeUid);
        final storageKey = '$_storagePrefix${scopeId}_$logicalKey';
        final sealed = await _encryptPayload(scopeUid, value);
        if (sealed != null) {
          await prefs.setString(storageKey, sealed);
        }
        await prefs.remove(logicalKey);
      } catch (_) {
        // Ignore storage quota errors
      }
    }());
  }

  Future<void> scrubLegacyPlaintextStorage(List<String> keys) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in keys) {
        try {
          await prefs.remove(k);
        } catch (_) {
          // Ignore
        }
      }
    } catch (_) {
      // Ignore
    }
  }
}

final secureStorage = SecureStorageService.instance;
