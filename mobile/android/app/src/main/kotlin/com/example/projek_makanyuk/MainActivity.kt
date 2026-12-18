package com.example.projek_makanyuk

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaScannerConnection
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val namaKanalSimpan = "com.kelompok1.makanyuk/simpan_gambar"
    private val namaKanalPerangkat = "com.kelompok1.makanyuk/perangkat"
    private val idKanalNotifikasi = "makanyuk_notifikasi_utama"
    private val extraPayloadNotif = "makanyuk_notif_payload"
    private val reqKamera = 7101
    private val reqNotifikasi = 7102

    private var kanalPerangkat: MethodChannel? = null
    private var hasilIzinKamera: MethodChannel.Result? = null
    private var hasilIzinNotifikasi: MethodChannel.Result? = null
    private var payloadNotifikasiTertunda: String? = null
    private var idNotifikasiBerikutnya = 2001

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        buatKanalNotifikasi()
        val payload = intent?.getStringExtra(extraPayloadNotif)
        if (!payload.isNullOrBlank()) {
            payloadNotifikasiTertunda = payload
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = intent.getStringExtra(extraPayloadNotif)
        if (!payload.isNullOrBlank()) {
            val kanal = kanalPerangkat
            if (kanal != null) {
                kanal.invokeMethod("padaNotifikasiDiketuk", payload)
                payloadNotifikasiTertunda = null
            } else {
                payloadNotifikasiTertunda = payload
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            namaKanalSimpan,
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

        val perangkat = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            namaKanalPerangkat,
        )
        kanalPerangkat = perangkat
        perangkat.setMethodCallHandler { panggilan, hasil ->
            when (panggilan.method) {
                "tampilkanNotifikasiOs" -> {
                    val judul = panggilan.argument<String>("judul")?.takeIf { it.isNotBlank() } ?: "MakanYuk!"
                    val pesan = panggilan.argument<String>("pesan") ?: ""
                    val payloadJson = panggilan.argument<String>("payload") ?: "{}"
                    val id = panggilan.argument<Int>("id") ?: (++idNotifikasiBerikutnya)
                    tampilkanNotifikasiOs(id, judul, pesan, payloadJson)
                    hasil.success(true)
                }

                "ambilNotifikasiAwal" -> {
                    val tertunda = payloadNotifikasiTertunda
                    payloadNotifikasiTertunda = null
                    hasil.success(tertunda)
                }

                "mintaIzinKamera" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                        checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
                    ) {
                        hasil.success(true)
                    } else {
                        hasilIzinKamera = hasil
                        requestPermissions(arrayOf(Manifest.permission.CAMERA), reqKamera)
                    }
                }

                "mintaIzinNotifikasi" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                    ) {
                        hasil.success(true)
                    } else {
                        hasilIzinNotifikasi = hasil
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), reqNotifikasi)
                    }
                }

                "bukaPengaturanAplikasi" -> {
                    val intent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null),
                    )
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    hasil.success(true)
                }

                else -> hasil.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val disetujui = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        when (requestCode) {
            reqKamera -> {
                hasilIzinKamera?.success(disetujui)
                hasilIzinKamera = null
            }

            reqNotifikasi -> {
                hasilIzinNotifikasi?.success(disetujui)
                hasilIzinNotifikasi = null
            }
        }
    }

    private fun buatKanalNotifikasi() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        val audioAttr = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val channel = NotificationChannel(
            idKanalNotifikasi,
            "Notifikasi MakanYuk!",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Pemberitahuan status pesanan, kurir, dan pesan CS MakanYuk!"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 250, 150, 250)
            setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION), audioAttr)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    private fun tampilkanNotifikasiOs(id: Int, judul: String, pesan: String, payloadJson: String) {
        buatKanalNotifikasi()
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return

        val ketukIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(extraPayloadNotif, payloadJson)
        }
        val flagPending = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getActivity(this, id, ketukIntent, flagPending)

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, idKanalNotifikasi)
        } else {
            Notification.Builder(this)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        val notif = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(judul)
            .setContentText(pesan)
            .setStyle(Notification.BigTextStyle().bigText(pesan))
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build()

        manager.notify(id, notif)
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
