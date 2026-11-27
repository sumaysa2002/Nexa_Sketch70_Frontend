import 'dart:async';

import 'package:nexa_sketch/export.dart';

/// เหลือกี่วัน ถึงจะเริ่มแสดงแถบเตือน
const int kSessionWarnDays = 4;

class SessionExpiryBanner extends StatefulWidget {
  const SessionExpiryBanner({super.key});

  @override
  State<SessionExpiryBanner> createState() => _SessionExpiryBannerState();
}

class _SessionExpiryBannerState extends State<SessionExpiryBanner> with WidgetsBindingObserver {
  Timer? _timer;

  /// เวลาที่เหลือ
  Duration? _remaining;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    // เปิดแอปค้างไว้นาน ๆ >> ตรวจซ้ำเป็นระยะ
    _timer = Timer.periodic(const Duration(minutes: 30), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // กลับมาใช้แอปต่อ >> ตรวจใหม่
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final sp = SpService();
    final token = await sp.getToken();
    final expiresAt = await sp.getSessionMaxExpiresAt();

    Duration? remaining;

    // ต้องมี token อยู่จริง (กันค่าค้างจากการ login ที่ถูกปฏิเสธ)
    if (token != null && token.isNotEmpty && expiresAt != null) {
      final left = expiresAt.difference(DateTime.now());
      if (left > Duration.zero && left <= const Duration(days: kSessionWarnDays)) {
        remaining = left;
      }
    }

    if (mounted) setState(() => _remaining = remaining);
  }

  @override
  Widget build(BuildContext context) {
    final left = _remaining;
    if (left == null) return const SizedBox.shrink();

    // จำนวนวันที่เหลือ (ปัดลง) >> ไม่ถึง 1 วัน แสดงว่า "น้อยกว่า 1"
    final days = left.inDays;
    final daysText = days < 1 ? 'น้อยกว่า 1' : '$days';

    // เหลือไม่ถึง 1 วัน >> เน้นเป็นสีแดง
    final urgent = days < 1;

    final background = urgent ? const Color(0xFFFFEBEE) : const Color(0xFFFFF4E5);
    final iconColor = urgent ? const Color(0xFFD32F2F) : const Color(0xFFB26A00);
    final textColor = urgent ? const Color(0xFF8E1B1B) : const Color(0xFF7A4A00);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: iconColor, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'รอบการใช้งานระบบของคุณเหลือเวลา $daysText วัน กรุณาเข้าสู่ระบบใหม่เพื่อต่ออายุการใช้งาน',
                style: TextStyle(
                  fontFamily: 'NotoSansThai',
                  fontSize: 12.5,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}