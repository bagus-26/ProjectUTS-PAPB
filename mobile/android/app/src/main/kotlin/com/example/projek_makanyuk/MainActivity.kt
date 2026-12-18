package com.example.projek_makanyuk

import android.content.ContentValues
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val namaKanal = "com.kelompok1.makanyuk/simpan_gambar"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            namaKanal,
        ).setMethodCallHandler { panggilan, hasil ->
            if (panggilan.method != "simpanGambar") {
                hasil.notImplemented()
                return@setMethodCallHandler
            }

            try {
                val dataBase64 = panggilan.argument<String>("data")
                    ?: error("Data gambar kosong.")
                val mime = panggilan.argument<String>("mime")
                    ?.takeIf { it.isNotBlank() }
                    ?: "image/png"
                val nama = panggilan.argument<String>("nama")
                    ?.takeIf { it.isNotBlank() }
                    ?: "qris-${System.currentTimeMillis()}.png"
                val bytes = Base64.decode(dataBase64, Base64.DEFAULT)

                hasil.success(simpanGambar(bytes, mime, nama))
            } catch (galat: Exception) {
                hasil.error("SIMPAN_GAGAL", galat.message, null)
            }
        }
    }

    private fun simpanGambar(bytes: ByteArray, mime: String, nama: String): String {
        val namaBerkas = if (nama.contains('.')) nama else "$nama.png"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val nilai = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, namaBerkas)
                put(MediaStore.Images.Media.MIME_TYPE, mime)
                put(
                    MediaStore.Images.Media.RELATIVE_PATH,
                    "${Environment.DIRECTORY_PICTURES}/MakanYuk",
                )
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }

            val resolver = contentResolver
            val uri = resolver.insert(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                nilai,
            ) ?: error("Galeri tidak dapat diakses.")

            try {
                resolver.openOutputStream(uri)?.use { keluaran ->
                    keluaran.write(bytes)
                } ?: error("Gagal menulis gambar ke galeri.")

                nilai.clear()
                nilai.put(MediaStore.Images.Media.IS_PENDING, 0)
                resolver.update(uri, nilai, null, null)
            } catch (galat: Exception) {
                resolver.delete(uri, null, null)
                throw galat
            }

            return uri.toString()
        }

        val folder = File(
            getExternalFilesDir(Environment.DIRECTORY_PICTURES) ?: filesDir,
            "MakanYuk",
        )
        folder.mkdirs()
        val berkas = File(folder, namaBerkas)
        FileOutputStream(berkas).use { keluaran ->
            keluaran.write(bytes)
        }
        MediaScannerConnection.scanFile(
            this,
            arrayOf(berkas.absolutePath),
            arrayOf(mime),
            null,
        )

        return berkas.absolutePath
    }
}
