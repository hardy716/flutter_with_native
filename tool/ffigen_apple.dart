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
// 참고: ffigen 23 부터 선언 필터링이 Visitor API 로 바뀌었다. 최상위 선언은
// 기본이 isIncluded = false 이므로 필요한 것만 명시적으로 켠다. 공식
// ios_calendar_demo 는 ffigen 22 기준이라 그대로 쓰면 컴파일되지 않는다.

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
};

/// Dart 바인딩을 생성할 Objective-C 인터페이스.
///
/// 여기에 없는 클래스는 stub 으로만 나온다. 필요한 것만 켜야 생성물이
/// 통제 불능으로 커지지 않는다.
const Set<String> _includedInterfaces = <String>{
  'UIDevice', // #1
  'NSBundle', // #2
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
      appendCompilerOptions: true,
    ),
    objectiveC: const ObjectiveC(),
    visitors: <Visitor>[
      Visitor(
        objCInterface: (ObjCInterface node) {
          if (_includedInterfaces.contains(node.originalName)) {
            node.isIncluded = true;
          }
        },
      ),
    ],
    output: Output(
      dart: DartOutput(
        path: packageRoot.resolve('lib/gen/ios/apple_bindings.dart'),
      ),
      preamble: '''
// AUTO GENERATED — 직접 수정하지 말 것.
// 재생성: dart run tool/ffigen_apple.dart
// coverage:ignore-file
''',
    ),
  ).generate();
}
