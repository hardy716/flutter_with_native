#!/usr/bin/env python3
"""Xcode 프로젝트(ios/Runner.xcodeproj)에 소스 파일을 등록한다.

경로는 ios/Runner/ 기준 상대 경로다. 상위로 올라가는 경로도 된다
(예: ../Runner_objc_gen/SecureStorage.g.m).

Flutter 의 iOS 템플릿은 아직 PBXFileSystemSynchronizedRootGroup 을 쓰지 않아서,
디렉터리에 파일을 넣어도 자동으로 빌드에 포함되지 않는다. project.pbxproj 의
네 군데(PBXFileReference, PBXBuildFile, 그룹 children, Sources 빌드 페이즈)에
직접 넣어야 한다.

사용법: python3 tool/add_ios_source.py MyFile.swift [...]
"""

import re
import sys
import pathlib

PBXPROJ = pathlib.Path(__file__).resolve().parent.parent / "ios/Runner.xcodeproj/project.pbxproj"
# 새 항목을 끼워 넣을 기준이 되는, 템플릿이 항상 포함하는 파일
ANCHOR = "AppDelegate.swift"


def add(source: str, text: str) -> str:
    if source in text:
        print(f"  건너뜀 (이미 등록됨): {source}")
        return text

    used = set(re.findall(r"\b[0-9A-F]{24}\b", text))

    def new_id() -> str:
        i = 0
        while True:
            cand = f"{abs(hash(source)) % (16**8):08X}{i:016X}"
            if cand not in used:
                used.add(cand)
                return cand
            i += 1

    file_ref, build_file = new_id(), new_id()

    file_type = {
        ".swift": "sourcecode.swift",
        ".m": "sourcecode.c.objc",
        ".h": "sourcecode.c.h",
        ".c": "sourcecode.c.c",
    }[pathlib.Path(source).suffix]

    insertions = [
        # 1) PBXFileReference
        (
            rf"^\t\t[0-9A-F]{{24}} /\* {ANCHOR} \*/ = \{{isa = PBXFileReference.*$",
            f'\n\t\t{file_ref} /* {source} */ = {{isa = PBXFileReference; '
            f"fileEncoding = 4; lastKnownFileType = {file_type}; "
            f'name = {pathlib.Path(source).name}; path = {source}; '
            f'sourceTree = "<group>"; }};',
        ),
        # 2) PBXBuildFile
        (
            rf"^\t\t[0-9A-F]{{24}} /\* {ANCHOR} in Sources \*/ = \{{isa = PBXBuildFile.*$",
            f"\n\t\t{build_file} /* {source} in Sources */ = {{isa = PBXBuildFile; "
            f"fileRef = {file_ref} /* {source} */; }};",
        ),
        # 3) Runner 그룹의 children
        (
            rf"^\t{{4}}[0-9A-F]{{24}} /\* {ANCHOR} \*/,$",
            f"\n\t\t\t\t{file_ref} /* {source} */,",
        ),
        # 4) Sources 빌드 페이즈
        (
            rf"^\t{{4}}[0-9A-F]{{24}} /\* {ANCHOR} in Sources \*/,$",
            f"\n\t\t\t\t{build_file} /* {source} in Sources */,",
        ),
    ]

    if file_type == "sourcecode.c.h":
        # 헤더는 컴파일 대상이 아니므로 Sources 빌드 페이즈에서 제외한다.
        insertions = [i for i in insertions if "in Sources" not in i[1]]

    for pattern, addition in insertions:
        match = re.search(pattern, text, re.M)
        if match is None:
            raise SystemExit(f"기준 항목을 찾지 못했습니다: {pattern}")
        text = text[: match.end()] + addition + text[match.end() :]

    print(f"  등록: {source}")
    return text


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 1
    text = PBXPROJ.read_text()
    for source in argv:
        text = add(source, text)
    PBXPROJ.write_text(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
