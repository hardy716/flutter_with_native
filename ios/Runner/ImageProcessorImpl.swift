import Foundation

/// Pigeon Native Interop 의 iOS 구현체 — 이미지 처리.
///
/// Android 구현과 같은 알고리즘(BT.601 휘도)을 쓴다. 두 플랫폼이 같은 결과를
/// 내야 비교가 성립한다.
///
/// 시그니처에 주목할 것: `[UInt8]` 이다. platform channel 기반 Pigeon 이라면
/// `FlutterStandardTypedData` 가 됐을 자리다. FFI 경로에서는 바이트 배열이
/// 코덱을 거치지 않고 그대로 넘어오므로 Flutter 타입이 끼어들지 않는다.
final class ImageProcessorImpl: NSObject, ImageProcessorApi {
  func grayscale(rgba: [UInt8]) throws -> [UInt8] {
    var output = [UInt8](repeating: 0, count: rgba.count)
    var i = 0
    while i + 3 < rgba.count {
      let r = Int(rgba[i])
      let g = Int(rgba[i + 1])
      let b = Int(rgba[i + 2])
      let y = UInt8(min(255, max(0, (r * 299 + g * 587 + b * 114) / 1000)))
      output[i] = y
      output[i + 1] = y
      output[i + 2] = y
      output[i + 3] = rgba[i + 3]
      i += 4
    }
    return output
  }

  /// 입력을 그대로 돌려준다. 전송 비용만 재기 위한 메서드다.
  func echoBytes(data: [UInt8]) throws -> [UInt8] { data }

  func averageLuminance(rgba: [UInt8]) throws -> Double {
    guard rgba.count >= 4 else { return 0 }
    var sum = 0
    var count = 0
    var i = 0
    while i + 3 < rgba.count {
      let r = Int(rgba[i])
      let g = Int(rgba[i + 1])
      let b = Int(rgba[i + 2])
      sum += (r * 299 + g * 587 + b * 114) / 1000
      count += 1
      i += 4
    }
    return count == 0 ? 0 : Double(sum) / Double(count)
  }
}
