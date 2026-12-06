package com.example.flutter_with_native

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    DeviceInfoMethodChannel.register(flutterEngine)
    PackageInfoMethodChannel.register(flutterEngine, applicationContext)
    AppPathsMethodChannel.register(flutterEngine, applicationContext)
    UrlLauncherMethodChannel.register(flutterEngine, applicationContext)
  }
}
