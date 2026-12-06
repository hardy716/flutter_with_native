// 기능 #1 — Android 기기 정보 바인딩 생성.
//
// android.os.Build 와 그 중첩 클래스 Build.VERSION 의 Dart 바인딩을 만든다.
// 두 클래스 모두 Android OS가 제공하는 것이므로 우리가 작성할 Kotlin 코드는
// 없다. 이것이 Bottom-up 방식의 핵심이다.
//
// 실행: dart run tool/jnigen_device_info.dart
// 주의: JNIgen은 컴파일된 .class 를 읽으므로 android 빌드가 선행되어야 한다.

import 'dart:io';

import 'package:jnigen/jnigen.dart';

Future<void> main(List<String> args) async {
  final packageRoot = Platform.script.resolve('../');
  Directory.current = packageRoot.toFilePath();

  await JniGenerator(
    output: Output(
      dart: DartOutput(
        path: packageRoot.resolve('lib/gen/android/'),
        structure: OutputStructure.packageStructure,
      ),
    ),
    input: Input(
      androidSdk: AndroidSdk(addGradleDeps: true),
      classes: <String>[
        'android.os.Build',
      ],
    ),
  ).generate();
}
