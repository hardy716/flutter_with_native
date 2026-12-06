// 기능 #5 검증 — Top-down (Pigeon Native Interop).
//
// 확인할 것:
//  1. 두 방식이 같은 저장소를 본다 (한쪽으로 쓰고 다른 쪽으로 읽기)
//  2. Pigeon 이 만든 두 표면(동기 / Future)이 모두 동작한다
//  3. 플랫폼 분기 없는 Dart 코드가 양 플랫폼에서 그대로 돈다

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f05_key_value_store/key_value_store.dart';
import 'package:flutter_with_native/features/f05_key_value_store/method_channel/mc_key_value_store.dart';
import 'package:flutter_with_native/features/f05_key_value_store/native_interop/ni_key_value_store.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const KeyValueStore methodChannel = MethodChannelKeyValueStore();
  late SyncKeyValueStore pigeon;

  setUp(() async {
    pigeon = PigeonKeyValueStore();
    await methodChannel.clear();
  });

  tearDown(() async {
    await methodChannel.clear();
  });

  test('Pigeon 동기 표면이 쓰고 읽는다', () async {
    pigeon.setStringSync('a', '1');
    expect(pigeon.getStringSync('a'), '1');
    expect(pigeon.getStringSync('없는키'), isNull);
    expect(pigeon.removeSync('a'), isTrue);
    expect(pigeon.removeSync('a'), isFalse);
  });

  test('Pigeon Future 표면이 쓰고 읽는다', () async {
    await pigeon.setString('b', '2');
    expect(await pigeon.getString('b'), '2');
    expect(await pigeon.remove('b'), isTrue);
  });

  test('두 방식이 같은 저장소를 본다', () async {
    // MethodChannel 로 쓰고 Pigeon 으로 읽는다.
    await methodChannel.setString('shared', 'written-by-mc');
    expect(pigeon.getStringSync('shared'), 'written-by-mc');

    // 반대 방향.
    pigeon.setStringSync('shared2', 'written-by-pigeon');
    expect(await methodChannel.getString('shared2'), 'written-by-pigeon');
  });

  test('keys 와 clear 가 두 방식에서 일치한다', () async {
    for (var i = 0; i < 5; i++) {
      pigeon.setStringSync('k$i', 'v$i');
    }
    final List<String> fromPigeon = pigeon.keysSync()..sort();
    final List<String> fromChannel = (await methodChannel.keys())..sort();
    expect(fromPigeon, fromChannel);
    expect(fromPigeon.length, 5);

    expect(pigeon.clearSync(), 5);
    expect(pigeon.keysSync(), isEmpty);
    expect(await methodChannel.keys(), isEmpty);
  });

  test('Dart 코드에 플랫폼 분기가 없다 — 양 플랫폼에서 같은 경로', () {
    // Bottom-up 구현들은 Platform.isAndroid 로 갈라졌다. 여기서는 구현체가
    // 하나뿐이다. 이 테스트는 그 사실 자체를 기록한다.
    expect(pigeon.label, 'Pigeon Native Interop');
    expect(
      <String>['android', 'ios'].contains(Platform.operatingSystem),
      isTrue,
    );
  });

  test('반복 호출이 안정적이다', () {
    for (var i = 0; i < 20000; i++) {
      pigeon.setStringSync('loop', '$i');
      pigeon.getStringSync('loop');
    }
    expect(pigeon.getStringSync('loop'), '19999');
  });

  test('호출 지연 비교', () async {
    pigeon.setStringSync('bench', 'x');

    final LatencyStats mcStats = await measure(
      () async => methodChannel.getString('bench'),
      iterations: 1000,
      warmup: 100,
    );
    final LatencyStats pigeonAsyncStats = await measure(
      () async => pigeon.getString('bench'),
      iterations: 1000,
      warmup: 100,
    );
    final LatencyStats pigeonSyncStats = await measure(
      () async => pigeon.getStringSync('bench'),
      iterations: 1000,
      warmup: 100,
    );

    // ignore: avoid_print
    print('''

=== getString() 1000회 · ${Platform.operatingSystem} ===
MethodChannel             ${mcStats.summary}   총 ${mcStats.total.inMilliseconds}ms
Pigeon NI (Future 표면)    ${pigeonAsyncStats.summary}   총 ${pigeonAsyncStats.total.inMilliseconds}ms
Pigeon NI (동기 표면)      ${pigeonSyncStats.summary}   총 ${pigeonSyncStats.total.inMilliseconds}ms
''');
    expect(mcStats.iterations, 1000);
  });
}
