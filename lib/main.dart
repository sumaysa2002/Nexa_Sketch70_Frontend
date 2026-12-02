import 'package:http/http.dart' as http;
import 'package:nexa_sketch/export.dart';

void main() {
  http.runWithClient(_bootstrap, () => SessionAwareClient());
}

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ),
  );

  Hive.registerAdapter(SavedDrawingAdapter());

  await Hive.openBox<SavedDrawing>('drawings_field');
  await Hive.openBox<SavedDrawing>('drawings_note');
  await Hive.openBox<SavedDrawing>('drawings_field_edit');
  await Hive.openBox<SavedDrawing>('drawings_note_edit');

  // sync ข้อมูล offline อัตโนมัติเมื่อเน็ตกลับมา / แอปกลับมา foreground
  SyncService.instance.start();

  runApp(MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AuthCubit()),
        BlocProvider(create: (_) => TaskCubit()),
        BlocProvider(create: (_) => PointTaskCubit()),
      ],
      child: const MyApp()
  ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {

  @override
  void initState(){
    super.initState();
    context.read<AuthCubit>().getUserData();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nexa Sketch',
      theme: ThemeData(
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: Colors.black,
          selectionHandleColor: Colors.black,
          selectionColor: Color(0x33000000),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0xFF18181C),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: Colors.grey[900],
          contentTextStyle: const TextStyle(
            fontFamily: 'NotoSansThai',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          behavior: SnackBarBehavior.fixed,
        ),
        useMaterial3: true,
      ),

      /// splash >> login >> otp >> home
      home: const SplashPage(),
    );
  }
}

/// Login แยกตาม status ของ User
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (previous, current) => current is AuthInitial,
      listener: (context, state) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      },
      child: BlocBuilder<AuthCubit, AuthState>(
        buildWhen: (previous, current) {
          return current is AuthLoggedIn || current is AuthInitial;
        },
        builder: (context, state) {

          if (state is AuthLoggedIn) {
            final userStatus = state.userModel.status;
            // admin
            if (userStatus == 'admin') return BlocProvider(
              create: (_) => BottomNavCubit(),
              child: const AdminMainWrapper(),
            );
            // user
            if (userStatus == 'user') return BlocProvider(
              create: (_) => BottomNavCubit(),
              child: const UserMainWrapper(),
            );
            // null
            return BlocProvider(
              create: (_) => BottomNavCubit(),
              child: const NullUserMainWrapper(),
            );
          }

          if (state is AuthLoading) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          return const LoginPage();
        },
      ),
    );
  }
}