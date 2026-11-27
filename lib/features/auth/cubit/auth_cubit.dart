import 'package:nexa_sketch/export.dart' hide safeErrorMessage;

import '../../widgets/otp/app_exception.dart';

part 'auth_state.dart';

/// ── ข้อมูลที่ยังไม่ได้ส่งขึ้นระบบ (ใช้แสดงที่หน้า Login) ──
class PendingLocalData {
  final int count;
  final String ownerName;

  const PendingLocalData({required this.count, this.ownerName = ''});

  bool get hasPending => count > 0;

  /// ข้อความระบุเจ้าของ
  String get ownerLabel => ownerName.isNotEmpty ? ownerName : 'ผู้ใช้เดิม';

  /// บัญชีที่ต้องใช้ login เพื่อส่งข้อมูลนี้ขึ้นระบบ
  String get loginHint => ownerName.isNotEmpty ? 'บัญชีของ $ownerName' : 'บัญชีเดิม';
}

class AuthCubit extends Cubit<AuthState> {
  final authRemoteRepository = AuthRemoteRepository();
  final authLocalRepository = AuthLocalRepository();
  final spService = SpService(); // จดจำผู้ใช้
  StreamSubscription<void>? _sessionSub;

  /// token ถูกเพิกถอน / หมดอายุ (401) >> เด้งไปหน้า Login
  AuthCubit() : super(AuthInitial()) {
    _sessionSub = SessionGuard.instance.onSessionExpired.listen((_) => _handleSessionExpired());
  }

  @override
  Future<void> close() async {
    await _sessionSub?.cancel();
    return super.close();
  }

  /// ส่ง token ให้ SecureImage และ SessionGuard เมื่อสถานะ login เปลี่ยน
  @override
  void onChange(Change<AuthState> change) {
    super.onChange(change);
    final next = change.nextState;
    if (next is AuthLoggedIn) {
      SecureImage.setToken(next.userModel.token);
      SessionGuard.instance.setToken(next.userModel.token);
    } else if (next is AuthInitial) {
      SecureImage.setToken(null); // logout / token หมดอายุ
      SessionGuard.instance.setToken(null);
    }
  }

  /// ผู้ใช้ที่ login อยู่ (null = ยังไม่ได้ login)
  UserModel? get _currentUser {
    final s = state;
    return s is AuthLoggedIn ? s.userModel : null;
  }



  /* ============================================================
    1) SIGNUP / OTP
  ============================================================ */

  /// เช็ค Email ซ้ำในระบบ >> ส่ง OTP
  void signUpCheckEmail({required SignupPayload payload}) async {
    try {
      emit(AuthLoading());

      // เช็กเมล
      final exists = await authRemoteRepository.checkEmailExists(email: payload.email);

      if (exists) {
        emit(AuthError('มีอีเมลนี้ในระบบแล้ว'));
      } else {
        // เมลไม่ซ้ำ >> ส่ง OTP
        final hash = await authRemoteRepository.sendOtp(email: payload.email);

        // ส่ง payload และ hash ไปที่หน้า OTP
        emit(AuthSignupOtpSent(payload: payload, hash: hash));
      }
    } catch (e) {
      emit(AuthError(safeErrorMessage(e)));
    }
  }

  /// ยืนยัน OTP สมัครสมาชิก
  void verifyOtp({
    required String otp,
    required String hash,
    required SignupPayload payload,
  }) async {
    try {
      emit(AuthLoading());
      await authRemoteRepository.verifyAndRegister(
        otp: otp,
        hash: hash,
        payload: payload,
      );
      emit(AuthSignupSuccess());
    } catch (e) {
      _emitOtpError(e);
    }
  }

  /// ส่ง OTP ซ้ำ
  Future<void> resendOtp(
      String email, {
        String purpose = 'signup',
        String? previousHash,
      }) async {
    emit(AuthLoading());
    try {
      final hash = await authRemoteRepository.sendOtp(
        email: email,
        purpose: purpose,
        previousHash: previousHash,
      );
      emit(AuthResendOtpSuccess(hash: hash));
    } on OtpRateLimitException catch (e) {
      emit(AuthOtpRateLimited(e.message, retryAfterSeconds: e.retryAfterSeconds));
    } catch (e) {
      emit(AuthError(safeErrorMessage(e)));
    }
  }

