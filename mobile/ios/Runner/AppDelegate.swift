import Flutter
import Photos
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SimpanGambarPlugin")
    SimpanGambarPlugin.register(with: registrar)
  }
}

/// Menyimpan gambar (misalnya QRIS) dari WebView ke galeri perangkat iOS.
final class SimpanGambarPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let kanal = FlutterMethodChannel(
      name: "com.kelompok1.makanyuk/simpan_gambar",
      binaryMessenger: registrar.messenger()
    )
    let instans = SimpanGambarPlugin()
    registrar.addMethodCallDelegate(instans, channel: kanal)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "simpanGambar" else {
      result(FlutterMethodNotImplemented)
      return
    }

    guard
      let argumen = call.arguments as? [String: Any],
      let dataBase64 = argumen["data"] as? String,
      let data = Data(base64Encoded: dataBase64),
      let gambar = UIImage(data: data)
    else {
      result(FlutterError(
        code: "SIMPAN_GAGAL",
        message: "Data gambar tidak valid.",
        details: nil
      ))
      return
    }

    let simpan: () -> Void = {
      PHPhotoLibrary.shared().performChanges({
        PHAssetChangeRequest.creationRequestForAsset(from: gambar)
      }) { sukses, galat in
        DispatchQueue.main.async {
          if sukses {
            result("tersimpan")
          } else {
            result(FlutterError(
              code: "SIMPAN_GAGAL",
              message: galat?.localizedDescription ?? "Gagal menyimpan gambar ke galeri.",
              details: nil
            ))
          }
        }
      }
    }

    if #available(iOS 14, *) {
      PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
        DispatchQueue.main.async {
          guard status == .authorized || status == .limited else {
            result(FlutterError(
              code: "SIMPAN_GAGAL",
              message: "Izin menyimpan ke galeri diperlukan.",
              details: nil
            ))
            return
          }
          simpan()
        }
      }
    } else {
      PHPhotoLibrary.requestAuthorization { status in
        DispatchQueue.main.async {
          guard status == .authorized else {
            result(FlutterError(
              code: "SIMPAN_GAGAL",
              message: "Izin menyimpan ke galeri diperlukan.",
              details: nil
            ))
            return
          }
          simpan()
        }
      }
    }
  }
}
