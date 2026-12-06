import 'dart:async';
import 'dart:ffi' as ffi;

import 'package:objective_c/objective_c.dart';

import '../../../gen/ios/apple_bindings.dart';
import '../permissions.dart';

/// FFIgen 바인딩을 통한 iOS 구현 (Bottom-up).
///
/// Android 와 두 가지가 다르다.
///
/// 1. **상태를 세 가지로 구분한다.** `AVAuthorizationStatus` 가
///    notDetermined / restricted / denied / authorized 를 따로 준다.
///    Android 의 `checkSelfPermission` 은 GRANTED/DENIED 둘뿐이라
///    '아직 묻지 않음'을 알 수 없다.
///
/// 2. **요청 결과를 받을 수 있다.** `requestAccessForMediaType:` 이 완료
///    블록을 받고, FFIgen 이 그 블록을 Dart 콜백으로 감싸 준다.
class FfiGenCameraPermission implements CameraPermission {
  const FfiGenCameraPermission();

  /// `AVMediaTypeVideo` 의 실제 값. AVMediaFormat.h 의 NSString 상수인데
  /// FFIgen 이 상수까지는 생성하지 않아 값을 직접 쓴다.
  static const String _mediaTypeVideo = 'vide';

  @override
  String get label => 'FFIgen';

  @override
  bool get canObserveRequestResult => true;

  @override
  Future<PermissionStatus> check() async => _statusOf(
        // Objective-C 카테고리는 Dart 의 plain extension 으로 생성된다.
        // extension 의 정적 멤버는 확장된 타입 이름으로 부를 수 없고
        // extension 이름으로 불러야 한다.
        AVCaptureDeviceAuthorization.authorizationStatusForMediaType(
          _mediaTypeVideo.toNSString(),
        ),
      );

  @override
  Future<PermissionStatus?> request() async {
    final Completer<PermissionStatus> completer =
        Completer<PermissionStatus>();

    // listener 블록은 등록한 isolate 로 결과를 되돌려 준다. 문서가 경고하듯
    // 완료 블록은 임의의 dispatch queue 에서 호출되므로, fromFunction 이
    // 아니라 listener 를 써야 한다.
    //
    // 이 블록이 동작하려면 FFIgen 이 만든 Objective-C 트램폴린
    // (ios/Runner/apple_bindings.m)이 빌드에 포함돼 있어야 한다.
    final ObjCBlock<ffi.Void Function(ffi.Bool)> handler =
        ObjCBlock_ffiVoid_bool.listener((bool granted) {
      if (!completer.isCompleted) {
        completer.complete(
          granted ? PermissionStatus.granted : PermissionStatus.denied,
        );
      }
    });

    AVCaptureDeviceAuthorization.requestAccessForMediaType(
      _mediaTypeVideo.toNSString(),
      completionHandler: handler,
    );

    return completer.future;
  }

  static PermissionStatus _statusOf(AVAuthorizationStatus status) =>
      switch (status) {
        AVAuthorizationStatus.AVAuthorizationStatusAuthorized =>
          PermissionStatus.granted,
        AVAuthorizationStatus.AVAuthorizationStatusNotDetermined =>
          PermissionStatus.notDetermined,
        _ => PermissionStatus.denied,
      };
}