  /// error จากการยืนยัน OTP >> ถ้ามีจำนวนครั้งที่กรอก ให้ emit AuthOtpInvalid
  void _emitOtpError(Object e) {
    if (e is OtpVerifyException) {
      emit(AuthOtpInvalid(
        e.message,
        attempts: e.attempts,
        maxAttempts: e.maxAttempts,
      ));
    } else {
      emit(AuthError(safeErrorMessage(e)));
    }
  }



  /* ============================================================
    2) LOGIN / LOGOUT / SESSION
  ============================================================ */

  /// เช็ค email + password >> ส่ง OTP ไปที่ email
  void login({required String email, required String password}) async {
    try {
      emit(AuthLoading());

      final data = await authRemoteRepository.LoginUser(email: email, password: password);

      if (data != null && data['tempUser'] != null) {
        final tempUser = UserModel.fromMap(data['tempUser']);
        final hash = data['hash'];
        emit(AuthLoginOtpSent(hash: hash, tempUser: tempUser));
      } else {
        emit(AuthError('เกิดข้อผิดพลาดในการเข้าสู่ระบบ'));
      }
    } catch (e) {
      emit(AuthError(safeErrorMessage(e)));
    }
  }

  /// ตรวจสอบ OTP (Login)
  void verifyLoginOtp({
    required String otp,
    required String hash,
    required UserModel tempUser,
  }) async {
    try {
      emit(AuthLoading());

      // ยืนยัน OTP กับ Backend
      final userModel = await authRemoteRepository.verifyLoginOtp(
        email: tempUser.email,
        otp: otp,
        hash: hash,
      );

      // ถ้ามีข้อมูลที่ค้างอยู่ >> ต้องเป็นของคนที่กำลัง login
      final conflict = await _claimLocalData(userModel);
      if (conflict != null) {
        // ถ้า user ที่ login ไม่ตรงกับ user ที่สร้างข้อมูล >> ไม่ให้ login ต่อ >> ยกเลิก session ที่เพิ่งสร้าง
        if (userModel.token.isNotEmpty) {
          await authRemoteRepository.revokeTokenOnServer(userModel.token);
        }
        emit(AuthError(conflict));
        return;
      }

      // ตรวจสอบ token และบันทึกข้อมูล
      if (userModel.token.isNotEmpty) {
        await spService.setTokenUserId(userModel.id);
        await spService.setToken(userModel.token);
      }

      // เก็บข้อมูล User
      await authLocalRepository.insertUser(userModel);

      // Login สำเร็จ (บันทึกลง SQLite)
      emit(AuthLoggedIn(userModel));
    } catch (e) {
      _emitOtpError(e);
    }
  }

  /// เรียกข้อมูล User ที่กำลัง Login อยู่ (ตรวจสอบ token)
  void getUserData() async {
    try {
      emit(AuthLoading());

      // ดึง Token
      final token = await spService.getToken();

      // ไม่มี Token >> ให้ไปหน้า Login
      if (token == null || token.isEmpty) {
        emit(AuthInitial());
        return;
      }

      // มี Token >> ตรวจสอบ Token กับ Backend
      final userModel = await authRemoteRepository.getUserData();

      // Token ใช้ได้ >> ไปหน้า Home
      if (userModel != null) {
        await spService.setTokenUserId(userModel.id);

        final conflict = await _claimLocalData(userModel);
        // token ยังใช้ได้ แต่ข้อมูลในเครื่องเป็นของคนอื่น >> ไม่ปล่อยเข้า ให้ไปหน้า Login (ข้อมูลยังอยู่)
        if (conflict != null) {
          await authRemoteRepository.revokeTokenOnServer(token);
          await spService.clearToken();
          SessionGuard.instance.pendingNotice = conflict;
          emit(AuthInitial());
          return;
        }

        await authLocalRepository.insertUser(userModel);
        emit(AuthLoggedIn(userModel));
      } else {
        emit(AuthInitial());
      }
    } catch (e) {
      emit(AuthInitial());
    }
  }

