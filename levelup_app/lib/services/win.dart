import 'dart:io';

import 'package:flutter/services.dart';

/// Native runner ile konuşan kanal (windows/runner/flutter_window.cpp).
class Win {
  static const channel = MethodChannel('levelup/window');

  static Future<void> minimize() => channel.invokeMethod('minimize');
  static Future<void> toggleMaximize() => channel.invokeMethod('toggleMaximize');

  /// Kapat düğmesi: tepsiye küçültme açıksa pencereyi gizler, değilse uygulamayı kapatır.
  static Future<void> close() => channel.invokeMethod('close');

  /// Pencereyi gizliyse ya da küçültülmüşse öne getirir.
  static Future<void> show() => channel.invokeMethod('show');

  /// Tepsi ayarından bağımsız olarak uygulamadan çıkar.
  static Future<void> quit() => channel.invokeMethod('quit');

  static Future<void> setCloseToTray(bool on) => channel.invokeMethod('setCloseToTray', on);
  /// Uygulamayla gelen bir .wav ya da .mp3'ü çalar. [asset] pubspec'teki yol, örn. 'assets/sounds/boarding_chime.mp3'.
  static Future<void> playAsset(String asset) {
    return channel.invokeMethod('playSound', _assetPath(asset));
  }

  static String _assetPath(String asset) =>
      [File(Platform.resolvedExecutable).parent.path, 'data', 'flutter_assets', ...asset.split('/')].join(Platform.pathSeparator);

  /// Bir sesi kesintisiz döngüde çalar (aynı anda tek döngü). [volume] 0–1000.
  static Future<void> loopAsset(String asset, int volume) => channel.invokeMethod('loopStart', {'path': _assetPath(asset), 'volume': volume});
  static Future<void> loopVolume(int volume) => channel.invokeMethod('loopVolume', volume);
  static Future<void> loopStop() => channel.invokeMethod('loopStop');

  static Future<bool?> isMaximized() => channel.invokeMethod<bool>('isMaximized');
}
