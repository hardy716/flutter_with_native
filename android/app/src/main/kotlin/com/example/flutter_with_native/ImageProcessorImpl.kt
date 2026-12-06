package com.example.flutter_with_native

/**
 * Pigeon Native Interop 의 Android 구현체 — 이미지 처리.
 *
 * 연산 자체는 단순하다. 의미가 있는 것은 **얼마나 많은 바이트가 경계를
 * 넘는가**다. Pigeon Native Interop 에서 ByteArray 는 버퍼 인코딩을 거치지
 * 않고 직접 전달된다.
 *
 * `@async` 가 아니므로 이 메서드는 **호출한 Dart isolate 의 스레드에서
 * 그대로 실행된다.** 4MB 이미지라면 수 밀리초가 걸리고, UI isolate 에서
 * 부르면 그만큼 프레임이 밀린다. 그래서 Dart 쪽에서 Isolate.run 으로
 * 감싸는 경로도 함께 제공한다.
 */
class ImageProcessorImpl : ImageProcessorApi {
  override fun grayscale(rgba: ByteArray): ByteArray {
    val out = ByteArray(rgba.size)
    var i = 0
    while (i + 3 < rgba.size) {
      // toInt() and 0xFF 로 부호 없는 값으로 되돌린다. Kotlin 의 Byte 는
      // 부호 있는 8비트라 그대로 쓰면 음수가 섞인다.
      val r = rgba[i].toInt() and 0xFF
      val g = rgba[i + 1].toInt() and 0xFF
      val b = rgba[i + 2].toInt() and 0xFF
      // ITU-R BT.601 휘도.
      val y = ((r * 299 + g * 587 + b * 114) / 1000).coerceIn(0, 255)
      val v = y.toByte()
      out[i] = v
      out[i + 1] = v
      out[i + 2] = v
      out[i + 3] = rgba[i + 3]
      i += 4
    }
    return out
  }

  /** 입력을 그대로 돌려준다. 전송 비용만 재기 위한 메서드다. */
  override fun echoBytes(data: ByteArray): ByteArray = data

  override fun averageLuminance(rgba: ByteArray): Double {
    if (rgba.size < 4) {
      return 0.0
    }
    var sum = 0L
    var count = 0L
    var i = 0
    while (i + 3 < rgba.size) {
      val r = rgba[i].toInt() and 0xFF
      val g = rgba[i + 1].toInt() and 0xFF
      val b = rgba[i + 2].toInt() and 0xFF
      sum += (r * 299 + g * 587 + b * 114) / 1000
      count += 1
      i += 4
    }
    return if (count == 0L) 0.0 else sum.toDouble() / count.toDouble()
  }
}