  /// logout: ล้างข้อมูลในเครื่องทั้งหมด รวมถึงข้อมูลที่ยังไม่ sync
  Future<void> logout() async {
    try {
      // เพิกถอน token ที่ server
      final token = await spService.getToken();
      SessionGuard.instance.setToken(null);
      if (token != null && token.isNotEmpty) {
        await authRemoteRepository.revokeTokenOnServer(token);
      }

      // ลบ Token
      await spService.setToken("");

      // ล้างข้อมูลในเครื่องทั้งหมด
      await _wipeLocalData();

      emit(AuthInitial());
    } catch (e) {
      emit(AuthError(safeErrorMessage(e, fallback: 'ออกจากระบบไม่สำเร็จ กรุณาลองใหม่อีกครั้ง')));
    }
  }

  /// token ถูกเพิกถอน / หมดอายุ (401) >> ลบ token แล้วกลับหน้า Login (ไม่ลบข้อมูลที่ยังไม่ได้ sync)
  Future<void> _handleSessionExpired() async {
    if (state is! AuthLoggedIn) return;
    await spService.clearToken();
    SessionGuard.instance.pendingNotice =
    'รอบการใช้งานหมดอายุแล้ว กรุณาเข้าสู่ระบบใหม่อีกครั้ง (ข้อมูลที่ยังไม่ได้ส่งขึ้นระบบจะยังอยู่ในอุปกรณ์)';
    emit(AuthInitial());
  }



  /* ============================================================
    3) PASSWORD
  ============================================================ */

  /// Reset Password ผ่าน Email >> ส่ง OTP
  void resetPasswordWithEmail({
    required String email,
    required String newPassword,
  }) async {
    try {
      emit(AuthLoading());

      final exists = await authRemoteRepository.checkEmailExists(email: email);

      if (!exists) {
        emit(AuthError('กรุณาตรวจสอบ Email'));
        return;
      }

      final hash = await authRemoteRepository.sendOtp(
        email: email,
        purpose: 'reset_password',
      );

      emit(AuthResetPasswordOtpSent(
        email: email,
        newPassword: newPassword,
        hash: hash,
      ));
    } catch (e) {
      emit(AuthError(safeErrorMessage(e)));
    }
  }

  /// ยืนยัน OTP และเปลี่ยนรหัสผ่าน
  void verifyResetPasswordOtp({
    required String otp,
    required String hash,
    required String email,
    required String newPassword,
  }) async {
    try {
      emit(AuthLoading());
      await authRemoteRepository.LoginResetPassword(
        email: email,
        otp: otp,
        hash: hash,
        newPassword: newPassword,
      );
      emit(AuthResetPasswordSuccess());
    } catch (e) {
      _emitOtpError(e);
    }
  }

  /// เปลี่ยนรหัสผ่านโดยยืนยันด้วยรหัสผ่านปัจจุบัน (ต้อง login)
  Future<void> resetPasswordWithCurrentPassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    final currentUser = _currentUser;
    if (currentUser == null) return;

    emit(AuthLoading());

