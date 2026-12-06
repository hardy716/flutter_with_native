// 기능 #3 검증.
//
// 주제는 객체 반환값의 생명주기다. Android 구현은 호출마다 JNI 참조를
// 여섯 개(File 3개 + JString 3개) 만든다.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f03_app_paths/app_paths.dart';
import 'package:flutter_with_native/features/f03_app_paths/method_channel/mc_app_paths.dart';
import 'package:flutter_with_native/features/f03_app_paths/native_interop/ni_app_paths.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const AppPaths methodChannel = MethodChannelAppPaths();
  late SyncAppPaths nativeInterop;

  setUpAll(() {
    nativeInterop = createNativeInteropAppPaths();
  });

  test('MethodChannel 구현이 세 경로를 모두 돌려준다', () async {
    final AppPathsResult result = await methodChannel.read();
    expect(result.temporary, isNotEmpty);
    expect(result.appSupport, isNotEmpty);
    expect(result.documents, isNotEmpty);
    // ignore: avoid_print
    print('[MethodChannel]\n$result');
  });

  test('Bottom-up 구현이 세 경로를 모두 돌려준다', () async {
    final AppPathsResult result = nativeInterop.readSync();
    expect(result.temporary, isNotEmpty);
    expect(result.appSupport, isNotEmpty);
    expect(result.documents, isNotEmpty);
    // ignore: avoid_print
    print('[${nativeInterop.label}]\n$result');
  });

  test('두 방식이 같은 경로를 돌려준다', () async {
    expect(nativeInterop.readSync(), await methodChannel.read());
  });

  test('temporary 는 항상 존재하고 쓸 수 있다', () async {
    final AppPathsResult result = nativeInterop.readSync();
    expect(Directory(result.temporary).existsSync(), isTrue);

    // 경로 문자열만 맞고 권한이 없으면 여기서 걸린다.
    final File probe = File('${result.temporary}/f03_probe.txt');
    probe.writeAsStringSync('ok');
    expect(probe.readAsStringSync(), 'ok');
    probe.deleteSync();
  });

  test('appSupport 는 iOS에서 아직 없을 수 있다 — 생성하면 쓸 수 있다', () async {
    // 원시 OS API 는 경로를 계산해 돌려줄 뿐, 디렉터리를 만들어 주지 않는다.
    // iOS 의 Library/Application Support 는 앱이 처음 만들기 전까지 없다.
    // path_provider 는 내부에서 createDirectory 를 호출해 이 차이를 가린다.
    final Directory dir = Directory(nativeInterop.readSync().appSupport);
    if (!dir.existsSync()) {
      expect(Platform.isIOS, isTrue, reason: 'Android 는 filesDir 가 항상 있다');
      dir.createSync(recursive: true);
    }
    expect(dir.existsSync(), isTrue);

    final File probe = File('${dir.path}/f03_probe.txt');
    probe.writeAsStringSync('ok');
    expect(probe.readAsStringSync(), 'ok');
    probe.deleteSync();
  });

  test('File 객체를 반복 생성해도 JNI 참조가 누수되지 않는다', () {
    // 호출마다 File 3개 + JString 3개 = 6개. 1만 회면 6만 개로 한도 초과.
    for (var i = 0; i < 10000; i++) {
      nativeInterop.readSync();
    }
    expect(nativeInterop.readSync().temporary, isNotEmpty);
  });

  test('호출 지연 비교', () async {
    final LatencyStats mcStats = await measure(
      () async => methodChannel.read(),
      iterations: 1000,
      warmup: 100,
    );
    final LatencyStats niStats = await measure(
      () async => nativeInterop.readSync(),
      iterations: 1000,
      warmup: 100,
    );
    // ignore: avoid_print
    print('''

=== read() 1000회 (경로 3개) ===
MethodChannel        ${mcStats.summary}   총 ${mcStats.total.inMilliseconds}ms
${nativeInterop.label.padRight(20)} ${niStats.summary}   총 ${niStats.total.inMilliseconds}ms
''');
    expect(mcStats.iterations, 1000);
  });
}
