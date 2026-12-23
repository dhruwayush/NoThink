import 'package:flutter/material.dart';
import '../widgets/common.dart';
import 'insights_tab.dart';
import 'library_tab.dart';
import 'recall_tab.dart';

/// The app's three main sections.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  void _select(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back returns to the first tab before leaving the app.
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: SafeArea(
          child: ContentWidth(
            child: IndexedStack(
              index: _tab,
              children: const [RecallTab(), LibraryTab(), InsightsTab()],
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.search), label: 'Recall'),
            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(Icons.bookmarks),
              label: 'Saved',
            ),
            NavigationDestination(icon: Icon(Icons.insights), label: 'Insights'),
          ],
        ),
      ),
    );
  }
}
