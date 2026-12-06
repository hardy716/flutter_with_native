import 'package:objective_c/objective_c.dart';

import '../../../gen/ios/apple_bindings.dart';
import '../url_launcher.dart';

/// FFIgen 바인딩을 통한 iOS 구현 (Bottom-up).
///
/// **`UIApplication` 은 메인 스레드 전용이다.** 공식 FFIgen 문서가 명시한다 —
/// "UI-related Objective-C calls must run on the iOS main platform thread."
///
/// Flutter의 루트 isolate는 플랫폼 메인 스레드에서 돈다(thread merging).
/// 따라서 평범한 UI 코드에서 부르는 것은 안전하다. 문제는 백그라운드
/// isolate다. 거기서 부르면 UIKit을 잘못된 스레드에서 건드리게 된다.
///
/// MethodChannel에는 이 위험이 없다. 메시지가 항상 플랫폼 스레드로
/// 디스패치되기 때문이다. 이것이 "직접 호출"의 대가다.
class FfiGenUrlLauncher implements SyncUrlLauncher {
  const FfiGenUrlLauncher();

  @override
  String get label => 'FFIgen';

  @override
  Future<bool> canOpen(String url) async => canOpenSync(url);

  @override
  Future<bool> open(String url) async => openSync(url);

  @override
  bool canOpenSync(String url) {
    final NSURL? parsed = _parse(url);
    if (parsed == null) {
      return false;
    }
    return UIApplication.getSharedApplication().canOpenURL(parsed);
  }

  @override
  bool openSync(String url) {
    final NSURL? parsed = _parse(url);
    if (parsed == null) {
      return false;
    }
    final UIApplication application = UIApplication.getSharedApplication();
    if (!application.canOpenURL(parsed)) {
      return false;
    }
    // openURL:options:completionHandler: 는 결과를 블록으로 돌려준다.
    // 여기서는 완료를 기다리지 않고 요청만 넣는다. 완료 블록을 쓰려면
    // ObjCBlock 을 만들어야 하고, 그 블록이 실행되는 스레드도 따져야 한다.
    application.openURL$1(parsed, options: NSDictionary.dictionary());
    return true;
  }

  static NSURL? _parse(String url) => NSURL.URLWithString(url.toNSString());
}
