package com.example.flutter_with_native

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Pigeon Native Interop 의 Android 구현체 — Android Keystore 기반.
 *
 * 평문은 저장하지 않는다. AES-256-GCM 으로 암호화하고, 키는 Android
 * Keystore 안에 둔다(앱 프로세스로 키 바이트가 나오지 않는다).
 *
 * `@async` 가 붙은 Pigeon 메서드는 `suspend fun` 으로 생성된다. 그래서
 * `withContext(Dispatchers.IO)` 로 암복호화를 IO 디스패처에 넘길 수 있다.
 * Pigeon Native Interop 의 동기 메서드였다면 호출한 Dart isolate 의 스레드가
 * 그동안 멈췄을 것이다.
 */
class SecureStorageImpl(context: Context) : SecureStorageApi {
  private val prefs = context.getSharedPreferences(STORE_NAME, Context.MODE_PRIVATE)

  override suspend fun write(key: String, value: String) = withContext(Dispatchers.IO) {
    val cipher = Cipher.getInstance(TRANSFORMATION)
    cipher.init(Cipher.ENCRYPT_MODE, secretKey())
    val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))

    // iv 와 ciphertext 를 함께 저장한다. GCM 의 iv 는 비밀이 아니다.
    val packed = cipher.iv + encrypted
    prefs.edit().putString(key, Base64.encodeToString(packed, Base64.NO_WRAP)).apply()
  }

  override suspend fun read(key: String): String? = withContext(Dispatchers.IO) {
    val stored = prefs.getString(key, null) ?: return@withContext null
    val packed = Base64.decode(stored, Base64.NO_WRAP)
    if (packed.size <= IV_LENGTH) {
      return@withContext null
    }
    val cipher = Cipher.getInstance(TRANSFORMATION)
    cipher.init(
      Cipher.DECRYPT_MODE,
      secretKey(),
      GCMParameterSpec(TAG_BITS, packed, 0, IV_LENGTH),
    )
    String(
      cipher.doFinal(packed, IV_LENGTH, packed.size - IV_LENGTH),
      Charsets.UTF_8,
    )
  }

  override suspend fun delete(key: String): Boolean = withContext(Dispatchers.IO) {
    if (!prefs.contains(key)) {
      return@withContext false
    }
    prefs.edit().remove(key).apply()
    true
  }

  override suspend fun deleteAll(): Long = withContext(Dispatchers.IO) {
    val count = prefs.all.size.toLong()
    prefs.edit().clear().apply()
    count
  }

  /** Keystore 에 키가 없으면 만들고, 있으면 가져온다. */
  private fun secretKey(): SecretKey {
    val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
    (keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let {
      return it.secretKey
    }
    val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
    generator.init(
      KeyGenParameterSpec.Builder(
        KEY_ALIAS,
        KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
      )
        .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
        .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
        .setKeySize(256)
        .build()
    )
    return generator.generateKey()
  }

  private companion object {
    const val STORE_NAME = "flutter_with_native.secure"
    const val KEYSTORE = "AndroidKeyStore"
    const val KEY_ALIAS = "flutter_with_native.secure.aes"
    const val TRANSFORMATION = "AES/GCM/NoPadding"
    const val IV_LENGTH = 12
    const val TAG_BITS = 128
  }
}
