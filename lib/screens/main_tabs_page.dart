import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'planner/plan_list_screen.dart';
import 'settings_screen.dart';
import 'about_screen.dart';
import 'learn/learn_list_screen.dart';
import '../config/ai_config.dart';
import 'ai/ai_idea_screen.dart';
import 'ai/ai_debug_screen.dart';
import '../widgets/floating_nav_wrapper.dart';

class MainTabsPage extends StatefulWidget {
  final int initialIndex;
  const MainTabsPage({super.key, this.initialIndex = 0});

  @override
  State<MainTabsPage> createState() => _MainTabsPageState();
}

class _MainTabsPageState extends State<MainTabsPage> {
  late int _selectedIndex = widget.initialIndex;
  // Track tab navigation history so system back goes to the previous tab
  // instead of exiting the app when at the root of the current tab.
  final List<int> _tabHistory = <int>[];

  late final List<Widget> _pages = [
    HomeScreen(onSelectTab: (i) => _onItemTapped(i)),
    if (kAiIdeasEnabled) const AiIdeaScreen(),
    const PlanListScreen(),
    const LearnListScreen(),
    const SettingsScreen(),
    const AboutScreen(),
  ];

  void _onItemTapped(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _tabHistory.add(_selectedIndex);
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Long-press anywhere on current tab body to open the hidden AI debug screen.
    return WillPopScope(
      onWillPop: () async {
        // If there is a route to pop (e.g., detail page), allow default pop.
        final rootNavigator = Navigator.of(context);
        if (rootNavigator.canPop()) {
          return true;
        }
        // Otherwise, if we have tab history, go back to the previous tab.
        if (_tabHistory.isNotEmpty) {
          setState(() => _selectedIndex = _tabHistory.removeLast());
          return false; // handled; don't exit app
        }
        // As a final guard, if not on the Home tab, go to Home instead of exit.
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          return false;
        }
        // Default: prevent accidental exit per request.
        return false;
      },
      child: Scaffold(
        extendBody: true,
        body: GestureDetector(
          onLongPress: () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const AiDebugScreen()));
          },
          child: IndexedStack(index: _selectedIndex, children: _pages),
        ),
        bottomNavigationBar: FloatingNavWrapper(
          selectedIndex: _selectedIndex,
          onSelected: _onItemTapped,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined),
              selectedIcon: Icon(Icons.space_dashboard_rounded),
              label: 'Home',
            ),
            if (kAiIdeasEnabled)
              const NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome),
                label: 'AI Ideas',
              ),
            const NavigationDestination(
              icon: Icon(Icons.view_timeline_outlined),
              selectedIcon: Icon(Icons.view_timeline),
              label: 'Plans',
            ),
            const NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Learn',
            ),
            const NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune),
              label: 'Settings',
            ),
            const NavigationDestination(
              icon: Icon(Icons.help_center_outlined),
              selectedIcon: Icon(Icons.help_center),
              label: 'About',
            ),
          ],
        ),
      ),
    );
  }
}
