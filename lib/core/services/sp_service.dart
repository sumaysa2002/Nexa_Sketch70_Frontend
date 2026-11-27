import 'package:nexa_sketch/export.dart';

class SpService {
  static const _tokenKey = 'x-auth-token';
  static const _tokenUserKey = 'token-user-id';        // user id ของเจ้าของ token ที่เก็บอยู่
  static const _dataOwnerKey = 'local-data-owner-id';  // user id ของเจ้าของข้อมูลที่ค้างอยู่ในเครื่อง
  static const _sessionExpiryKey = 'session-max-expires-at'; // วันหมดอายุสูงสุดของ session (ใช้แสดงแถบเตือนในหน้า Home)


  final _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  /// ── บันทึก Token (เข้ารหัส) ────────
  Future<void> setToken(String token) async {
    if (token.isEmpty) {
      await _secureStorage.delete(key: _tokenKey);
      await _secureStorage.delete(key: _tokenUserKey);
      await _secureStorage.delete(key: _sessionExpiryKey);
      return;
    }
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  /// ── อ่าน Token ────────
  Future<String?> getToken() async {
    final secureToken = await _secureStorage.read(key: _tokenKey);
    if (secureToken != null && secureToken.isNotEmpty) {
      return secureToken;
    }

    // ── migrate จาก SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final legacyToken = prefs.getString(_tokenKey);

    if (legacyToken != null && legacyToken.isNotEmpty) {
      await _secureStorage.write(key: _tokenKey, value: legacyToken);
      await prefs.remove(_tokenKey); // ลบ token เดิมออกจาก plaintext storage
      return legacyToken;
    }

    return null;
  }

  /// ── ลบ Token (logout) ────────
  Future<void> clearToken() async {
    await _secureStorage.delete(key: _tokenKey);
    await _secureStorage.delete(key: _tokenUserKey);
    await _secureStorage.delete(key: _sessionExpiryKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  /// ── เจ้าของข้อมูลในเครื่อง ─────────────────────────────────────────
  Future<int?> _readInt(String key) async {
    final v = await _secureStorage.read(key: key);
    return v == null ? null : int.tryParse(v);
  }

  Future<void> _writeInt(String key, int? value) async {
    if (value == null) {
      await _secureStorage.delete(key: key);
    } else {
      await _secureStorage.write(key: key, value: value.toString());
    }
  }

  Future<int?> getDataOwnerId() => _readInt(_dataOwnerKey);
  Future<void> setDataOwnerId(int? id) => _writeInt(_dataOwnerKey, id);

  Future<int?> getTokenUserId() => _readInt(_tokenUserKey);
  Future<void> setTokenUserId(int? id) => _writeInt(_tokenUserKey, id);

  /// token ปัจจุบัน เป็นของเจ้าของข้อมูลในเครื่องหรือไม่
  Future<bool> tokenMatchesDataOwner() async {
    final owner = await getDataOwnerId();
    if (owner == null) return true;
    return owner == await getTokenUserId();
  }

  /// ── วันหมดอายุสูงสุดของ session ──────────────────────────────────
  Future<void> setSessionMaxExpiresAt(DateTime? value) async {
    if (value == null) {
      await _secureStorage.delete(key: _sessionExpiryKey);
    } else {
      await _secureStorage.write(key: _sessionExpiryKey, value: value.toUtc().toIso8601String());
    }
  }

  Future<DateTime?> getSessionMaxExpiresAt() async {
    final v = await _secureStorage.read(key: _sessionExpiryKey);
    return v == null ? null : DateTime.tryParse(v);
  }
}
