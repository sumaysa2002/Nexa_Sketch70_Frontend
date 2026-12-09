import 'dart:async';

import 'package:nexa_sketch/export.dart';
import 'package:nexa_sketch/features/widgets/session_expiry_banner.dart';

class Admin_Home_Page extends StatefulWidget {

  static MaterialPageRoute route() => MaterialPageRoute(
    builder: (context) => const Admin_Home_Page(),
  );

  const Admin_Home_Page({super.key});

  @override
  State<Admin_Home_Page> createState() => _Admin_Home_PageState();
}

class _Admin_Home_PageState extends State<Admin_Home_Page> {

  // ค้นหา
  String _searchQuery = '';
  final _searchController = TextEditingController();

  // เช็คอินเทอร์เน็ต
  bool _isOnline = true;


  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<SyncResult>? _syncedSub;

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _syncedSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }


  @override
  void initState() {
    super.initState();

    /// ดึงข้อมูลโครงการ
    final authState = context.read<AuthCubit>().state;
    if (authState is AuthLoggedIn) {
      final token = authState.userModel.token;

      AuthRemoteRepository().getAllUsers(token: token).catchError((_) {});

      // โหลดรายการโครงการ
      context.read<TaskCubit>().getAllProjects(token: token);

      context.read<AuthCubit>().syncPendingUser(token: token).catchError((_) {});

      // sync เสร็จและมีข้อมูลขึ้น server >> โหลดรายการโครงการใหม่
      _syncedSub = SyncService.instance.onSynced.listen((_) {
        if (mounted) context.read<TaskCubit>().getAllProjects(token: token);
      });

      // เช็คสถานะ internet
      Connectivity().checkConnectivity().then((result) {
        if (mounted) {
          setState(() {
            _isOnline = result.contains(ConnectivityResult.wifi) ||
                result.contains(ConnectivityResult.mobile);
          });
        }
      });

      // การเปลี่ยนแปลง internet >> อัปเดตแค่สถานะบนหน้าจอ
      _connectivitySub = Connectivity().onConnectivityChanged.listen((data) {
        final online = data.contains(ConnectivityResult.wifi) ||
            data.contains(ConnectivityResult.mobile);
        if (mounted) setState(() => _isOnline = online);
      });

    }
  }


  @override
  Widget build(BuildContext context) {
    return BlocListener<TaskCubit, TaskState>(
      listenWhen: (_, state) => kDebugMode && state is GetProjectsSuccess,
      listener: (_, __) => TaskLocalRepository().printAllProjects(),
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                BlocBuilder<AuthCubit, AuthState>(
                  builder: (context, state) {
                    if (state is AuthLoggedIn) {
                      final user = state.userModel;
                      return Expanded(
                        child: Column(
                          children: [

                            /// ส่วนหัว
                            Container(
                              width: double.infinity,
                              height: 160 + MediaQuery.paddingOf(context).top,
                              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                              decoration: const BoxDecoration(
                                color: Color(0xFF18181C),
                                image: DecorationImage(
                                  image: AssetImage('assets/images/home_bg_4.png'),
                                  fit: BoxFit.cover,
                                ),
                              ),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(90, 0, 0, 0),
                                  child: Row(
                                    children: [

                                      /// รูปโปรไฟล์
                                      // วงชั้นนอก
                                      Container(
                                        padding: const EdgeInsets.all(20), // ระยะห่างระหว่างวงนอกกับรูป
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: const Color(0x8018181C),
                                            width: 2,
                                          ),
                                        ),

                                        // รูป + จุดสถานะ
                                        child: Stack(
                                          children: [
                                            Container(
                                              width: 80.0,
                                              height: 80.0,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: user.profileImg != null ? Colors.grey.shade800 : Colors.white,
                                                  width: 3.0,
                                                ),
                                                color: user.profileImg != null ? null : Colors.grey.shade200,
                                              ),
                                              child: user.profileImg != null
                                                  ? CircleAvatar(
                                                radius: 35,
                                                backgroundImage: NetworkImage(
                                                  SecureImage.profileUrl(user.profileImg),
                                                  headers: SecureImage.authHeaders,
                                                ),
                                              )
                                                  : const Icon(Icons.person_outline, size: 50, color: Colors.grey),
                                            ),

                                            // จุดสถานะออนไลน์
                                            Positioned(
                                              bottom: 5,
                                              right: 4,
                                              child: Container(
                                                width: 16,
                                                height: 16,
                                                decoration: BoxDecoration(
                                                  color: _isOnline
                                                      ? const Color(0xFF70FB54)
                                                      : Colors.red,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(color: Colors.grey.shade800, width: 3.0),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      const SizedBox(width: 20),

                                      Flexible(
                                        child: SizedBox(
                                          width: 280,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [

                                              w_text_thai_notosansthai(
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                name: "${user.titleName} ${user.firstName} ${user.lastName}",
                                                fontWeight: FontWeight.w700,
                                                font_Size: 22,
                                                color: Color(0xFF18181C),
                                              ),

                                              const SizedBox(height: 10),

                                              w_text_thai_notosansthai(
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                name: (user.jobDepartment == null || user.jobDepartment!.isEmpty)
                                                    ? "ไม่ทราบสังกัดหน่วยงาน"
                                                    : user.jobDepartment!,
                                                font_Size: 16,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.grey.shade800,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            /// Body
                            Expanded(
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.topCenter,
                                children: [

                                  Positioned.fill(
                                    child: Container(
                                      width: double.infinity,
                                      color: Colors.white,
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(15, 10, 15, 20),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.start,
                                          children: [

                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                                              child: Row(
                                                children: [

                                                  /// ค้นหา
                                                  Expanded(
                                                    child: TextField(
                                                      controller: _searchController,
                                                      onChanged: (value) {
                                                        setState(() {
                                                          _searchQuery = value.toLowerCase();
                                                        });
                                                      },
                                                      style: const TextStyle(
                                                        fontFamily: 'NotoSansThai',
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w500,
                                                        color: Color(0xFF18181C),
                                                      ),
                                                      decoration: InputDecoration(
                                                        hintText: "ค้นหาชื่อโครงการ",
                                                        hintStyle: const TextStyle(
                                                          fontFamily: 'NotoSansThai',
                                                          fontSize: 14,
                                                          color: Colors.grey,
                                                        ),
                                                        prefixIcon: const Icon(Icons.search, color: Colors.grey),
                                                        filled: true,
                                                        fillColor: Colors.grey.shade100,
                                                        contentPadding: const EdgeInsets.symmetric(
                                                            horizontal: 16, vertical: 10),
                                                        border: OutlineInputBorder(
                                                          borderRadius: BorderRadius.circular(50),
                                                          borderSide: BorderSide.none,
                                                        ),
                                                      ),
                                                    ),
                                                  ),

                                                  const SizedBox(width: 10),

                                                  GestureDetector(
                                                    onTap: () async {
                                                      await Navigator.of(context).push(Create_New_Project_Page.route());
                                                      if (!mounted) return;
                                                      final authState = context.read<AuthCubit>().state;
                                                      if (authState is AuthLoggedIn) {
                                                        context.read<TaskCubit>().getAllProjects(token: authState.userModel.token);
                                                      }
                                                    },
                                                    child: Container(
                                                      width: 50, height: 50,
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFF18181C),
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                      child: const Icon(
                                                          Icons.add_sharp,
                                                          color: Colors.white,
                                                          size: 20
                                                      ),
                                                    ),
                                                  ),

                                                  const SizedBox(width: 8),

                                                  /// ประวัติการลบโครงการ
                                                  SizedBox(
                                                    height: 50,
                                                    child: ElevatedButton.icon(
                                                      onPressed: () async {
                                                        await Navigator.of(context).push(Deleted_Projects_Page.route());
                                                        if (!mounted) return;
                                                        final authState = context.read<AuthCubit>().state;
                                                        if (authState is AuthLoggedIn) {
                                                          context.read<TaskCubit>().getAllProjects(token: authState.userModel.token);
                                                        }
                                                      },
                                                      icon: const Icon(
                                                          Icons.restore,
                                                          size: 18,
                                                          color: Colors.white
                                                      ),
                                                      label: const Text(
                                                        "ประวัติการลบโครงการ",
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontFamily: 'NotoSansThai',
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: const Color(0xFF18181C),
                                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius: BorderRadius.circular(12),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),

                                            // แถบเตือน: รอบการใช้งานระบบ (session)
                                            const SessionExpiryBanner(),

                                            Expanded(
                                              child: BlocBuilder<TaskCubit, TaskState>(
                                                builder: (context, state) {

                                                  // loading
                                                  if (state is ProjectLoading) {
                                                    return const Center(
                                                      child: CircularProgressIndicator(color: Color(0xFF18181C)),
                                                    );
                                                  }

                                                  // error
                                                  if (state is ProjectError) {
                                                    return Center(
                                                      child: Text(
                                                        state.error,
                                                        style: const TextStyle(
                                                          fontFamily: 'NotoSansThai',
                                                          color: Colors.red,
                                                        ),
                                                      ),
                                                    );
                                                  }

                                                  /// รายชื่อโครงการ
                                                  if (state is GetProjectsSuccess) {

                                                    // ไม่มีโครงการ
                                                    if (state.projects.isEmpty) {
                                                      return Center(
                                                        child: Column(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.folder_copy_rounded,
                                                                size: 64, color: Colors.grey.shade300),
                                                            const SizedBox(height: 12),
                                                            Text(
                                                              'ไม่มีโครงการในระบบ',
                                                              style: TextStyle(
                                                                fontFamily: 'NotoSansThai',
                                                                fontSize: 16,
                                                                color: Colors.grey,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    }

                                                    if (state is GetProjectsSuccess) {

                                                      // กรองตาม _searchQuery (การค้นหา)
                                                      final filtered = state.projects.where((pj) {
                                                        if (_searchQuery.isEmpty) return true;
                                                        final nameMatch = pj.projectName.toLowerCase().contains(_searchQuery);
                                                        final provinceMatch = (pj.province ?? '').toLowerCase().contains(_searchQuery);
                                                        return nameMatch || provinceMatch;
                                                      }).toList();

                                                      if (filtered.isEmpty) {
                                                        return const Center(
                                                          child: Text(
                                                            'ไม่พบโครงการที่ค้นหา',
                                                            style: TextStyle(
                                                              fontFamily: 'NotoSansThai',
                                                              fontSize: 16,
                                                              color: Colors.grey,
                                                            ),
                                                          ),
                                                        );
                                                      }

                                                      return ListView.builder(
                                                        padding: const EdgeInsets.only(bottom: 20),
                                                        itemCount: filtered.length,
                                                        itemBuilder: (context, index) {
                                                          final pj = filtered[index];
                                                          return List_Project_Card(
                                                            userRole:    pj.userRole,
                                                            projectName: pj.projectName,
                                                            startDate:   pj.projectStartDate != null
                                                                ? DateTime.parse(pj.projectStartDate!)
                                                                : DateTime.now(),
                                                            endDate:     pj.projectEndDate != null
                                                                ? DateTime.parse(pj.projectEndDate!)
                                                                : DateTime.now(),
                                                            provinces:   pj.province != null
                                                                ? pj.province!.split(', ')
                                                                : [],
                                                            onTap: () {
                                                              Navigator.of(context).push(
                                                                Admin_Project_Detail_Editor_Page.route(pj),
                                                              );
                                                            },
                                                          );
                                                        },
                                                      );
                                                    }
                                                  }

                                                  return const SizedBox.shrink();
                                                },
                                              ),
                                            ),


                                          ],
                                        ),
                                      ), // placeholder content
                                    ),
                                  ),

                                ],
                              ),
                            ),

                          ],
                        ),
                      );
                    }
                    return const Center(child: CircularProgressIndicator());
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}