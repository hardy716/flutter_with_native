/// 가속도계 한 샘플.
class AccelerometerSample {
  const AccelerometerSample(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  @override
  String toString() => 'x=${x.toStringAsFixed(2)} '
      'y=${y.toStringAsFixed(2)} '
      'z=${z.toStringAsFixed(2)}';
}

/// 가속도계 스트림의 공통 계약.
///
/// 이번 기능의 주제는 **Pigeon Native Interop 으로는 할 수 없다**는 것이다.
///
/// ```
/// Error: Kotlin JNI does not support event channels yet (in API "ProbeEvents").
///        Move them to a separate pigeon file that doesn't use Kotlin JNI
///        (`KotlinOptions.useJni` or `--kotlin_use_jni`).
/// ```
///
/// 실제로 `@EventChannelApi` + `useJni` 로 생성을 시도해 받은 에러다.
/// 공식 문서가 `@EventChannelApi`, `@ProxyApi`, `@TaskQueue` 를 미지원으로
///명시한 것이 그대로 확인된다.
///
/// 따라서 스트림의 선택지는 둘뿐이다.
///
/// | 방식 | 가능 | 비고 |
/// |---|---|---|
/// | EventChannel (MethodChannel 계열) | O | 전통적인 방법 |
/// | Bottom-up (JNIgen/FFIgen) | O | 아래 설명 참조 |
/// | Pigeon Native Interop | **X** | 생성 자체가 거부된다 |
///
/// Bottom-up 이 되는 이유가 흥미롭다. 기능 #7 에서는 Activity 콜백을 잡을 수
/// 없었는데, 센서는 **리스너 객체를 내가 넘긴다**. JNIgen 은
/// `SensorEventListener.implement()` 로 Java 인터페이스의 Dart 구현체를
/// 만들어 준다. 프레임워크가 소유한 콜백이 아니라 내가 등록하는 콜백이라
/// 가능하다.
abstract interface class SensorStream {
  String get label;

  /// 이 기기에 가속도계가 있는가.
  ///
  /// iOS 시뮬레이터에는 없다. Android 에뮬레이터에는 가상 센서가 있다.
  bool get isAvailable;

  /// 샘플 스트림. 구독하면 시작되고, 취소하면 멈춘다.
  Stream<AccelerometerSample> samples();
}
