import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'pbkdf2_native.dart' if (dart.library.js_interop) 'pbkdf2_web.dart';

/// Compte déjà activé sur l’appareil, utilisable sans Internet.
typedef OfflineAccount = ({
  String accountId,
  String merchantId,
  String merchantName,
});

/// Comptes activés sur l’appareil. Le mot de passe n’est jamais conservé :
/// seul un condensat salé (PBKDF2-HMAC-SHA256) permet de le vérifier.
class OfflineAccounts {
  const OfflineAccounts(this._storage);

  static const _key = 'boutik_faso.offline_accounts';
  static const _iterations = 60000;

  final FlutterSecureStorage _storage;

  /// Calcule le condensat sans isolat : le temps simulé des tests de widgets
  /// ne sait pas attendre un isolat.
  @visibleForTesting
  static bool computeInline = false;

  static Future<String> _hash(String password, String salt, int iterations) {
    if (computeInline) {
      return Future.value(_derive((password, salt, iterations)));
    }
    // Navigateur : WebCrypto, sinon la page reste figée pendant le calcul.
    return nativePbkdf2(password, salt, iterations) ??
        compute(_derive, (password, salt, iterations));
  }

  Future<void> remember({
    required String identifier,
    required String password,
    required OfflineAccount account,
  }) async {
    final random = Random.secure();
    final salt = base64Encode(List.generate(16, (_) => random.nextInt(256)));
    final hash = await _hash(password, salt, _iterations);
    final accounts = await _read();
    accounts[_normalize(identifier)] = {
      'salt': salt,
      'iterations': _iterations,
      'hash': hash,
      'account_id': account.accountId,
      'merchant_id': account.merchantId,
      'merchant_name': account.merchantName,
    };
    await _write(accounts);
  }

  /// Renvoie le compte si l’identifiant et le mot de passe correspondent.
  Future<OfflineAccount?> verify(String identifier, String password) async {
    final record = (await _read())[_normalize(identifier)];
    if (record is! Map) return null;
    final hash = await _hash(
      password,
      record['salt'].toString(),
      (record['iterations'] as num).toInt(),
    );
    if (!_sameText(hash, record['hash'].toString())) return null;
    return (
      accountId: record['account_id'].toString(),
      merchantId: record['merchant_id'].toString(),
      merchantName: record['merchant_name'].toString(),
    );
  }

  Future<bool> get isEmpty async => (await _read()).isEmpty;

  /// Un compte utilise déjà cet identifiant sur l’appareil.
  Future<bool> exists(String identifier) async =>
      (await _read()).containsKey(_normalize(identifier));

  /// Déplace le compte vers un nouvel identifiant (nouveau téléphone).
  /// Renvoie `false` si l’identifiant appartient déjà à un autre compte.
  Future<bool> changeIdentifier(String from, String to) async {
    final accounts = await _read();
    final source = _normalize(from);
    final target = _normalize(to);
    if (source == target) return true;
    if (accounts.containsKey(target)) return false;
    final record = accounts.remove(source);
    if (record == null) return false;
    accounts[target] = record;
    await _write(accounts);
    return true;
  }

  /// Met à jour le nom de boutique enregistré pour ce compte.
  Future<void> renameMerchant(String accountId, String merchantName) async {
    final accounts = await _read();
    var changed = false;
    for (final record in accounts.values) {
      if (record is Map && record['account_id'] == accountId) {
        record['merchant_name'] = merchantName;
        changed = true;
      }
    }
    if (changed) await _write(accounts);
  }

  /// Nom de boutique enregistré pour cet identifiant.
  Future<String?> merchantName(String identifier) async {
    final record = (await _read())[_normalize(identifier)];
    return record is Map ? record['merchant_name']?.toString() : null;
  }

  Future<void> forget(String identifier) async {
    final accounts = await _read();
    if (accounts.remove(_normalize(identifier)) != null) await _write(accounts);
  }

  /// Retire toutes les entrées d’un compte, par exemple après un changement
  /// de mot de passe.
  Future<void> forgetAccount(String accountId) async {
    final accounts = await _read();
    accounts.removeWhere(
      (_, record) => record is Map && record['account_id'] == accountId,
    );
    await _write(accounts);
  }

  Future<Map<String, dynamic>> _read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(Map<String, dynamic> accounts) =>
      _storage.write(key: _key, value: jsonEncode(accounts));

  /// `+226 70 12 34 56` et `70123456` désignent le même compte.
  static String _normalize(String identifier) {
    final clean = identifier.trim().toLowerCase();
    if (!RegExp(r'^[0-9+ ().-]+$').hasMatch(clean)) return clean;
    final digits = clean.replaceAll(RegExp(r'\D'), '');
    return digits.length == 11 && digits.startsWith('226')
        ? digits.substring(3)
        : digits;
  }

  /// Comparaison en temps constant.
  static bool _sameText(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }
}

/// PBKDF2-HMAC-SHA256 limité à un bloc (32 octets).
String _derive((String, String, int) input) {
  final (password, salt, iterations) = input;
  final hmac = Hmac(sha256, utf8.encode(password));
  var block = hmac.convert([...base64Decode(salt), 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(block);
  for (var i = 1; i < iterations; i++) {
    block = hmac.convert(block).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= block[j];
    }
  }
  return base64Encode(result);
}

/// Accès direct au calcul, pour le comparer aux vecteurs de référence.
@visibleForTesting
String derivePasswordHash(String password, String salt, int iterations) =>
    _derive((password, salt, iterations));
