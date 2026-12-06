/// 기기 정보 조회 기능의 공통 계약.
///
/// MethodChannel 구현과 Direct Native Interop 구현이 모두 이 인터페이스를
/// 따른다. 비교 페이지는 두 구현체를 같은 타입으로 주입받아 동일한 호출을
/// 실행하므로, 측정 조건이 양쪽에서 같아진다.
abstract interface class DeviceInfo {
  /// 이 구현이 사용하는 방식의 이름. 비교 UI에 그대로 표시된다.
  String get label;

  /// 기기 모델명.
  ///
  /// Android는 `Build.MODEL`, iOS는 `UIDevice.model`을 읽는다.
  /// iOS가 돌려주는 값은 "iPhone"처럼 기기 계열만 나타내며,
  /// Android처럼 구체적인 모델명이 아니다.
  Future<String> getModel();

  /// OS 버전 문자열.
  ///
  /// Android는 `Build.VERSION.RELEASE`, iOS는 `UIDevice.systemVersion`.
  Future<String> getOsVersion();
}

/// 한 번의 조회 결과.
class DeviceInfoResult {
  const DeviceInfoResult({required this.model, required this.osVersion});

  final String model;
  final String osVersion;

  @override
  String toString() => '$model / $osVersion';
}

/// 동기 호출이 가능한 구현이 추가로 따르는 계약.
///
/// MethodChannel은 메시지를 큐에 넣고 응답을 기다리는 구조라 동기 호출이
/// 원천적으로 불가능하다. 반면 JNIgen/FFIgen 바인딩은 호출한 스레드에서
/// 그대로 실행되므로 `Future` 없이 값을 바로 돌려줄 수 있다.
///
/// 다만 이것은 양날의 검이다. 네이티브 쪽 작업이 무거우면 호출한 isolate가
/// 그동안 멈춘다. UI isolate에서 호출하면 프레임이 드랍된다.
abstract interface class SyncDeviceInfo implements DeviceInfo {
  String getModelSync();
  String getOsVersionSync();
}
