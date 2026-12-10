import 'package:lucide_icons/lucide_icons.dart';

import '../../core/widgets/schookeep_bottom_nav.dart';

/// Bottom-nav tabs of the parent app.
const parentAppTabs = <SchooKeepTab>[
  SchooKeepTab(icon: LucideIcons.home, label: 'Home', arLabel: 'الرئيسية', route: '/parent/app/home'),
  SchooKeepTab(icon: LucideIcons.heart, label: 'Health', arLabel: 'الصحة', route: '/parent/app/health'),
  SchooKeepTab(icon: LucideIcons.pill, label: 'Meds', arLabel: 'الأدوية', route: '/parent/app/medications'),
  SchooKeepTab(icon: LucideIcons.qrCode, label: 'Pickup', arLabel: 'الاستلام', route: '/parent/app/pickups'),
  SchooKeepTab(icon: LucideIcons.messageCircle, label: 'Chat', arLabel: 'المحادثة', route: '/parent/app/chat'),
];
