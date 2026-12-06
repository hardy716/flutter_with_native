/// 앱 자신에 대한 정보.
class PackageInfoResult {
  const PackageInfoResult({
    required this.appName,
    required this.packageName,
    required this.version,
    required this.buildNumber,
  });

  /// 사용자에게 보이는 앱 이름.
  /// Android는 `ApplicationInfo.loadLabel()`, iOS는 `CFBundleName`.
  final String appName;

  /// Android의 applicationId, iOS의 bundle identifier.
  final String packageName;

  /// Android의 `versionName`, iOS의 `CFBundleShortVersionString`.
  final String version;

  /// Android의 `longVersionCode`, iOS의 `CFBundleVersion`.
  final String buildNumber;

  @override
  String toString() => '$appName $version+$buildNumber\n$packageName';

  @override
  bool operator ==(Object other) =>
      other is PackageInfoResult &&
      other.appName == appName &&
      other.packageName == packageName &&
      other.version == version &&
      other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(appName, packageName, version, buildNumber);
}

/// 앱/패키지 정보 조회의 공통 계약.
///
/// 기능 #1과 달리 네 개의 값을 **한 번의 호출로** 가져온다. 실제
/// `package_info_plus`가 그렇게 동작하고, 이쪽이 MethodChannel에 유리한
/// 조건이기도 하다. 호출을 네 번 쪼개면 메시지 왕복이 네 번 생기므로
/// 경계 비용 차이가 과장된다.
abstract interface class AppPackageInfo {
  String get label;

  Future<PackageInfoResult> read();
}

/// 동기 호출이 가능한 구현이 추가로 따르는 계약.
abstract interface class SyncAppPackageInfo implements AppPackageInfo {
  PackageInfoResult readSync();
}
