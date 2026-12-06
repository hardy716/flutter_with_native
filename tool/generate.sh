#!/usr/bin/env bash
# 네이티브 바인딩 전체 재생성.
#
# 순서가 중요하다. JNIgen 은 컴파일된 .class 파일을 파싱하므로 Kotlin 코드가
# 먼저 빌드돼 있어야 한다. 공식 가이드
# (flutter/packages packages/pigeon/native_interop_guide.md 5.1~5.2)가
# 지적하는 닭-달걀 문제를 여기서 고정한다.
#
# Pigeon 스키마를 처음 만들거나 바꿨다면 2단계가 한 번 실패하는 것이 정상이다.
# 그때는 네이티브 구현체를 맞춰 쓰고 이 스크립트를 다시 돌리면 된다.
#
# 사용법: ./tool/generate.sh
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> 1/4  의존성"
flutter pub get

echo "==> 2/4  Bottom-up 바인딩 (JNIgen / FFIgen)"
# 플랫폼당 설정 하나. 기능이 늘면 그 안의 목록에 추가한다.
dart run tool/jnigen_android.dart
dart run tool/ffigen_apple.dart

echo "==> 3/4  Kotlin 컴파일 (Pigeon 의 JNIgen 단계가 읽을 .class 생성)"
# `flutter build apk` 가 아니라 gradle 태스크를 직접 부른다.
#
# 스키마의 시그니처 모양을 바꾸면(예: @async 추가/제거) 생성 파일 둘의
# 세대가 잠시 어긋난다. native_interop.g.dart 는 새 스키마로, g.jni.dart 는
# 이전에 컴파일된 Kotlin 으로 생성되기 때문이다. 이 상태에서
# `flutter build apk` 를 돌리면 Dart 컴파일이 먼저 실패해 교착에 빠진다.
# compileReleaseKotlin 은 Dart 를 건드리지 않는다.
(cd android && ./gradlew compileReleaseKotlin -q)

echo "==> 4/4  Top-down 바인딩 (Pigeon Native Interop)"
if compgen -G "pigeons/*.dart" > /dev/null; then
  for f in pigeons/*.dart; do
    echo "    pigeon: $f"
    dart run pigeon --input "$f"
  done
else
  echo "    (pigeons/ 가 비어 있어 건너뜀)"
fi

# ffigen/swiftgen 이 AST 추출 중 남기는 임시 오브젝트 파일. 커밋 금지.
rm -f ios/Runner_objc_gen/*.o

echo "==> 완료"
