package tw.dageng.ziwei

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** 金鑰留在 Android Keystore；密文置於不參與裝置備份的目錄。 */
object SecureCredentials {
    private const val alias = "tw.dageng.ziwei.credentials.v1"
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(alias, null)
        if (existing != null) return existing as SecretKey
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        }.generateKey()
    }
    fun register(context: Context, messenger: BinaryMessenger) {
        val file = AtomicFile(File(context.noBackupFilesDir, "credentials.bin"))
        MethodChannel(messenger, "tw.dageng.ziwei/secrets").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "read" -> {
                        if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) result.success(null)
                        else {
                            val bytes = file.readFully()
                            require(bytes.size >= 30 && bytes[0].toInt() == 1 && bytes[1].toInt() == 12) { "Invalid credentials file" }
                            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                            cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes.copyOfRange(2, 14)))
                            result.success(String(cipher.doFinal(bytes.copyOfRange(14, bytes.size)), Charsets.UTF_8))
                        }
                    }
                    "write" -> {
                        val value = requireNotNull(call.argument<String>("value"))
                        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                        cipher.init(Cipher.ENCRYPT_MODE, key())
                        val bytes = byteArrayOf(1, 12) + cipher.iv + cipher.doFinal(value.toByteArray(Charsets.UTF_8))
                        val stream = file.startWrite()
                        try { stream.write(bytes); file.finishWrite(stream) }
                        catch (e: Exception) { file.failWrite(stream); throw e }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("credentials", "Unable to access device credential store", e.javaClass.simpleName) }
        }
    }
}
