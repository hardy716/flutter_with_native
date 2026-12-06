// Apple(iOS) 네이티브 바인딩 생성 (Bottom-up).
//
// Android 쪽과 같은 이유로 앱 전체에서 **하나의** 설정을 쓴다. 기능마다
// 설정을 나누면 두 기능이 같은 Objective-C 클래스를 필요로 할 때 동일한
// extension type 이 두 파일에 생성되어 충돌한다.
//
// 기능이 늘어나면 _entryPoints 와 _includedInterfaces 에 줄을 추가한다.
//
// 실행: dart run tool/ffigen_apple.dart
//
// 참고: ffigen 22/23 은 선언 필터링을 Visitor API 로 한다. 최상위 선언은
// 기본이 isIncluded = false 이므로 필요한 것만 명시적으로 켠다. 공식
// ios_calendar_demo 는 더 오래된 API 기준이라 그대로 쓰면 컴파일되지 않는다.
//
// 버전 주의: ffigen 은 ^22.0.0 에 고정돼 있다. Pigeon Native Interop 이
// 의존하는 swiftgen 0.2.0 이 ffigen ^22.0.0 을 요구하기 때문이다. 23 으로
// 올리면 pub 해석 자체가 실패한다.

import 'dart:io';

import 'package:ffigen/ffigen.dart';

const String _sdk =
    '/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform'
    '/Developer/SDKs/iPhoneOS.sdk';

const String _frameworks = '$_sdk/System/Library/Frameworks';

/// 파싱할 헤더. 기능이 늘어나면 여기에 추가한다.
const Map<String, String> _entryPoints = <String, String>{
  // #1 기기 정보
  'UIDevice': '$_frameworks/UIKit.framework/Headers/UIDevice.h',
  // #2 앱/패키지 정보
  'NSBundle': '$_frameworks/Foundation.framework/Headers/NSBundle.h',
  // #3 파일 경로 — NSFileManager 는 package:objective_c 에 없어서 직접 생성한다
  'NSFileManager': '$_frameworks/Foundation.framework/Headers/NSFileManager.h',
  // #4 URL 열기 — UIApplication 은 반드시 메인 스레드에서 써야 한다
  'UIApplication': '$_frameworks/UIKit.framework/Headers/UIApplication.h',
  // #7 권한 — 카메라 권한 상태는 AVCaptureDevice 로 읽는다
  'AVCaptureDevice': '$_frameworks/AVFoundation.framework/Headers/AVCaptureDevice.h',
  // #8 센서 스트림 — CoreMotion. iOS 시뮬레이터에는 가속도계가 없어서
  // isAccelerometerAvailable 이 false 다.
  'CMMotionManager': '$_frameworks/CoreMotion.framework/Headers/CMMotionManager.h',
};

/// Dart 바인딩을 생성할 Objective-C 인터페이스.
///
/// 여기에 없는 클래스는 stub 으로만 나온다. 필요한 것만 켜야 생성물이
/// 통제 불능으로 커지지 않는다.
const Set<String> _includedInterfaces = <String>{
  'UIDevice', // #1
  'NSBundle', // #2
  'NSFileManager', // #3
  'UIApplication', // #4
  'AVCaptureDevice', // #7
  'CMMotionManager', // #8
  'CMAccelerometerData', // #8
  'CMLogItem', // #8
};

/// 값을 써야 하는 열거형.
const Set<String> _includedEnums = <String>{
  'NSSearchPathDirectory', // #3
  'NSSearchPathDomainMask', // #3
  'AVAuthorizationStatus', // #7
};

Future<void> main(List<String> args) async {
  final packageRoot = Platform.script.resolve('../');
  Directory.current = packageRoot.toFilePath();

  final List<Uri> headers = <Uri>[];
  for (final MapEntry<String, String> entry in _entryPoints.entries) {
    if (!File(entry.value).existsSync()) {
      stderr.writeln('${entry.key} 헤더를 찾을 수 없습니다: ${entry.value}');
      exit(1);
    }
    headers.add(Uri.file(entry.value));
  }

  await FfiGenerator(
    input: Input(
      entryPoints: headers,
      compilerOptions: <String>[
        '-isysroot', _sdk,
        '-target', 'arm64-apple-ios15.0',
      ],
    ),
    objectiveC: const ObjectiveC(),
    visitors: <Visitor>[
      Visitor(
        objCInterface: (ObjCInterface node) {
          if (_includedInterfaces.contains(node.originalName)) {
            node.isIncluded = true;
          }
        },
        // #3 에서 NSSearchPathDirectory 등의 상수가 필요하다.
        enumClass: (EnumClass node) {
          if (_includedEnums.contains(node.originalName)) {
            node.isIncluded = true;
          }
        },
      ),
    ],
    output: Output(
      dart: DartOutput(
        path: packageRoot.resolve('lib/gen/ios/apple_bindings.dart'),
      ),
      // Objective-C 블록 트램폴린이 필요한 바인딩이 있으면 FFIgen 이 .m 을
      // 함께 만든다. 이 파일은 **반드시 앱과 함께 컴파일**되어야 하므로
      // Xcode 가 집어갈 수 있는 ios/Runner/ 아래에 둔다.
      // 등록: python3 tool/add_ios_source.py apple_bindings.m
      objectiveCFile: packageRoot.resolve('ios/Runner/apple_bindings.m'),
      preamble: '''
// AUTO GENERATED — 직접 수정하지 말 것.
// 재생성: dart run tool/ffigen_apple.dart
// coverage:ignore-file
''',
    ),
  ).generate();
}
