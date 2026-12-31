package com.slp.platelog

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Locks the key of the encrypted backups with one of the Android Keystore,
 * which never leaves the phone and isn't in Android's own backups. Not bound to
 * the screen lock: the automatic backup runs without the lifter.
 */
object KeyVault {
    private const val STORE = "AndroidKeyStore"
    private const val ALIAS = "backup_key"
    private const val CIPHER = "AES/GCM/NoPadding"
    private const val NONCE_LENGTH = 12
    private const val TAG_BITS = 128

    /** The nonce, which the Keystore picks, and what follows from it. */
    fun wrap(key: ByteArray): ByteArray {
        val cipher = Cipher.getInstance(CIPHER)
        cipher.init(Cipher.ENCRYPT_MODE, ownKey() ?: newKey())
        return cipher.iv + cipher.doFinal(key)
    }

    fun unwrap(wrapped: ByteArray): ByteArray {
        val cipher = Cipher.getInstance(CIPHER)
        val nonce = GCMParameterSpec(TAG_BITS, wrapped, 0, NONCE_LENGTH)
        cipher.init(Cipher.DECRYPT_MODE, checkNotNull(ownKey()), nonce)
        return cipher.doFinal(wrapped, NONCE_LENGTH, wrapped.size - NONCE_LENGTH)
    }

    fun forget() = store().deleteEntry(ALIAS)

    private fun store() = KeyStore.getInstance(STORE).apply { load(null) }

    private fun ownKey(): SecretKey? = store().getKey(ALIAS, null) as SecretKey?

    private fun newKey(): SecretKey =
        KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, STORE).run {
            init(
                KeyGenParameterSpec.Builder(
                    ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build(),
            )
            generateKey()
        }
}
