// Android 네이티브 바인딩 생성 (Bottom-up).
//
// 앱 전체에서 **하나의** 설정을 쓴다. 기능마다 설정 파일을 따로 두면 두
// 기능이 같은 클래스(예: android.content.Context)를 필요로 할 때 같은
// extension type 이 두 번 생성되어, 한 파일에서 둘 다 import 하는 순간
// 충돌한다.
//
// 기능이 늘어나면 아래 classes 목록에 줄을 추가한다. 어떤 기능이 어떤
// 클래스를 필요로 하는지는 주석으로 구분한다.
//
// 실행: dart run tool/jnigen_android.dart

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
        // #1 기기 정보 — Build.MODEL, Build.VERSION.RELEASE
        'android.os.Build',

        // #2 앱/패키지 정보 — Context 를 거쳐 PackageManager 에 접근한다
        'android.content.Context',
        'android.content.pm.PackageManager',
        'android.content.pm.PackageInfo',
        'android.content.pm.ApplicationInfo',
        // 앱 이름은 CharSequence 로 돌아온다. include 하지 않으면 stub 만
        // 생성되어 toString() 조차 부를 수 없다.
        'java.lang.CharSequence',

        // #3 파일 경로 — Context 가 돌려주는 File 객체에서 경로를 꺼낸다
        'java.io.File',

        // #4 URL 열기 — Intent 를 만들어 startActivity 로 던진다
        'android.content.Intent',
        'android.net.Uri',

        // #7 권한 — 확인은 Context 로, 요청은 Activity 로 한다
        'androidx.core.content.ContextCompat',
        'androidx.core.app.ActivityCompat',
        'android.Manifest',
        'android.app.Activity',

        // #8 센서 스트림 — SensorEventListener 는 '내가 넘기는' 인터페이스라
        // JNIgen 이 Dart 구현체를 만들 수 있다. 권한(#7)의 Activity 콜백과
        // 다른 점이 바로 이것이다.
        'android.hardware.SensorManager',
        'android.hardware.Sensor',
        'android.hardware.SensorEvent',
        'android.hardware.SensorEventListener',
      ],
    ),
  ).generate();
}
