import 'package:cargo_setu/company/company_controller.dart';
import 'package:cargo_setu/company/no_company_screen.dart';
import 'package:cargo_setu/dashboard/dashboard.dart';
import 'package:cargo_setu/document_designs/documents_home_screen.dart';
import 'package:cargo_setu/profile/profile_screen.dart';
import 'package:cargo_setu/profile/widgets/mobile_needs_update.dart';
import 'package:cargo_setu/marketplace/screens/marketplace_hub_screen.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Main dashboard shell with bottom navigation bar.
///
/// Bottom nav tabs: Home, Documents, Loads, Profile
/// Gates access: if user has no company, shows [NoCompanyScreen] instead.
class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key});

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    const DashboardScreen(),
    const DocumentsHomeScreen(),
    const MarketplaceHubScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _initCompanyCheck();
    // Deferred: the profile controller's Rx values are shared with other screens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) MobileNeedsUpdatePrompt.checkAfterLogin(context);
    });
  }

  void _initCompanyCheck() {
    final companyCtrl = Get.put(CompanyController());
    companyCtrl.fetchCurrentCompany();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<CompanyController>(
      init: Get.find<CompanyController>(),
      builder: (companyCtrl) {
        return Obx(() {
          // Company check gate: the session's companyId (set for every staff
          // account at login, regardless of role/permissions) is the source of
          // truth for "does this account belong to a company" — not
          // companyCtrl.hasCompany, which depends on a COMPANY_READ-gated fetch
          // that 403s for roles like DRIVER even when they do belong to one.
          final session = Get.find<SessionService>();
          if (session.currentCompanyId.value == null && !companyCtrl.isLoading.value) {
            return const NoCompanyScreen();
          }

          return Scaffold(
            body: IndexedStack(
              index: _currentIndex,
              children: _pages,
            ),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFF1F5F9), width: 1),
                ),
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  backgroundColor: Colors.white,
                  indicatorColor: const Color(0xFFD0E3FB),
                  surfaceTintColor: Colors.white,
                  elevation: 0,
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      );
                    }
                    return const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF64748B),
                    );
                  }),
                  iconTheme: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return const IconThemeData(
                        size: 22,
                        color: Color(0xFF0F172A),
                      );
                    }
                    return const IconThemeData(
                      size: 22,
                      color: Color(0xFF64748B),
                    );
                  }),
                ),
                child: NavigationBar(
                  height: 65,
                  selectedIndex: _currentIndex,
                  onDestinationSelected: (index) {
                    setState(() {
                      _currentIndex = index;
                    });
                  },
                  destinations: [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: 'Home'.tr,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.description_outlined),
                      selectedIcon: Icon(Icons.description),
                      label: 'Documents'.tr,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.local_shipping_outlined),
                      selectedIcon: Icon(Icons.local_shipping),
                      label: 'Loads'.tr,
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: 'Profile'.tr,
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }
}
