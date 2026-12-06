// 기능 #5 — 키-값 저장소의 Pigeon 정의 (Top-down).
//
// 이 파일 하나가 진실의 원천이다. 여기서 Dart 호출부와 Kotlin/Swift
// 인터페이스가 생성되고, 나는 각 플랫폼의 구현체만 작성한다.
//
// Bottom-up(JNIgen/FFIgen)과 반대 방향이다. 기능 #1~#4에서는 이미 존재하는
// 네이티브 API 에서 Dart 바인딩이 나왔고, Dart 코드가 플랫폼별로 갈렸다.
// 여기서는 내가 정의한 Dart 계약에서 네이티브 인터페이스가 나오고,
// Dart 코드는 한 벌로 통일된다.
//
// 생성: dart run pigeon --input pigeons/key_value_store.dart
// 주의: JNIgen 이 컴파일된 .class 를 읽으므로 Kotlin 구현이 먼저 빌드돼
//      있어야 한다. tool/generate.sh 가 순서를 맞춘다.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    // 컴파일된 앱 디렉터리. FFIgen 과 JNIgen 이 클래스 파일과 빌드 산출물을
    // 찾는 기준이 된다. 앱 루트에서 실행하므로 './'.
    appDirectory: './',
    dartOut: 'lib/gen/pigeon/key_value_store.g.dart',
    dartOptions: DartOptions(),
    // 한 줄로 쓴다. Pigeon 은 이 어노테이션을 Dart 분석기 AST 로 읽는데,
    // 인접 문자열 리터럴 결합('a' 'b')을 평가하지 못해 엉뚱한 값이 들어간다.
    // ignore: lines_longer_than_80_chars
    kotlinOut: 'android/app/src/main/kotlin/com/example/flutter_with_native/KeyValueStore.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.example.flutter_with_native',
      // 이 한 줄이 통신 방식을 platform channel 에서 JNI 직접 호출로 바꾼다.
      useJni: true,
      // standalone 앱은 자기 클래스가 JNIgen 의 기본 탐색 경로에 없다.
      // 기본값과 같지만 명시해 둔다.
      jniClassPaths: <String>['build/app/tmp/kotlin-classes/release'],
    ),
    swiftOut: 'ios/Runner/KeyValueStore.g.swift',
    swiftOptions: SwiftOptions(
      // Swift 쪽 대응물. FFI 로 바꾼다.
      useFfi: true,
      // Swift 는 @objc 클래스를 모듈 이름으로 네임스페이스한다.
      // 앱의 Swift 모듈 이름과 일치해야 한다 (Flutter 기본값 Runner).
      ffiModuleName: 'Runner',
    ),
  ),
)
@HostApi()
abstract class KeyValueStoreApi {
  /// 값을 저장한다.
  void setString(String key, String value);

  /// 값을 읽는다. 없으면 null.
  String? getString(String key);

  /// 키를 지운다. 없던 키면 false.
  bool remove(String key);

  /// 저장된 키 전체.
  List<String> keys();

  /// 전부 지운다. 지운 개수를 돌려준다.
  int clear();
}
