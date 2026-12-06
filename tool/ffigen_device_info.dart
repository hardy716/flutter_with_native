// 기능 #1 — iOS 기기 정보 바인딩 생성.
//
// UIKit의 UIDevice에 대한 Objective-C 바인딩을 만든다. UIDevice는 iOS가
// 제공하는 클래스이므로 우리가 작성할 Swift 코드는 없다. Android의 JNIgen과
// 같은 Bottom-up 접근이다.
//
// 실행: dart run tool/ffigen_device_info.dart
//
// 참고: ffigen 23부터 선언 필터링이 Visitor API로 바뀌었다. 최상위 선언은
// 기본적으로 isIncluded = false 이므로, 필요한 것만 명시적으로 켠다.

import 'dart:io';

import 'package:ffigen/ffigen.dart';

const String _sdk =
    '/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform'
    '/Developer/SDKs/iPhoneOS.sdk';

const String _uiDeviceHeader =
    '$_sdk/System/Library/Frameworks/UIKit.framework/Headers/UIDevice.h';

Future<void> main(List<String> args) async {
  final packageRoot = Platform.script.resolve('../');
  Directory.current = packageRoot.toFilePath();

  if (!File(_uiDeviceHeader).existsSync()) {
    stderr.writeln('UIDevice.h를 찾을 수 없습니다: $_uiDeviceHeader');
    exit(1);
  }

  await FfiGenerator(
    input: Input(
      entryPoints: <Uri>[Uri.file(_uiDeviceHeader)],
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
          if (node.originalName == 'UIDevice') {
            node.isIncluded = true;
          }
        },
      ),
    ],
    output: Output(
      dart: DartOutput(
        path: packageRoot.resolve('lib/gen/ios/uikit_device.dart'),
      ),
      preamble: '''
// AUTO GENERATED — 직접 수정하지 말 것.
// 재생성: dart run tool/ffigen_device_info.dart
// coverage:ignore-file
''',
    ),
  ).generate();
}
