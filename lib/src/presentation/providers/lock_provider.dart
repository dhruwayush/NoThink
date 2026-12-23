import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/device_auth.dart';
import 'device_providers.dart';
import 'settings_provider.dart';

final deviceAuthProvider = Provider<DeviceAuth>((ref) => DeviceAuth());

/// Whether the app is locked right now.
final lockProvider = StateNotifierProvider<LockController, bool>((ref) => LockController(ref));

class LockController extends StateNotifier<bool> {
  /// Long enough to copy something into another app and come back.
  static const allowedAbsence = Duration(seconds: 30);

  final Ref _ref;
  DateTime? _leftAt;
  bool _isAsking = false;
  bool _hasAsked = false;

  LockController(this._ref) : super(_ref.read(settingsProvider).appLock);

  void appHidden() {
    _leftAt ??= _ref.read(clockProvider)();
    // On some phones the PIN screen itself hides the app. Don't ask twice then.
    if (!_isAsking) _hasAsked = false;
  }

  void appShown() {
    final leftAt = _leftAt;
    _leftAt = null;
    if (leftAt != null && _ref.read(settingsProvider).appLock) {
      final absence = _ref.read(clockProvider)().difference(leftAt);
      // Negative if the phone's clock was set back.
      if (absence.isNegative || absence > allowedAbsence) state = true;
    }
    // Only once by itself, or cancelling would bring it straight back.
    if (state && !_hasAsked) unlock();
  }

  Future<void> unlock() async {
    if (_isAsking || !state) return;
    _hasAsked = true;
    switch (await _confirm('Unlock NoThink')) {
      case AuthResult.confirmed:
        state = false;
      case AuthResult.notSetUp:
        // Removing the phone's screen lock takes the PIN, so its owner did it.
        // Staying locked would shut them out for good.
        _ref.read(settingsProvider.notifier).setAppLock(false);
        state = false;
      case AuthResult.failed:
        break;
    }
  }

  /// Turns the lock on or off once the user has shown it's them.
  Future<AuthResult> setEnabled(bool enabled) async {
    final result = await _confirm(enabled ? 'Turn on the lock' : 'Turn off the lock');
    if (result == AuthResult.confirmed) _ref.read(settingsProvider.notifier).setAppLock(enabled);
    return result;
  }

  Future<AuthResult> _confirm(String reason) async {
    if (_isAsking) return AuthResult.failed;
    _isAsking = true;
    try {
      final result = await _ref.read(deviceAuthProvider).confirm(reason);
      // Time spent on the PIN screen doesn't count as being away.
      if (result == AuthResult.confirmed) _leftAt = null;
      return result;
    } finally {
      _isAsking = false;
    }
  }
}
