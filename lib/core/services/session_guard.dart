import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// ── ตรวจสถานะ session ทุก request ที่แนบ x-auth-token ───────────────────────────────────────────
class SessionGuard {
  SessionGuard._();
  static final SessionGuard instance = SessionGuard._();

  // token ปัจจุบัน
  String? _currentToken;

  final _expiredController = StreamController<void>.broadcast();

  // ส่ง event เมื่อ session ปัจจุบันถูกปฏิเสธโดย server
  Stream<void> get onSessionExpired => _expiredController.stream;

  String? pendingNotice;

  void setToken(String? token) {
    _currentToken = (token == null || token.isEmpty) ? null : token;
  }

  // ตรวจสอบเมื่อได้รับ 401
  void reportUnauthorized(String? sentToken) {

    if (sentToken == null || sentToken.isEmpty) return; // มีการส่ง Token มาหรือไม่
    if (sentToken != _currentToken) return;             // Token ที่ถูกปฏิเสธจาก Server เป็น Token เดียวกับ Token ที่กำลังใช้งานอยู่หรือไม่

    _currentToken = null;           // เคลียร์ Token ปัจจุบัน
    _expiredController.add(null);   // แจ้งแอปพลิเคชันว่า Session ถูกปฏิเสธ
  }
}

/// ── สร้าง SessionAwareClient ───────────────────
class SessionAwareClient extends http.BaseClient {
  SessionAwareClient() : _inner = IOClient();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (response.statusCode == 401) {
      SessionGuard.instance.reportUnauthorized(request.headers['x-auth-token']);
    }
    return response;
  }

  @override
  void close() => _inner.close();
}
