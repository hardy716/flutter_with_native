/// 반복 호출의 지연 분포.
///
/// 여기서 재는 것은 "호출 경계를 넘는 비용"이다. 네이티브 쪽 작업 자체가
/// 가벼운 기능(기기 정보 조회 등)에서는 측정값이 사실상 경계 비용만
/// 나타낸다. 이 수치는 이 기기, 이 빌드 모드에서의 관측값이며 일반화된
/// 배율이 아니다.
class LatencyStats {
  const LatencyStats({
    required this.iterations,
    required this.p50,
    required this.p95,
    required this.p99,
    required this.total,
  });

  final int iterations;
  final Duration p50;
  final Duration p95;
  final Duration p99;
  final Duration total;

  static String _us(Duration d) => '${d.inMicroseconds}µs';

  String get summary =>
      'p50 ${_us(p50)} · p95 ${_us(p95)} · p99 ${_us(p99)}';
}

/// [action]을 [iterations]회 실행하고 지연 분포를 돌려준다.
///
/// JIT 워밍업과 첫 호출의 초기화 비용을 분리하기 위해 [warmup]회를 먼저
/// 돌리고 그 결과는 버린다.
Future<LatencyStats> measure(
  Future<void> Function() action, {
  int iterations = 200,
  int warmup = 20,
}) async {
  for (var i = 0; i < warmup; i++) {
    await action();
  }

  final samples = <int>[];
  final totalWatch = Stopwatch()..start();
  for (var i = 0; i < iterations; i++) {
    final watch = Stopwatch()..start();
    await action();
    watch.stop();
    samples.add(watch.elapsedMicroseconds);
  }
  totalWatch.stop();

  samples.sort();
  Duration at(double q) {
    final index = ((samples.length - 1) * q).round();
    return Duration(microseconds: samples[index]);
  }

  return LatencyStats(
    iterations: iterations,
    p50: at(0.50),
    p95: at(0.95),
    p99: at(0.99),
    total: totalWatch.elapsed,
  );
}
