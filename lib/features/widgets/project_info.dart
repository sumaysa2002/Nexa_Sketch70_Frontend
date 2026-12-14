import 'package:nexa_sketch/export.dart';

/// ── popup แสดงรายละเอียดโครงการ ──────────────
Future<void> showProjectInfoSheet(BuildContext context, ProjectModel project) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ProjectInfoSheet(project: project),
  );
}

class _ProjectInfoSheet extends StatelessWidget {
  final ProjectModel project;

  const _ProjectInfoSheet({required this.project});

  // ค่าว่าง / null >> '-'
  String _text(String? value) {
    final v = value?.trim() ?? '';
    return v.isEmpty ? '-' : v;
  }

  @override
  Widget build(BuildContext context) {
    final pj = project;

    final gsd = pj.gsdNum == null
        ? '-'
        : '${pj.gsdNum} ${pj.gsdUnit ?? ''}'.trim();

    // เวลาที่สร้าง
    final created = DateTime.tryParse(pj.projectTimeCreated ?? '')?.toLocal();

    final items = <(IconData, String, String)>[

      (Icons.tag_rounded,            'ID โครงการ',           _text(pj.nameProjectId)),
      (Icons.description_outlined,   'รายละเอียดโครงการ',      _text(pj.projectDetails)),
      (Icons.location_on_rounded,    'พื้นที่โครงการ',           _text(pj.province)),
      (Icons.sensors_rounded,        'Sensor',              _text(pj.sensor)),
      (Icons.straighten_rounded,     'Ground Sample Distance (GSD)', gsd),
      (Icons.satellite_alt,          'วิธีการรังวัดหลัก',         _text(pj.surveyMain)),
      (Icons.architecture,           'วิธีการรังวัดย่อย',         _text(pj.surveySub)),
      (Icons.calendar_today_rounded, 'ช่วงการสำรวจ',          '${displayDate(pj.projectStartDate)}  -  ${displayDate(pj.projectEndDate)}', ),
      (Icons.sticky_note_2_outlined, 'หมายเหตุเพิ่มเติม',        _text(pj.projectNote)),
      (Icons.schedule_rounded,       'วันที่สร้างโครงการ',       displayDate(created)),

    ];

    /// Dialog แสดงข้อมูล
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 50, vertical: 50),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [

          const SizedBox(height: 24),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: w_text_thai_notosansthai(
              name: pj.projectName,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              font_Size: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 16),

          const Divider(height: 1),

          // รายการข้อมูล
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(10, 20, 10, 0),
              child: Column(
                children: [
                  for (final (icon, label, value) in items)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: _DetailItem(
                          icon: icon,
                          label: label,
                          value: value
                      ),
                    ),
                ],
              ),
            ),
          ),

          Container(
            width: double.infinity,
            height: 10,
            color: Colors.white,
          ),

          // ปุ่มปิด
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: SizedBox(
              width: double.infinity,
              height: 45,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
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
                        bottomRight: Radius.circular(30),
                        bottomLeft: Radius.circular(30),
                      ),
                    ),
                  ),
                  fixedSize: MaterialStateProperty.all(Size(350, 45)),
                ),
                child: const Text(
                  'ปิด',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'NotoSansThai',
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        /// ICON
        Container(
          width: 35,
          height: 35,
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
              icon,
              color: Colors.black54,
              size: 18
          ),
        ),

        const SizedBox(width: 12),

        /// label + value
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  fontFamily: 'NotoSansThai',
                  color: Color(0xFF707078),
                ),
              ),

              const SizedBox(height: 2),

              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'NotoSansThai',
                  color: Color(0xFF24252A),
                ),
              ),

            ],
          ),
        ),
      ],
    );
  }
}