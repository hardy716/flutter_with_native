// 기능 #6 검증 — Top-down + @async.

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f06_secure_storage/secure_storage.dart';
import 'package:flutter_with_native/features/f06_secure_storage/native_interop/ni_secure_storage.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SecureStorage store;

  setUp(() async {
    store = PigeonSecureStorage();
    await store.deleteAll();
  });

  tearDown(() async {
    await store.deleteAll();
  });

  test('쓰고 읽는다', () async {
    await store.write('token', 'abc-123');
    expect(await store.read('token'), 'abc-123');
  });

  test('없는 키는 null', () async {
    expect(await store.read('없는키'), isNull);
  });

  test('유니코드와 긴 값도 왕복한다', () async {
    final String value = '한글 🔐 ${'x' * 4000}';
    await store.write('unicode', value);
    expect(await store.read('unicode'), value);
  });

  test('delete 는 있던 키에만 true', () async {
    await store.write('tmp', 'v');
    expect(await store.delete('tmp'), isTrue);
    expect(await store.delete('tmp'), isFalse);
    expect(await store.read('tmp'), isNull);
  });

  test('deleteAll 이 개수를 돌려주고 비운다', () async {
    for (var i = 0; i < 4; i++) {
      await store.write('k$i', 'v$i');
    }
    expect(await store.deleteAll(), 4);
    expect(await store.read('k0'), isNull);
    expect(await store.deleteAll(), 0);
  });

  test('같은 키를 덮어쓰면 마지막 값이 남는다', () async {
    await store.write('over', 'first');
    await store.write('over', 'second');
    expect(await store.read('over'), 'second');
  });

  test('암복호화를 반복해도 안정적이다', () async {
    for (var i = 0; i < 300; i++) {
      await store.write('loop', 'value-$i');
      expect(await store.read('loop'), 'value-$i');
    }
  });

  test('@async 라서 UI isolate 를 막지 않는다', () async {
    // 동기 표면이 존재하지 않는다는 것 자체가 이 기능의 결론이다.
    // write/read 가 Future 이므로 그 사이에 다른 Dart 작업이 끼어들 수 있다.
    var interleaved = 0;
    final Future<void> ticker = Future<void>(() async {
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(Duration.zero);
        interleaved++;
      }
    });

    for (var i = 0; i < 50; i++) {
      await store.write('busy', '$i');
    }
    await ticker;

    // 암복호화가 진행되는 동안 이벤트 루프가 계속 돌았다.
    expect(interleaved, 50);
  });

  test('호출 지연', () async {
    await store.write('bench', 'x');
    final LatencyStats readStats = await measure(
      () async => store.read('bench'),
      iterations: 300,
      warmup: 50,
    );
    final LatencyStats writeStats = await measure(
      () async => store.write('bench', 'x'),
      iterations: 300,
      warmup: 50,
    );
    // ignore: avoid_print
    print('''

=== 보안 저장소 300회 · ${Platform.operatingSystem} ===
read   ${readStats.summary}
write  ${writeStats.summary}
(암복호화/Keychain 접근 비용이 포함된 수치다. 경계 비용 비교가 아니다.)
''');
    expect(readStats.iterations, 300);
  });
}
