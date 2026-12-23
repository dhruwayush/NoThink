import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum AuthResult {
  confirmed,

  /// Cancelled, not recognized, or too many attempts.
  failed,

  /// The phone has no fingerprint, face or screen lock set up.
  notSetUp,
}

/// Checks that the person holding the phone can unlock it.
class DeviceAuth {
  final _auth = LocalAuthentication();

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Asks for a fingerprint or face, with the phone's PIN as the fallback.
  Future<AuthResult> confirm(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return AuthResult.notSetUp;
      final confirmed = await _auth.authenticate(
        localizedReason: reason,
        // Carries on if the user switches apps while being asked.
        options: const AuthenticationOptions(stickyAuth: true),
      );
      return confirmed ? AuthResult.confirmed : AuthResult.failed;
    } on PlatformException {
      return AuthResult.failed;
    }
  }
}
