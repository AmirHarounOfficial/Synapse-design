import 'package:lucide_icons/lucide_icons.dart';

import '../../core/widgets/schookeep_bottom_nav.dart';

/// Bottom-nav tabs for the bus driver. `/bus/route` is the driver's home.
const busTabs = <SchooKeepTab>[
  SchooKeepTab(icon: LucideIcons.bus, label: 'Route', arLabel: 'المسار', route: '/bus/route'),
  SchooKeepTab(icon: LucideIcons.qrCode, label: 'Hand-over', arLabel: 'التسليم', route: '/bus/handover'),
  SchooKeepTab(icon: LucideIcons.messageSquare, label: 'Messages', arLabel: 'الرسائل', route: '/bus/messages'),
  SchooKeepTab(icon: LucideIcons.settings, label: 'Settings', arLabel: 'الإعدادات', route: '/bus/settings'),
];
