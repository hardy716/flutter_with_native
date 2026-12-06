#!/usr/bin/env bash
# 네이티브 바인딩 전체 재생성.
#
# 순서가 중요하다. JNIgen은 컴파일된 .class 파일을 파싱하므로, Kotlin 코드가
# 먼저 빌드되어 있어야 한다. 공식 가이드(packages/pigeon/native_interop_guide.md
# 5.1~5.2)가 지적하는 닭-달걀 문제를 여기서 고정한다.
#
# 사용법: ./tool/generate.sh
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> 1/3  Android Kotlin 컴파일 (JNIgen이 읽을 .class 생성)"
# jnigen 의 addGradleDeps 가 내부적으로 'flutter build apk --config-only' 와
# gradle wrapper 를 실행하므로, 여기서는 의존성만 확보해 두면 충분하다.
flutter pub get

echo "==> 2/3  Bottom-up 바인딩 (JNIgen / FFIgen)"
dart run tool/jnigen_device_info.dart
dart run tool/ffigen_device_info.dart

echo "==> 3/3  Top-down 바인딩 (Pigeon Native Interop)"
# 기능 #5부터 사용한다. 아직 pigeon 정의 파일이 없다.
if compgen -G "pigeons/*.dart" > /dev/null; then
  for f in pigeons/*.dart; do
    echo "    pigeon: $f"
    dart run pigeon --input "$f"
  done
else
  echo "    (pigeons/ 가 비어 있어 건너뜀)"
fi

echo "==> 완료"
