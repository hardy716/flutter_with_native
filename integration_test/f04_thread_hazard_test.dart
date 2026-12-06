// 기능 #4 — 스레드 위험 확인.
//
// 백그라운드 isolate 에서 네이티브 API 를 직접 호출했을 때 실제로 무슨 일이
// 생기는지 확인한다. iOS 의 UIApplication 은 메인 스레드 전용이므로 크래시
// 가능성이 있다. 그래서 본 테스트(f04_url_launcher_test.dart)와 분리했다.
//
// 실행: flutter test integration_test/f04_thread_hazard_test.dart -d <device>

import 'dart:io' show Platform;
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f04_url_launcher/native_interop/ni_url_launcher.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('백그라운드 isolate 에서 직접 호출하면?', () async {
    // ignore: avoid_print
    print('\n=== ${Platform.operatingSystem}: Isolate.run 안에서 직접 호출 ===');

    Object? caught;
    bool? result;
    try {
      result = await Isolate.run<bool>(() {
        // 이 코드는 Flutter 엔진이 모르는 별도 OS 스레드에서 돈다.
        // Android: JNI 가 스레드를 attach 해야 한다.
        // iOS: UIApplication 을 메인 아닌 스레드에서 건드리게 된다.
        return createNativeInteropUrlLauncher().canOpenSync('https://flutter.dev');
      });
    } catch (e) {
      caught = e;
    }

    // ignore: avoid_print
    print(caught == null ? '결과: $result' : '예외: $caught');

    // 어느 쪽이든 기록이 목적이다. 크래시하지 않고 여기까지 왔다는 것 자체가
    // 결과다.
    expect(true, isTrue);
  });
}
