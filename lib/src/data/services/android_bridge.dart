import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum LaunchActionType { share, open, search, voice }

/// Why the app was opened, other than from its icon.
class LaunchAction {
  final LaunchActionType type;

  /// The shared text, or the id of the item to open.
  final String value;

  /// A title that came with shared text, such as a web page's.
  final String title;

  const LaunchAction(this.type, {this.value = '', this.title = ''});
}

/// Talks to the Android side of the app: the home screen widget, and text
/// shared from other apps. Does nothing on other platforms.
class AndroidBridge {
  static const _channel = MethodChannel('nothink/android');

  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Calls [onWaiting] when an action arrives while the app is open.
  void listen(VoidCallback onWaiting) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'launchActionWaiting') onWaiting();
    });
  }

  /// The action the app was opened with. Each one is returned only once.
  Future<LaunchAction?> takeLaunchAction() async {
    if (!isSupported) return null;
    final action = await _channel.invokeMapMethod<String, String>('takeLaunchAction');
    final type = LaunchActionType.values.asNameMap()[action?['type']];
    if (action == null || type == null) return null;
    return LaunchAction(type, value: action['value'] ?? '', title: action['title'] ?? '');
  }

  Future<void> updateWidget(String json) async {
    if (isSupported) await _channel.invokeMethod<void>('updateWidget', json);
  }

  /// Keeps the app out of screenshots and the list of recent apps.
  Future<void> setPrivate(bool isPrivate) async {
    if (isSupported) await _channel.invokeMethod<void>('setPrivate', isPrivate);
  }

  /// Asks Android to offer the widget. Returns false if the launcher can't.
  Future<bool> requestAddWidget() async =>
      isSupported && (await _channel.invokeMethod<bool>('requestAddWidget') ?? false);
}
