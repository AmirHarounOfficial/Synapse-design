import 'package:lucide_icons/lucide_icons.dart';

import '../../core/widgets/schookeep_bottom_nav.dart';

/// Bottom-nav tabs for the nurse. The School tab (`/nurse/school`) holds the
/// work of running the school; health reports are reachable from Home.
const nurseTabs = <SchooKeepTab>[
  SchooKeepTab(icon: LucideIcons.home, label: 'Home', arLabel: 'الرئيسية', route: '/nurse/dashboard'),
  SchooKeepTab(icon: LucideIcons.users, label: 'Students', arLabel: 'الطلاب', route: '/nurse/students'),
  SchooKeepTab(icon: LucideIcons.pill, label: 'Medications', arLabel: 'الأدوية', route: '/nurse/medications'),
  SchooKeepTab(icon: LucideIcons.stethoscope, label: 'Clinic', arLabel: 'العيادة', route: '/nurse/clinic'),
  SchooKeepTab(icon: LucideIcons.school, label: 'School', arLabel: 'المدرسة', route: '/nurse/school'),
];
