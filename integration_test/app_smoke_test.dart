// 앱 UI 스모크 테스트.
//
// 기능별 테스트(f01~f10)는 구현체를 직접 호출할 뿐 화면을 띄우지 않는다.
// 이 테스트는 실제로 앱을 렌더링하고 비교 페이지 10개를 모두 열어 본다.
//
// 각 페이지는 initState 에서 구현들을 자동 실행하므로, 페이지가 정상적으로
// 그려진다는 것은 그 기능의 Dart→네이티브 경로가 UI 문맥에서도 동작한다는
// 뜻이다.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_with_native/main.dart';

/// 목록에 보이는 기능 제목들. main.dart 의 순서와 같다.
const List<String> featureTitles = <String>[
  '#1 기기 정보',
  '#2 앱/패키지 정보',
  '#3 파일 경로',
  '#4 URL 열기',
  '#5 키-값 저장소',
  '#6 보안 저장소',
  '#7 권한 요청',
  '#8 센서 스트림',
  '#9 이미지 처리',
  '#10 연결 상태',
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('앱이 뜨고 기능 목록이 보인다', (WidgetTester tester) async {
    await tester.pumpWidget(const FlutterWithNativeApp());
    await tester.pumpAndSettle();

    expect(find.text('Flutter ↔ Native'), findsWidgets);
    // ListView 는 지연 생성이라 화면에 보이는 만큼만 만들어진다.
    // 개수를 단정하지 않고, 스크롤해서 10개를 모두 찾을 수 있는지 본다.
    for (final String title in featureTitles) {
      await tester.scrollUntilVisible(
        find.text(title),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('비교 페이지 10개가 모두 열리고 결과를 보여준다',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FlutterWithNativeApp());
    await tester.pumpAndSettle();

    for (final String title in featureTitles) {
      // 목록을 스크롤해 해당 항목을 화면에 올린 뒤 연다.
      await tester.scrollUntilVisible(
        find.text(title),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();

      // ComparisonScaffold 가 initState 에서 모든 구현을 실행한다.
      // 네이티브 왕복이 끝날 시간을 준다.
      for (int t = 0; t < 50; t++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle(const Duration(seconds: 2));

      expect(find.byType(Card), findsWidgets, reason: '$title 에 카드가 없다');

      // 어느 카드에도 예외 문구가 없어야 한다. ComparisonEntry 는 실패 시
      // 예외 문자열을 그대로 그린다.
      for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
        final String? data = text.data;
        if (data == null) {
          continue;
        }
        expect(
          data.contains('Exception') ||
              data.contains('Bad state') ||
              data.contains('Unsupported'),
          isFalse,
          reason: '$title 에 오류가 표시됨: $data',
        );
      }

      // ignore: avoid_print
      print('[smoke] OK — $title');

      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });
}
