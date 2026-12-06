// 기능 #7 검증 — 권한.
//
// 권한 *요청*은 시스템 다이얼로그를 띄우므로 자동 테스트할 수 없다.
// 여기서는 상태 *조회*와, 각 구현이 요청 결과를 받을 수 있는지를 확인한다.
// 후자가 이번 기능의 결론이다.

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f07_permissions/permissions.dart';
import 'package:flutter_with_native/features/f07_permissions/method_channel/mc_permissions.dart';
import 'package:flutter_with_native/features/f07_permissions/native_interop/ni_permissions.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const CameraPermission methodChannel = MethodChannelCameraPermission();
  late CameraPermission nativeInterop;

  setUpAll(() {
    nativeInterop = createNativeInteropCameraPermission();
  });

  test('상태 조회가 다이얼로그 없이 값을 돌려준다', () async {
    final PermissionStatus viaChannel = await methodChannel.check();
    final PermissionStatus viaInterop = await nativeInterop.check();
    // ignore: avoid_print
    print('[MethodChannel] $viaChannel / [${nativeInterop.label}] $viaInterop');
    expect(PermissionStatus.values.contains(viaChannel), isTrue);
    expect(PermissionStatus.values.contains(viaInterop), isTrue);
  });

  test('두 방식의 상태 판정이 일치한다', () async {
    expect(await nativeInterop.check(), await methodChannel.check());
  });

  test('MethodChannel 은 양 플랫폼에서 요청 결과를 받는다', () {
    expect(methodChannel.canObserveRequestResult, isTrue);
  });

  test('Bottom-up 은 Android 에서만 요청 결과를 못 받는다', () {
    // 이번 기능의 핵심 결론. 같은 Bottom-up 인데 플랫폼에 따라 능력이 다르다.
    //
    //  iOS     : requestAccessForMediaType 이 완료 블록을 준다 → 받을 수 있다
    //  Android : 결과가 Activity.onRequestPermissionsResult 로 간다
    //            → Kotlin 코드 없이는 못 받는다
    expect(
      nativeInterop.canObserveRequestResult,
      Platform.isIOS,
      reason: Platform.isAndroid
          ? 'Android Bottom-up 은 Activity 콜백을 잡을 수 없어야 한다'
          : 'iOS Bottom-up 은 완료 블록으로 받을 수 있어야 한다',
    );
  });

  test('iOS 는 아직 묻지 않음 상태를 구분한다', () async {
    // Android 의 checkSelfPermission 은 GRANTED/DENIED 둘뿐이라
    // notDetermined 를 표현할 수 없다. 같은 "권한 상태"인데 OS 가 주는
    // 정보량이 다르다.
    final PermissionStatus status = await nativeInterop.check();
    if (Platform.isAndroid) {
      expect(status, isNot(PermissionStatus.notDetermined));
    }
    // iOS 에서는 notDetermined 일 수도, 아닐 수도 있다(이전 실행 상태에 따라).
    expect(PermissionStatus.values.contains(status), isTrue);
  });

  test('반복 조회가 안정적이다', () async {
    for (var i = 0; i < 2000; i++) {
      await nativeInterop.check();
    }
    expect(PermissionStatus.values.contains(await nativeInterop.check()), isTrue);
  });

  test('상태 조회 지연 비교', () async {
    final LatencyStats mcStats = await measure(
      () async => methodChannel.check(),
      iterations: 1000,
      warmup: 100,
    );
    final LatencyStats niStats = await measure(
      () async => nativeInterop.check(),
      iterations: 1000,
      warmup: 100,
    );
    // ignore: avoid_print
    print('''

=== check() 1000회 · ${Platform.operatingSystem} ===
MethodChannel        ${mcStats.summary}
${nativeInterop.label.padRight(20)} ${niStats.summary}
''');
    expect(mcStats.iterations, 1000);
  });
}
