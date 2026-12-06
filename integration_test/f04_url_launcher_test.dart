// 기능 #4 검증.
//
// 주제는 메인 스레드 제약이다. 여기서는 안전한 경로만 다룬다.
// 백그라운드 isolate에서 호출했을 때 실제로 무슨 일이 생기는지는
// f04_thread_hazard_test.dart 에서 따로 확인한다 (크래시 가능성이 있어
// 본 테스트와 분리했다).

import 'dart:io' show Platform;
import 'dart:ui' show runOnPlatformThread;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f04_url_launcher/url_launcher.dart';
import 'package:flutter_with_native/features/f04_url_launcher/method_channel/mc_url_launcher.dart';
import 'package:flutter_with_native/features/f04_url_launcher/native_interop/ni_url_launcher.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const UrlLauncher methodChannel = MethodChannelUrlLauncher();
  late SyncUrlLauncher nativeInterop;

  /// 어느 환경에서나 처리할 앱이 있어야 하는 URL.
  ///
  /// https 만 넣는다. mailto 와 tel 은 환경에 따라 다르다 — iOS 시뮬레이터에는
  /// 메일 앱과 전화 앱이 없어서 canOpenURL 이 false 를 돌려준다. 그것은 구현의
  /// 문제가 아니라 그 환경의 사실이므로, 두 방식의 "판정 일치"로만 검증한다.
  const List<String> openable = <String>[
    'https://flutter.dev',
  ];

  /// 처리할 앱이 없어야 하는 URL.
  const String unopenable = 'zzz-no-such-scheme://x';

  setUpAll(() {
    nativeInterop = createNativeInteropUrlLauncher();
  });

  test('열 수 있는 URL을 두 방식 모두 인식한다', () async {
    for (final String url in openable) {
      expect(await methodChannel.canOpen(url), isTrue, reason: 'MC: $url');
      expect(nativeInterop.canOpenSync(url), isTrue, reason: 'NI: $url');
    }
  });

  test('처리할 앱이 없는 URL을 두 방식 모두 거부한다', () async {
    expect(await methodChannel.canOpen(unopenable), isFalse);
    expect(nativeInterop.canOpenSync(unopenable), isFalse);
  });

  test('두 방식의 판정이 모든 URL에서 일치한다', () async {
    const List<String> all = <String>[
      'https://flutter.dev',
      'http://example.com',
      'tel:+8215881588',
      'mailto:hello@example.com',
      'zzz-no-such-scheme://x',
    ];
    for (final String url in all) {
      expect(
        nativeInterop.canOpenSync(url),
        await methodChannel.canOpen(url),
        reason: url,
      );
    }
  });

  test('runOnPlatformThread 안에서도 동작한다', () async {
    // 공식 문서가 권하는 안전한 경로. 플랫폼 스레드가 필요한 네이티브 API를
    // 부를 때 이 안에서 부르면 스레드 제약을 지킬 수 있다.
    final bool result = await runOnPlatformThread<bool>(
      () => createNativeInteropUrlLauncher().canOpenSync('https://flutter.dev'),
    );
    expect(result, isTrue);
  });

  test('반복 호출해도 참조가 누수되지 않는다', () {
    // Android 구현은 canOpen 한 번에 JNI 객체를 6개 만든다.
    for (var i = 0; i < 10000; i++) {
      nativeInterop.canOpenSync('https://flutter.dev');
    }
    expect(nativeInterop.canOpenSync('https://flutter.dev'), isTrue);
  });

  test('호출 지연 비교', () async {
    final LatencyStats mcStats = await measure(
      () async => methodChannel.canOpen('https://flutter.dev'),
      iterations: 1000,
      warmup: 100,
    );
    final LatencyStats niStats = await measure(
      () async => nativeInterop.canOpenSync('https://flutter.dev'),
      iterations: 1000,
      warmup: 100,
    );
    // ignore: avoid_print
    print('''

=== canOpen() 1000회 · ${Platform.operatingSystem} ===
MethodChannel        ${mcStats.summary}   총 ${mcStats.total.inMilliseconds}ms
${nativeInterop.label.padRight(20)} ${niStats.summary}   총 ${niStats.total.inMilliseconds}ms
''');
    expect(mcStats.iterations, 1000);
  });
}
