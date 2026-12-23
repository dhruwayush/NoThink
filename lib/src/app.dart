import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/device_providers.dart';
import 'presentation/providers/lock_provider.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/lock_screen.dart';

class NoThinkApp extends ConsumerStatefulWidget {
  const NoThinkApp({super.key});

  @override
  ConsumerState<NoThinkApp> createState() => _NoThinkAppState();
}

class _NoThinkAppState extends ConsumerState<NoThinkApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Before MaterialApp adds its own, so the back button gets here first.
    WidgetsBinding.instance.addObserver(this);
    // Android can only ask for a fingerprint once the app is on screen. If it
    // isn't yet, didChangeAppLifecycleState asks instead.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isAppShown) ref.read(lockProvider.notifier).appShown();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(lockProvider.notifier);
    if (state == AppLifecycleState.resumed) lock.appShown();
    // "inactive" isn't enough: pulling down the notifications causes it too.
    if (state == AppLifecycleState.paused) lock.appHidden();
  }

  @override
  Future<bool> didPopRoute() async {
    if (!ref.read(lockProvider)) return false;
    // Leave, rather than closing screens behind the lock.
    SystemNavigator.pop().ignore();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = ref.watch(lockProvider);
    ref.watch(screenPrivacyProvider);
    return MaterialApp(
      title: 'NoThink',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const HomeScreen(),
      // The screens stay alive behind the lock, so nothing half-written is lost.
      builder: (context, child) => Stack(
        children: [
          ExcludeFocus(excluding: isLocked, child: Offstage(offstage: isLocked, child: child)),
          if (isLocked) const LockScreen(),
        ],
      ),
    );
  }
}
