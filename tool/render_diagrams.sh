#!/usr/bin/env bash
# README 다이어그램을 PNG 로 렌더한다.
#
# docs-src/diagrams/*.mmd 를 라이트/다크 두 벌로 만들어 assets/diagrams 에 넣는다.
# README 는 <picture> 로 둘을 묶어 뷰어 테마에 맞춰 보여준다.
#
# 사용법: ./tool/render_diagrams.sh
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p assets/diagrams

for src in docs-src/diagrams/*.mmd; do
  name="$(basename "$src" .mmd)"
  echo "==> $name"
  npx -y @mermaid-js/mermaid-cli@latest \
    -i "$src" -o "assets/diagrams/$name-light.png" \
    -t default -b transparent -s 2 --quiet
  npx -y @mermaid-js/mermaid-cli@latest \
    -i "$src" -o "assets/diagrams/$name-dark.png" \
    -t dark -b transparent -s 2 --quiet
done

echo "==> 완료"
