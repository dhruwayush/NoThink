import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/android_bridge.dart';
import '../../logic/quick_add.dart';
import '../providers/decision_provider.dart';
import '../providers/device_providers.dart';
import '../providers/lock_provider.dart';
import '../providers/memory_provider.dart';
import '../widgets/common.dart';
import 'insights_tab.dart';
import 'library_tab.dart';
import 'memory_form_screen.dart';
import 'recall_detail_screen.dart';
import 'recall_tab.dart';

/// The app's three main sections. Also handles being opened from the home
/// screen widget, a notification or another app's share menu.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  final _recallKey = GlobalKey<RecallTabState>();
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The first frame has to exist before another screen can open on top.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(androidBridgeProvider).listen(_handleLaunchAction);
      _handleLaunchAction();
      ref.read(reminderServiceProvider).listen(_openItem);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // It may be a different part of the day by now.
    if (state != AppLifecycleState.resumed) return;
    ref.invalidate(nowProvider);
    _handleLaunchAction();
  }

  void _select(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  Future<void> _handleLaunchAction() async {
    // Waits for the lock, or the microphone would start behind it. This runs
    // again when the app comes to the front and when it's unlocked.
    if (!isAppShown || ref.read(lockProvider)) return;
    final action = await ref.read(androidBridgeProvider).takeLaunchAction();
    if (action == null || !mounted) return;
    switch (action.type) {
      case LaunchActionType.open:
        await _openItem(action.value);
      case LaunchActionType.share:
        // "Gate code is 4821" fills in both fields.
        final entry = parseQuickAdd(action.value);
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MemoryFormScreen(
            initialPrompt: entry?.prompt ?? action.title,
            initialMemory: entry?.answer ?? action.value,
          ),
        ));
      case LaunchActionType.search || LaunchActionType.voice:
        Navigator.of(context).popUntil((route) => route.isFirst);
        _select(0);
        final recall = _recallKey.currentState;
        action.type == LaunchActionType.voice ? recall?.startVoice() : recall?.focusSearch();
    }
  }

  Future<void> _openItem(String id) async {
    final decisions = await ref.read(decisionsProvider.future);
    final memories = await ref.read(memoriesProvider.future);
    final Object? item =
        decisions.where((d) => d.id == id).firstOrNull ?? memories.where((m) => m.id == id).firstOrNull;
    if (!mounted) return;
    if (item == null) return showMessage(context, 'That item has been deleted');
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RecallDetailScreen(item: item)));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(widgetSyncProvider);
    ref.watch(reminderSyncProvider);
    ref.listen(lockProvider, (_, isLocked) {
      // The search box can't get the focus until the lock screen is gone.
      if (!isLocked) WidgetsBinding.instance.addPostFrameCallback((_) => _handleLaunchAction());
    });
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
              children: [RecallTab(key: _recallKey), const LibraryTab(), const InsightsTab()],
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
