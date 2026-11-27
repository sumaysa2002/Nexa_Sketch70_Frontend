import 'package:nexa_sketch/export.dart';

class LoginPage extends StatefulWidget {

  static MaterialPageRoute route() => MaterialPageRoute(
    builder: (context) => const LoginPage(),
  );

  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {

  final formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  // ข้อมูลที่ยังไม่ได้ส่งขึ้นระบบ (ค้างอยู่ในเครื่อง)
  PendingLocalData _pending = const PendingLocalData(count: 0);

  // บล็อกอีเมล (ถ้ามีข้อมูลที่ยังค้าง)
  String? _blockedEmail;
  final _bannerKey = GlobalKey();

  // แก้อีเมลเป็นเจ้าของข้อมูล >> กลับเป็นปกติ
  bool get _blocked =>
      _blockedEmail != null && emailController.text.trim().toLowerCase() == _blockedEmail;

  @override
  void initState() {
    super.initState();

    // แก้อีเมลเป็นเจ้าของข้อมูล >> วาดกรอบเตือนใหม่
    emailController.addListener(() {
      if (_blockedEmail != null && mounted) setState(() {});
    });

    // ออกจากระบบเพราะ token ถูกเพิกถอน/หมดอายุ >> แจ้งผู้ใช้
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = SessionGuard.instance.pendingNotice;
      if (notice != null && mounted) {
        SessionGuard.instance.pendingNotice = null;
        context.showSnackBar(message: notice);
      }
      _refreshPendingLocal();
    });
  }

  Future<void> _refreshPendingLocal() async {
    final data = await context.read<AuthCubit>().getPendingLocalData();
    if (mounted) setState(() => _pending = data);
  }

  /// ยืนยันก่อนล้างข้อมูล
  void _confirmDiscardPending() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => alert_image_two_button(
        text: 'ลบข้อมูลที่ยังไม่ได้ส่งไปยังระบบ ${_pending.count} รายการ\nของ ${_pending.ownerLabel}\nโดยข้อมูลจะไม่สามารถกู้คืนได้',
        assets_image: "assets/images/icon_bin.png",
        one_text_button: "ยกเลิก",
        one_onPressed: () => Navigator.pop(dialogContext),
        two_text_button: "ลบข้อมูล",
        two_onPressed: () async {
          Navigator.pop(dialogContext);
          await context.read<AuthCubit>().discardLocalData();
          if (mounted) {
            setState(() => _blockedEmail = null);
            await _refreshPendingLocal();
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  /// สั่งให้ทุก field ตรวจสอบความถูกต้อง เมื่อกดปุ่ม login
  Future<void> loginUser() async {
    if (!formKey.currentState!.validate()) return;

    final cubit = context.read<AuthCubit>();
    final email = emailController.text.trim().toLowerCase();

    // มีข้อมูลค้าง และอีเมลนี้ไม่ใช่เจ้าของข้อมูล >> blocked
    if (await cubit.isEmailBlockedByPendingData(email)) {
      if (!mounted) return;
      await _refreshPendingLocal();
      if (!mounted) return;

      setState(() => _blockedEmail = email);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final bannerContext = _bannerKey.currentContext;
        if (bannerContext != null) {
          Scrollable.ensureVisible(
            bannerContext,
            duration: const Duration(milliseconds: 300),
            alignment: 0.2,
          );
        }
      });
      return;
    }

    if (_blockedEmail != null) setState(() => _blockedEmail = null);

    cubit.login(
      email: email,
      password: passwordController.text.trim(),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: BlocConsumer<AuthCubit, AuthState>(
            listener: (context, state) {
              if (state is AuthError) {
                context.showSnackBar(message: state.error);
                _refreshPendingLocal(); // มีข้อมูลค้าง >> ขึ้นเตือน
              } else if (state is AuthLoginOtpSent) {

                /// ส่ง OTP >> ไปหน้า OTP Login
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => OtpLoginPage(
                      tempUser: state.tempUser,
                      hash: state.hash,
                    ),
                  ),
                );

              }
            },

            builder: (context, state) {
              return Stack(
                children: [
                  SingleChildScrollView(
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(50.0),
                      constraints: BoxConstraints(
                        minHeight: MediaQuery.of(context).size.height,
                      ),
                      child: Form(
                        key: formKey,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [

                            w_text_big(
                              name: 'Welcome  back!',
                              font_Size: 40,
                              color: Colors.black,
                            ),

                            const SizedBox(height: 3),

                            Stack(
                              children: [

                                // ข้อความที่เป็น stroke
                                Text(
                                  'Login to your account',
                                  style: TextStyle(
                                    fontSize: 20.0,
                                    fontFamily: 'InstrumentSans',
                                    fontWeight: FontWeight.w400,
                                    foreground: Paint()
                                      ..style = PaintingStyle.stroke
                                      ..strokeWidth = 1
                                      ..color = Colors.grey,
                                  ),
                                ),

                                // ข้อความหลัก
                                Text(
                                  'Login to your account',
                                  style: TextStyle(
                                    fontSize: 20.0,
                                    color: Color.fromARGB(255, 112, 109, 109),
                                    fontFamily: 'InstrumentSans',
                                    fontWeight: FontWeight.w400,
                                    shadows: [
                                      Shadow(
                                        color: Colors.grey.withOpacity(0.5),
                                        offset: Offset(2, 2),
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),

                              ],
                            ),

                            const SizedBox(height: 60),

                            /// Email
                            text_field_login(
                              controller: emailController,
                              hintText: 'Email Address',
                              validator: (value) {
                                if (value == null ||
                                    value.trim().isEmpty ||
                                    !value.trim().contains("@")) {
                                  return "กรุณาตรวจสอบ Email";
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 15),

                            /// Password
                            text_field_login(
                              controller: passwordController,
                              hintText: 'Password',
                              isPassword: true,
                              validator: (value) {
                                if (value == null ||
                                    value.trim().isEmpty ||
                                    value.trim().length < 6) {
                                  return "กรุณาตรวจสอบ Password";
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 10),

                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  Navigator.of(context).push(Reset_Password_Page.route());
                                },
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontFamily: 'NotoSansThai',
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 50),

                            SizedBox(
                              width: MediaQuery.of(context).size.width / 2.5,
                              child: button_icon(
                                  name: 'Log in',
                                  name_size: 16,
                                  icon: Icons.arrow_forward_sharp,
                                  icon_size: 20,
                                  onPressed: loginUser
                              ),

                            ),

                            SizedBox(height: 15),

                            GestureDetector(
                              onTap: (){
                                Navigator.of(context).push(SignupPage.route());
                              },
                              child: RichText(
                                  text: TextSpan(
                                    text: 'Don\'t have an account? ',
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontFamily: 'InstrumentSans',
                                      fontWeight: FontWeight.w500,
                                      color: const Color.fromARGB(255, 112, 109, 109),
                                      shadows: [
                                        Shadow(
                                          color: Colors.grey.withOpacity(0.4),
                                          offset: const Offset(1, 1),
                                          blurRadius: 3.0,
                                        ),
                                      ],
                                    ),
                                    children: [
                                      TextSpan(
                                        text: 'Sign up here',
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontFamily: 'InstrumentSans',
                                          fontWeight: FontWeight.w700,
                                          shadows: [
                                            Shadow(
                                              color: Colors.grey.withOpacity(0.4),
                                              offset: const Offset(1, 1),
                                              blurRadius: 3.0,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                              ),
                            ),

                            SizedBox(height: 60),

                            // เตือน มีข้อมูลที่ยังค้างอยู่ในเครื่อง
                            if (_pending.hasPending) ...[
                              Container(
                                key: _bannerKey,
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 15),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  // ถูกบล็อก >> กรอบสีแดง
                                  color: _blocked
                                      ? const Color(0xFFFFEBEE)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _blocked
                                        ? Colors.red
                                        : Colors.grey.shade400,
                                    width: _blocked
                                        ? 2
                                        : 1,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [

                                    // ส่วนข้อความ
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(15, 15, 15, 5),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [

                                          // ถูกบล็อก >> บอกเหตุผลเป็นสีแดง
                                          if (_blocked) ...[
                                            const Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Icon(Icons.error_outline, color: Colors.red, size: 20),
                                                SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    'ไม่สามารถเข้าสู่ระบบด้วยอีเมลนี้ได้\n',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w700,
                                                      fontFamily: 'NotoSansThai',
                                                      color: Colors.red,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],

                                          Text(
                                            'พบข้อมูลที่ยังไม่ได้ส่งไปยังระบบ ${_pending.count} รายการ (สร้างข้อมูลขณะไม่มีสัญญาณอินเทอร์เน็ต)',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              fontFamily: 'NotoSansThai',
                                            ),
                                          ),

                                          const SizedBox(height: 5),

                                          Text.rich(
                                            TextSpan(
                                              text: 'เป็นข้อมูลที่สร้างโดย: ',
                                              children: [
                                                TextSpan(
                                                  text: _pending.ownerLabel,
                                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                                ),
                                              ],
                                            ),
                                            style: const TextStyle(fontSize: 14, fontFamily: 'NotoSansThai'),
                                          ),

                                          const SizedBox(height: 15),

                                          Text(
                                            '•  ถ้าต้องการส่งข้อมูลเข้าระบบ: กรุณาเข้าสู่ระบบด้วย${_pending.loginHint} โดยระบบจะส่งข้อมูลอัตโนมัติ',
                                            style: const TextStyle(fontSize: 14, fontFamily: 'NotoSansThai'),
                                          ),

                                          const SizedBox(height: 5),

                                          const Text(
                                            '•  ถ้าไม่ต้องการส่งข้อมูลเข้าระบบ: กดปุ่มล้างข้อมูล โดยข้อมูลนี้จะหายถาวรไม่สามารถกู้คืนได้',
                                            style: TextStyle(fontSize: 14, fontFamily: 'NotoSansThai'),
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(height: 20),

                                    // ปุ่ม ล้างข้อมูล
                                    SizedBox(
                                      width: double.infinity,
                                      height: 45,
                                      child: TextButton(
                                        onPressed: _confirmDiscardPending,
                                        child: Text(
                                          'ล้างข้อมูล',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'NotoSansThai',
                                            color: Colors.white,
                                          ),
                                        ),
                                        style: ButtonStyle(
                                          backgroundColor: MaterialStateProperty.resolveWith<Color>(
                                                (Set<MaterialState> states) {
                                              if (states.contains(MaterialState.hovered) || states.contains(MaterialState.pressed)) {
                                                return Colors.grey;
                                              }
                                              return Color(0xFF18181C);
                                            },
                                          ),
                                          shape: MaterialStateProperty.all<RoundedRectangleBorder>(
                                            RoundedRectangleBorder(
                                              borderRadius: BorderRadius.only(
                                                bottomRight: Radius.circular(10),
                                                bottomLeft: Radius.circular(10),
                                              ),
                                            ),
                                          ),
                                          fixedSize: MaterialStateProperty.all(Size(350, 45)),
                                        ),
                                      ),
                                    ),

                                  ],
                                ),
                              ),
                            ],

                          ],
                        ),
                      ),
                    ),
                  ),

                  /// Loading
                  if (state is AuthLoading)
                    Container(
                      color: Colors.black26,
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),

                ],
              );

            }
        ),
      ),
    );
  }
}