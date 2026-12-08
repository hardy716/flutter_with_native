// 전체 통합 테스트를 한 번의 앱 실행으로 돌린다.
//
// `flutter test integration_test/` 는 파일마다 빌드·설치·실행을 반복한다.
// 실기기에서는 설치할 때마다 "신뢰하지 않는 개발자" 확인이 필요할 수 있어
// 사실상 무인 실행이 불가능하다. 이 파일은 각 테스트 파일의 main() 을
// 모아 호출하므로 설치가 한 번이면 된다.
//
// 실행:
//   flutter test integration_test/all_tests.dart -d <device>

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'f01_benchmark_test.dart' as f01_benchmark;
import 'f01_device_info_test.dart' as f01;
import 'f02_package_info_test.dart' as f02;
import 'f03_app_paths_test.dart' as f03;
import 'f04_thread_hazard_test.dart' as f04_hazard;
import 'f04_url_launcher_test.dart' as f04;
import 'f05_key_value_store_test.dart' as f05;
import 'f06_secure_storage_test.dart' as f06;
import 'f07_permissions_test.dart' as f07;
import 'f08_sensor_stream_test.dart' as f08;
import 'f09_image_processor_test.dart' as f09;
import 'f10_connectivity_test.dart' as f10;
import 'app_smoke_test.dart' as smoke;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // 각 파일을 group 으로 감싼다. 파일 간 테스트 이름이 겹쳐도 구분된다.
  group('f01 기기 정보', f01.main);
  group('f01 벤치마크', f01_benchmark.main);
  group('f02 앱/패키지 정보', f02.main);
  group('f03 파일 경로', f03.main);
  group('f04 URL 열기', f04.main);
  group('f04 스레드 위험', f04_hazard.main);
  group('f05 키-값 저장소', f05.main);
  group('f06 보안 저장소', f06.main);
  group('f07 권한', f07.main);
  group('f08 센서 스트림', f08.main);
  group('f09 이미지 처리', f09.main);
  group('f10 연결 상태', f10.main);
  group('앱 스모크', smoke.main);
}
