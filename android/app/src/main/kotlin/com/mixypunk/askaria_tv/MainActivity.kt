package com.mixypunk.askaria_tv

import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.ryanheise.audioservice.AudioServiceActivity
import java.io.File

class MainActivity : AudioServiceActivity() {
    private val INSTALL_CHANNEL = "com.mixypunk.askasound/install"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, INSTALL_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.error("INVALID_PATH", "Chemin APK manquant", null)
                        return@setMethodCallHandler
                    }
                    try {
                        installApk(path)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun installApk(apkPath: String) {
        val file = File(apkPath)
        if (!file.exists()) throw Exception("Fichier introuvable : $apkPath")
        if (!file.name.endsWith(".apk", ignoreCase = true)) {
            throw SecurityException("Seuls les fichiers .apk sont autorisés pour l'installation")
        }

        // Vérification de sécurité : le fichier doit être situé dans un répertoire de l'application
        val canonicalPath = file.canonicalPath
        val allowedFiles = filesDir.canonicalPath
        val allowedCache = cacheDir.canonicalPath
        val allowedExternal = getExternalFilesDir(null)?.canonicalPath ?: ""
        val allowedExternalCache = externalCacheDir?.canonicalPath ?: ""

        val isAllowed = canonicalPath.startsWith(allowedFiles) ||
                canonicalPath.startsWith(allowedCache) ||
                (allowedExternal.isNotEmpty() && canonicalPath.startsWith(allowedExternal)) ||
                (allowedExternalCache.isNotEmpty() && canonicalPath.startsWith(allowedExternalCache))

        if (!isAllowed) {
            throw SecurityException("Accès refusé : chemin d'installation hors des répertoires applicatifs autorisés")
        }

        // Vérification des octets magiques (PK\x03\x04 pour les archives APK/ZIP) et de taille minimale (> 5 Mo)
        if (file.length() < 5 * 1024 * 1024) {
            throw SecurityException("Fichier APK corrompu ou incomplet (taille trop faible)")
        }
        val header = ByteArray(4)
        file.inputStream().use { it.read(header) }
        val isZip = header[0] == 0x50.toByte() && header[1] == 0x4B.toByte() &&
                    header[2] == 0x03.toByte() && header[3] == 0x04.toByte()
        if (!isZip) {
            throw SecurityException("Le fichier téléchargé n'est pas un package APK valide")
        }

        val uri: Uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            FileProvider.getUriForFile(this, "${applicationContext.packageName}.fileprovider", file)
        } else {
            Uri.fromFile(file)
        }
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(intent)
    }
}
