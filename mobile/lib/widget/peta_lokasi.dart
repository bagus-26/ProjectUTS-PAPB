import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../layanan/peta_tile.dart';
import '../umum/bahasa.dart';
import '../umum/tema_warna.dart';

/// Peta OpenStreetMap dengan tile cadangan, cache, dan tombol coba lagi.
///
/// Dipakai bersama oleh peta alamat di checkout, dialog alamat akun, dan
/// rincian pesanan supaya konfigurasi tile, User-Agent, serta penanganan
/// kegagalan muat selalu sama.
class PetaLokasi extends StatefulWidget {
  const PetaLokasi({
    super.key,
    required this.tinggi,
    required this.initialCenter,
    this.initialZoom = 14,
    this.mapController,
    this.onTap,
    this.onMapReady,
    this.interactionOptions,
    this.children = const <Widget>[],
    this.borderRadius = 12,
  });

  final double tinggi;
  final LatLng initialCenter;
  final double initialZoom;
  final MapController? mapController;
  final TapCallback? onTap;
  final VoidCallback? onMapReady;
  final InteractionOptions? interactionOptions;

  /// Lapisan tambahan di atas tile, mis. polyline dan marker.
  final List<Widget> children;
  final double borderRadius;

  @override
  State<PetaLokasi> createState() => _PetaLokasiState();
}

class _PetaLokasiState extends State<PetaLokasi>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final StreamController<void> _pemicuReset =
      StreamController<void>.broadcast();
  late final TileProvider _penyedia;

  int _galatBeruntun = 0;
  bool _gagal = false;
  int _percobaanOtomatis = 0;
  Timer? _cobaUlangOtomatis;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _penyedia = PenyediaTilePeta(
      headers: const <String, String>{'User-Agent': agenPeta},
      onBerhasil: _padaTileBerhasil,
      onGagal: _padaTileGagal,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cobaUlangOtomatis?.cancel();
    _pemicuReset.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _gagal) {
      _mintaMuatUlang();
    }
  }

  void _padaTileBerhasil() {
    if (!mounted) return;
    _galatBeruntun = 0;
    _percobaanOtomatis = 0;
    _cobaUlangOtomatis?.cancel();
    _cobaUlangOtomatis = null;
    if (_gagal) setState(() => _gagal = false);
  }

  void _padaTileGagal() {
    if (!mounted) return;
    _galatBeruntun++;
    if (_galatBeruntun < 2) return;

    if (!_gagal) setState(() => _gagal = true);
    if (_cobaUlangOtomatis == null || !_cobaUlangOtomatis!.isActive) {
      _jadwalkanCobaLagi();
    }
  }

  void _jadwalkanCobaLagi() {
    if (!mounted || !_gagal) return;
    final jedaDetik = switch (_percobaanOtomatis) {
      0 => 8,
      1 => 15,
      2 => 30,
      _ => 60,
    };
    _cobaUlangOtomatis?.cancel();
    _cobaUlangOtomatis = Timer(Duration(seconds: jedaDetik), () {
      if (!mounted || !_gagal) return;
      _percobaanOtomatis++;
      _mintaMuatUlang();
    });
  }

  void _mintaMuatUlang() {
    if (!mounted) return;
    _galatBeruntun = 0;
    _percobaanOtomatis = 0;
    _cobaUlangOtomatis?.cancel();
    _cobaUlangOtomatis = null;
    _pemicuReset.add(null);
    if (_gagal) _jadwalkanCobaLagi();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final warnaLatar = TemaWarna.latarInput(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        height: widget.tinggi,
        child: Stack(
          children: <Widget>[
            FlutterMap(
              mapController: widget.mapController,
              options: MapOptions(
                initialCenter: widget.initialCenter,
                initialZoom: widget.initialZoom,
                backgroundColor: warnaLatar,
                interactionOptions:
                    widget.interactionOptions ?? const InteractionOptions(),
                onTap: widget.onTap,
                onMapReady: widget.onMapReady,
              ),
              children: <Widget>[
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.kelompok1.makanyuk',
                  tileProvider: _penyedia,
                  reset: _pemicuReset.stream,
                  evictErrorTileStrategy:
                      EvictErrorTileStrategy.notVisibleRespectMargin,
                  errorTileCallback: (tile, error, stackTrace) {
                    debugPrint(
                      '[peta] tile ${tile.coordinates} gagal dimuat: $error',
                    );
                  },
                ),
                ...widget.children,
                const Positioned(
                  right: 4,
                  bottom: 4,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xB8FFFFFF),
                        borderRadius: BorderRadius.all(Radius.circular(4)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        child: Text(
                          '© OpenStreetMap · © CARTO',
                          style: TextStyle(
                            fontSize: 8.5,
                            height: 1.2,
                            color: Color(0xDD000000),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_gagal)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _mintaMuatUlang,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: TemaWarna.latarKartu(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: TemaWarna.garisBatas(context),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.refresh_rounded,
                                size: 14,
                                color: TemaWarna.aksenUtama(context),
                              ),
                              const SizedBox(width: 4),
                              Teks(
                                'Peta gagal dimuat',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: TemaWarna.teksIsi(context),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Teks(
                                'Coba lagi',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: TemaWarna.aksenHarga(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
