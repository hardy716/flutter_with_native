package com.example.flutter_with_native

import android.content.Context
import android.content.SharedPreferences

/**
 * Pigeon Native Interop 의 Android 구현체.
 *
 * Bottom-up(JNIgen) 과 결정적으로 다른 점은 **이 파일이 존재한다**는 것이다.
 * 기능 #1~#4 에서는 Kotlin 코드를 한 줄도 쓰지 않았다. Top-down 은 반대로,
 * Dart 계약을 먼저 정하고 그 구현을 각 플랫폼에 직접 작성한다.
 *
 * 대신 Dart 쪽에는 플랫폼 분기도, JNI 참조 해제도 없다. 그 복잡도가 전부
 * 이 파일 안으로 들어왔다.
 *
 * 구현해야 하는 인터페이스(`KeyValueStoreApi`)는 pigeons/key_value_store.dart
 * 에서 생성된 것이다. 시그니처를 바꾸려면 Dart 정의 파일을 고치고 다시
 * 생성해야 한다 — 여기서 임의로 바꾸면 컴파일이 깨진다. 그것이 타입 안전성의
 * 실체다.
 */
class KeyValueStoreImpl(context: Context) : KeyValueStoreApi {
  private val prefs: SharedPreferences =
    context.getSharedPreferences(STORE_NAME, Context.MODE_PRIVATE)

  override fun setString(key: String, value: String) {
    prefs.edit().putString(key, value).apply()
  }

  override fun getString(key: String): String? = prefs.getString(key, null)

  override fun remove(key: String): Boolean {
    if (!prefs.contains(key)) {
      return false
    }
    prefs.edit().remove(key).apply()
    return true
  }

  override fun keys(): List<String> = prefs.all.keys.toList()

  override fun clear(): Long {
    val count = prefs.all.size.toLong()
    prefs.edit().clear().apply()
    return count
  }

  companion object {
    const val STORE_NAME = "flutter_with_native.kv"
  }
}