    try {
      // เปลี่ยนสำเร็จ >> server เพิกถอนเครื่องอื่น เครื่องนี้ใช้ token เดิมต่อได้
      await authRemoteRepository.ProfileResetPassword(
        token:            token,
        currentPassword:  currentPassword,
        newPassword:      newPassword,
      );

      emit(ResetPasswordSuccess());
      emit(AuthLoggedIn(currentUser));
    } catch (e) {
      emit(AuthLoggedIn(currentUser));
      emit(AuthError(safeErrorMessage(e)));
      emit(AuthLoggedIn(currentUser));
    }
  }



  /* ============================================================
    4) PROFILE
  ============================================================ */

  /// แก้ไขข้อมูล User
  Future<void> updateUserProfile({
    required String token,
    required String titleName,
    required String firstName,
    required String lastName,
    required String phone,
    String? jobPosition,
    String? jobLevel,
    String? jobOffice,
    String? jobDepartment,
    Uint8List? profileImage,
    Uint8List? signatureImage,
  }) async {
    final currentUser = _currentUser;
    if (currentUser == null) return;

    emit(AuthLoading());

    try {
      final updatedUser = await authRemoteRepository.updateUser(
        token: token,
        titleName: titleName,
        firstName: firstName,
        lastName: lastName,
        phone: phone,
        jobPosition: jobPosition,
        jobLevel: jobLevel,
        jobOffice: jobOffice,
        jobDepartment: jobDepartment,
        profileImage: profileImage,
        signatureImage: signatureImage,
      );
      await authLocalRepository.updateUser(updatedUser);

      emit(UpdateUserSuccess(updatedUser));
      emit(AuthLoggedIn(updatedUser));
    } catch (e) {
      if (kDebugMode) debugPrint('updateUserProfile error: $e');
      emit(AuthLoggedIn(currentUser));
      emit(UpdateUserOfflineError());
      emit(AuthLoggedIn(currentUser));
    }
  }

  /// sync โปรไฟล์ที่ค้างจาก offline
  Future<void> syncPendingUser({required String token}) async {
    if (!await spService.tokenMatchesDataOwner()) return;
    await authRemoteRepository.syncPendingUser(token: token);
  }



  /* ============================================================
    5) ข้อมูลในเครื่องที่ยังไม่ได้ส่งขึ้นระบบ
  ============================================================ */

  /// นับข้อมูลที่ยังไม่ได้ส่ง (โครงการ + หมุดรังวัด + โปรไฟล์)
  Future<int> countPendingSyncData() async {
    final projects = await TaskLocalRepository().countPending();
    final points   = await PointTaskLocalRepository().countPending();
    final user     = await authLocalRepository.getPendingUser();
    return projects + points + (user != null ? 1 : 0);
  }

  /// จำนวนข้อมูลค้าง + ชื่อเจ้าของ (หน้า Login ใช้แสดงกรอบเตือน)
  Future<PendingLocalData> getPendingLocalData() async {
    final count = await countPendingSyncData();
    if (count == 0) return const PendingLocalData(count: 0);

    final owner = await authLocalRepository.getUser();
    final ownerId = await spService.getDataOwnerId();

    // ระบุชื่อเจ้าของข้อมูล
    if (owner == null || (ownerId != null && owner.id != ownerId)) {
      return PendingLocalData(count: count);
    }

    final name = '${owner.titleName} ${owner.firstName} ${owner.lastName}'.replaceAll(RegExp(r'\s+'), ' ').trim();
    return PendingLocalData(count: count, ownerName: name);
  }

  /// มีข้อมูลค้าง และอีเมลที่กรอกไม่ใช่ของเจ้าของข้อมูล >> Blocked
  Future<bool> isEmailBlockedByPendingData(String email) async {
    if (await countPendingSyncData() == 0) return false;

    final owner = await authLocalRepository.getUser();
    final ownerId = await spService.getDataOwnerId();

    if (owner == null || (ownerId != null && owner.id != ownerId)) return false;

    return owner.email.trim().toLowerCase() != email.trim().toLowerCase();
  }

  /// id เจ้าของข้อมูลในเครื่อง >> ถ้าไม่ได้จดไว้ ใช้ user ในตาราง users
  Future<int?> _localDataOwnerId() async {
    return await spService.getDataOwnerId() ?? (await authLocalRepository.getUser())?.id;
  }

  /// ให้ user เดิมเป็นเจ้าของข้อมูลในเครื่อง
  Future<String?> _claimLocalData(UserModel user) async {
    final owner = await _localDataOwnerId();

    // เปรียบเทียบ ID เจ้าของข้อมูลกับผู้ใช้ที่กำลัง Login >> null = ผ่าน
    if (owner != null && owner != user.id) {
      final pending = await getPendingLocalData();

      // มีข้อมูลค้าง >> แจ้งเตือนหากพบข้อมูลของผู้ใช้งานคนอื่น
      if (pending.hasPending) {
        return 'พบข้อมูลที่ยังไม่ได้ส่งไปยังระบบ ${pending.count} รายการ ของ ${pending.ownerLabel}\n'
            '•  ถ้าต้องการส่งข้อมูลเข้าระบบ: กรุณาเข้าสู่ระบบด้วย${pending.loginHint}\n'
            '•  ถ้าไม่ต้องการส่งข้อมูลเข้าระบบ: กดปุ่มล้างข้อมูล ที่หน้าเข้าสู่ระบบ';
      }
      await _wipeLocalData();
    }

    await spService.setDataOwnerId(user.id);
    return null;
  }

  /// ล้างข้อมูลจากปุ่มหน้า Login
  Future<void> discardLocalData() async {
    if (state is AuthLoggedIn) return;
    try {
      await _wipeLocalData();
    } catch (e) {
      emit(AuthError(safeErrorMessage(e, fallback: 'ล้างข้อมูลไม่สำเร็จ กรุณาลองใหม่อีกครั้ง')));
    }
  }

  /// ล้างข้อมูลภายในอุปกรณ์ทั้งหมด (รวมที่ยังไม่ sync)
  Future<void> _wipeLocalData() async {
    // ลบข้อมูล User ใน SQLite
    await authLocalRepository.deleteUser();

    // ล้าง all_approved_users และ project_member_users
    await authLocalRepository.deleteApprovedUsers();

    // ล้างโครงการ
    await TaskLocalRepository().clearAll();

    // ล้างหมุดรังวัดและรูปที่รอ sync
    await PointTaskLocalRepository().clearAll();
    await PendingPointImageService().deleteAll();

    await spService.setDataOwnerId(null);
  }



  /* ============================================================
    6) USER MANAGEMENT (admin)
  ============================================================ */

  /// เรียกข้อมูล User ที่ผ่านการอนุมัติแล้ว (ใช้ me.admin เป็นตัวกรอง ทั้ง admin และ user)
  Future<void> loadAllUsers({required String token}) async {
    try {
      emit(AllUsersLoading());

      final users = await authRemoteRepository.getAllUsers(token: token);
      emit(AllUsersLoaded(users));
    } catch (e) {
      final local = await authLocalRepository.getApprovedUsers();
      if (local.isNotEmpty) {
        emit(AllUsersLoaded(local));
      } else {
        emit(AllUsersError(safeErrorMessage(e)));
      }
    }
  }

  /// ค้นหา user ที่ยังไม่ได้รับการอนุมัติ
  Future<void> searchAllUsers({
    required String token,
    required String query,
  }) async {
    try {
      emit(AllUsersLoading());

      final users = await authRemoteRepository.searchAllUsers(
        token: token,
        query: query,
      );
      emit(SearchUsersLoaded(users));
    } catch (e) {
      emit(AllUsersError(safeErrorMessage(e)));
    }
  }

  /// อนุมัติ user
  Future<void> ApprovedUserToGroup({
    required String token,
    required UserModel user,
  }) async {
    try {
      emit(AllUsersLoading());

      await authRemoteRepository.ApprovedUser(
        token:  token,
        userId: user.id,
      );

      emit(UserApproved(user));
    } catch (e) {
      emit(AllUsersError(safeErrorMessage(e)));
    }
  }

  /// ยกเลิกการอนุมัติ user
  Future<void> RevokeApprovalUserFromGroup({
    required String token,
    required int userId,
  }) async {
    try {
      emit(AllUsersLoading());

      await authRemoteRepository.RevokeApprovalUser(
        token:  token,
        userId: userId,
      );

      emit(UserApprovalRevoked(userId));
    } catch (e) {
      emit(AllUsersError(safeErrorMessage(e)));
    }
  }
}