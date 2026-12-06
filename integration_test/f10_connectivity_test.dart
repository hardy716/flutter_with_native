// 기능 #10 검증 — 네이티브 → Dart 역방향 호출 (@FlutterApi).

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f10_connectivity/connectivity.dart';
import 'package:flutter_with_native/features/f10_connectivity/method_channel/mc_connectivity.dart';
import 'package:flutter_with_native/features/f10_connectivity/native_interop/ni_connectivity.dart';

Future<List<Connection>> firstEvents(
  Connectivity impl, {
  int count = 1,
  Duration timeout = const Duration(seconds: 5),
}) {
  return impl
      .changes()
      .take(count)
      .timeout(timeout, onTimeout: (sink) => sink.close())
      .toList();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const Connectivity methodChannel = MethodChannelConnectivity();
  late Connectivity pigeon;

  setUpAll(() {
    pigeon = PigeonConnectivity();
  });

  test('current() 가 두 방식에서 값을 돌려준다', () async {
    final Connection viaChannel = await methodChannel.current();
    final Connection viaPigeon = await pigeon.current();
    // ignore: avoid_print
    print('[${Platform.operatingSystem}] MethodChannel=$viaChannel '
        'Pigeon=$viaPigeon');
    expect(Connection.values.contains(viaChannel), isTrue);
    expect(Connection.values.contains(viaPigeon), isTrue);
  });

  test('두 방식의 판정이 일치한다', () async {
    expect(await pigeon.current(), await methodChannel.current());
  });

  test('EventChannel 이 구독 직후 현재 상태를 밀어 넣는다', () async {
    final List<Connection> got = await firstEvents(methodChannel);
    expect(got, isNotEmpty);
    // ignore: avoid_print
    print('[EventChannel] 수신: ${got.first}');
  });

  test('@FlutterApi 가 구독 직후 현재 상태를 밀어 넣는다', () async {
    // 네이티브가 Dart 메서드를 직접 호출해 값을 전달한다.
    //
    // Android 에서 이것이 도달하는 이유는 startMonitoring(@HostApi) 실행
    // **중에** 호출하기 때문이다. Dart isolate 가 그 네이티브 호출을
    // 기다리는 동안이라 재진입이 성립한다.
    final List<Connection> got = await firstEvents(pigeon);
    expect(got, isNotEmpty);
    // ignore: avoid_print
    print('[@FlutterApi] 수신: ${got.first}');
  });

  test('두 방식 모두 유휴 중 push 가 가능하다', () {
    // 한때 "@FlutterApi 는 Android 에서 유휴 중 전달이 안 된다"고 적었으나
    // 틀렸다. 실제 앱에서는 양 플랫폼 모두 전달된다.
    //
    // 그렇게 보였던 것은 integration_test 하네스 때문이다. 테스트 본문은
    // flutter_test 의 zone 에서 돌고, 유휴 중 도착하는 JNI 콜백은 다른
    // zone 으로 들어온다. 그 상태에서 StreamController 로 넘긴 이벤트가
    // 테스트의 await 중 배수되지 않는다.
    //
    // 그래서 이 파일의 스트림 검증은 "구독 직후 1건"까지만 단언한다.
    // 그 이상은 하네스 밖에서 확인해야 한다.
    // 조사 기록: upstream/pigeon-jni-flutterapi 브랜치의 repro/README.md
    expect(methodChannel.pushesWhileIdle, isTrue);
    expect(pigeon.pushesWhileIdle, isTrue);
  });

  test('두 방식이 같은 상태를 밀어 넣는다', () async {
    final List<Connection> viaChannel = await firstEvents(methodChannel);
    final List<Connection> viaPigeon = await firstEvents(pigeon);
    expect(viaChannel, isNotEmpty);
    expect(viaPigeon, isNotEmpty);
    expect(viaPigeon.first, viaChannel.first);
  });

  test('구독과 해제를 반복해도 안정적이다', () async {
    // @FlutterApi 는 setUp(api)/setUp(null) 을 내가 관리한다. 등록이 새면
    // 여기서 드러난다.
    for (var i = 0; i < 15; i++) {
      final List<Connection> got = await firstEvents(
        pigeon,
        timeout: const Duration(seconds: 3),
      );
      expect(got, isNotEmpty, reason: '$i번째 구독에서 실패');
    }
  });

  test('해제 후 current() 는 여전히 동작한다', () async {
    await firstEvents(pigeon);
    // stopMonitoring 과 setUp(null) 이 불린 뒤에도 @HostApi 는 살아 있어야
    // 한다. 둘은 별개의 등록이다.
    expect(Connection.values.contains(await pigeon.current()), isTrue);
  });
}
