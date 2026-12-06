import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // 기능 #1~#4 — MethodChannel 핸들러
    let messenger = engineBridge.applicationRegistrar.messenger()
    DeviceInfoMethodChannel.register(messenger: messenger)
    PackageInfoMethodChannel.register(messenger: messenger)
    AppPathsMethodChannel.register(messenger: messenger)
    UrlLauncherMethodChannel.register(messenger: messenger)
    PermissionsMethodChannel.register(messenger: messenger)
    AccelerometerEventChannel.register(messenger: messenger)
    ImageProcessorMethodChannel.register(messenger: messenger)
    ConnectivityMethodChannel.register(messenger: messenger)
    KeyValueStoreMethodChannel.register(messenger: messenger)

    // 기능 #5 — Pigeon Native Interop 호스트 구현 등록.
    //
    // register 를 네이티브에서 호출하는 것은 Dart 가 인스턴스를 찾기 위해서만이
    // 아니다. 공식 가이드에 따르면 이 호출이 없으면 Xcode 링커(-dead_strip)가
    // Setup 클래스를 바이너리에서 제거해 런타임에 클래스를 못 찾는다.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KeyValueStoreApi") {
      KeyValueStoreApiSetup.register(api: KeyValueStoreImpl(), registrar: registrar)
    }

    // 기능 #6 — Pigeon Native Interop, @async (async throws) 구현
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SecureStorageApi") {
      SecureStorageApiSetup.register(api: SecureStorageImpl(), registrar: registrar)
    }

    // 기능 #9 — Pigeon Native Interop, 대용량 바이트 전달
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ImageProcessorApi") {
      ImageProcessorApiSetup.register(api: ImageProcessorImpl(), registrar: registrar)
    }

    // 기능 #10 — Pigeon Native Interop, 네이티브 → Dart 역방향 호출
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ConnectivityApi") {
      ConnectivityApiSetup.register(
        api: ConnectivityImpl(registrar: registrar), registrar: registrar)
    }
  }
}
