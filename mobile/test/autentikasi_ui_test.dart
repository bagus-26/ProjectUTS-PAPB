import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:projek_makanyuk/halaman/halaman_daftar.dart';
import 'package:projek_makanyuk/halaman/halaman_login.dart';
import 'package:projek_makanyuk/halaman/halaman_lupa_password.dart';
import 'package:projek_makanyuk/halaman/halaman_onboarding.dart';
import 'package:projek_makanyuk/halaman/halaman_splash.dart';
import 'package:projek_makanyuk/layanan/layanan_api.dart';
import 'package:projek_makanyuk/layanan/sesi_auth.dart';
import 'package:projek_makanyuk/model/kurir.dart';
import 'package:projek_makanyuk/model/pengguna.dart';
import 'package:projek_makanyuk/model/produk.dart';
import 'package:projek_makanyuk/pengelola/pengelola_auth.dart';
import 'package:projek_makanyuk/pengelola/pengelola_keranjang.dart';
import 'package:projek_makanyuk/pengelola/pengelola_notifikasi.dart';
import 'package:projek_makanyuk/pengelola/pengelola_tema.dart';
import 'package:projek_makanyuk/umum/bahasa.dart';
import 'package:projek_makanyuk/umum/tema_warna.dart';
import 'package:projek_makanyuk/widget/dekorasi_autentikasi.dart';

Widget _bungkusAplikasi(Widget child) {
  final api = LayananApi();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<PengelolaAuth>(create: (_) => PengelolaAuth()),
      ChangeNotifierProvider<PengelolaKeranjang>(
        create: (_) => PengelolaKeranjang(api),
      ),
      ChangeNotifierProvider<PengelolaNotifikasi>(
        create: (_) => PengelolaNotifikasi(api),
      ),
      ChangeNotifierProvider<PengelolaTema>(create: (_) => PengelolaTema()),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: Bahasa.daftarLocale,
      home: child,
    ),
  );
}

void _aturLocale(WidgetTester tester, Locale locale) {
  tester.platformDispatcher.localeTestValue = locale;
  addTearDown(tester.platformDispatcher.clearLocaleTestValue);
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SesiAuth.sudahOnboarding = false;
    SesiAuth.modeTema = 'light';
  });

  testWidgets('Splash screen berpindah ke OnBoarding saat belum login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    _aturLocale(tester, const Locale('id'));

    await tester.pumpWidget(
      _bungkusAplikasi(
        const HalamanSplash(jedaNavigasi: Duration(milliseconds: 50)),
      ),
    );

    expect(find.byType(LogoMakanYuk), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();

    expect(find.byType(HalamanOnboarding), findsOneWidget);
    expect(find.textContaining('Pesan Makanan'), findsOneWidget);
  });

  testWidgets('Alur OnBoarding 1 -> OnBoarding 2 -> Login berjalan lancar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    _aturLocale(tester, const Locale('id'));

    await tester.pumpWidget(_bungkusAplikasi(const HalamanOnboarding()));
    await tester.pumpAndSettle();

    expect(find.text('Pesan Makanan\nJadi Lebih Mudah!'), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HalamanOnboarding),
        matching: find.byType(AnimatedContainer),
      ),
      findsNWidgets(2),
    );

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.text('Pengantaran\nCepat & Aman!'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();

    expect(find.byType(HalamanLogin), findsOneWidget);
    expect(find.text('Login dengan Google'), findsOneWidget);
  });

  testWidgets(
    'Login screen menampilkan semua elemen, validasi kosong, dan navigasi ke Daftar',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      _aturLocale(tester, const Locale('id'));

      await tester.pumpWidget(_bungkusAplikasi(const HalamanLogin()));
      await tester.pumpAndSettle();

      expect(find.text('Username / Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('atau'), findsOneWidget);
      expect(find.text('Login dengan Google'), findsOneWidget);
      expect(find.textContaining('Belum punya akun?'), findsOneWidget);

      // Uji toggle sembunyikan password
      final fieldPassword = tester.widget<TextField>(
        find.byType(TextField).last,
      );
      expect(fieldPassword.obscureText, isTrue);

      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pump();
      final fieldSetelahToggle = tester.widget<TextField>(
        find.byType(TextField).last,
      );
      expect(fieldSetelahToggle.obscureText, isFalse);

      // Uji validasi kosong
      await tester.tap(find.text('Login'));
      await tester.pump();
      expect(find.text('Username atau email wajib diisi.'), findsOneWidget);
      expect(find.text('Password wajib diisi.'), findsOneWidget);

      // Navigasi ke Daftar Akun
      await tester.tap(find.textContaining('Daftar di sini'));
      await tester.pumpAndSettle();
      expect(find.byType(HalamanDaftar), findsOneWidget);
    },
  );

  testWidgets(
    'Daftar Akun menampilkan 4 input, validasi, dan kembali ke Login',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      _aturLocale(tester, const Locale('id'));

      await tester.pumpWidget(_bungkusAplikasi(const HalamanLogin()));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Daftar di sini'));
      await tester.pumpAndSettle();

      expect(find.text('Daftar Akun'), findsOneWidget);
      expect(find.text('Nama Lengkap'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Nomor Handphone'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Daftar'), findsOneWidget);
      expect(find.text('atau daftar dengan'), findsOneWidget);
      expect(find.byType(IkonGoogle), findsOneWidget);

      await tester.tap(find.text('Daftar'));
      await tester.pump();
      expect(find.text('Nama lengkap minimal 3 karakter.'), findsOneWidget);
      expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
      expect(find.text('Nomor handphone minimal 8 digit.'), findsOneWidget);
      expect(find.text('Password minimal 6 karakter.'), findsOneWidget);

      await tester.tap(find.textContaining('Login di sini'));
      await tester.pumpAndSettle();
      expect(find.byType(HalamanLogin), findsOneWidget);
    },
  );

  testWidgets(
    'Lupa password membuka halaman pemulihan dan memvalidasi input kosong',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      _aturLocale(tester, const Locale('id'));

      await tester.pumpWidget(_bungkusAplikasi(const HalamanLogin()));
      await tester.pumpAndSettle();

      expect(find.text('Lupa password?'), findsOneWidget);
      await tester.tap(find.text('Lupa password?'));
      await tester.pumpAndSettle();

      expect(find.byType(HalamanLupaPassword), findsOneWidget);
      await tester.tap(find.text('Kirim Kode Reset'));
      await tester.pump();

      expect(
        find.text('Email, username, atau nomor HP wajib diisi.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Tombol Google punya Semantics dan PengelolaTema mengubah mode gelap',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      _aturLocale(tester, const Locale('id'));

      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_bungkusAplikasi(const HalamanLogin()));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Login dengan Google'), findsOneWidget);
      handle.dispose();

      final tema = PengelolaTema();
      expect(tema.isGelap, isFalse);
      await tema.aturModeGelap(true);
      expect(tema.isGelap, isTrue);
      expect(SesiAuth.modeTema, 'dark');
      await tema.aturModeGelap(false);
      await tema.aturMode(ThemeMode.system);
      expect(tema.mengikutiSistem, isTrue);
      expect(SesiAuth.modeTema, 'system');
    },
  );

  testWidgets(
    'Mode gelap memperbarui palet TemaWarna dan Login tetap terbaca',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      _aturLocale(tester, const Locale('id'));

      late Color latarTerbaca;
      late Color teksTerbaca;

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            scaffoldBackgroundColor: TemaWarna.gelapLatar,
          ),
          home: Builder(
            builder: (ctx) {
              latarTerbaca = TemaWarna.latarHalaman(ctx);
              teksTerbaca = TemaWarna.teksIsi(ctx);
              return const HalamanLogin();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(latarTerbaca, TemaWarna.gelapLatar);
      expect(teksTerbaca, TemaWarna.gelapTeksUtama);
      expect(find.text('Login'), findsOneWidget);

      final kurir = Kurir.fromJson({
        'id': 1,
        'nama': 'Kurir Toko — Area Kampus',
        'wilayah': 'Sekitar ITSK RS dr. Soepraoen',
        'tarif': 5000,
        'jarak_km': 7.4,
        'ongkos_kirim': 18500,
        'disarankan': false,
        'tersedia': false,
        'alasan_tidak_tersedia':
            'Kurir kampus hanya tersedia dalam radius 5 km dari Sukun.',
        'luar_kota': false,
      });
      expect(kurir.tarifEfektif, 18500);
      expect(kurir.jarakKm, 7.4);
      expect(kurir.disarankan, isFalse);
      expect(kurir.tersedia, isFalse);
      expect(kurir.luarKota, isFalse);
      expect(
        kurir.alasanTidakTersedia,
        'Kurir kampus hanya tersedia dalam radius 5 km dari Sukun.',
      );

      final produkSpesial = Produk.fromJson({
        'id': 99,
        'nama': 'Paket Hemat Sukun',
        'harga': 19000,
        'kategori': 'Makanan',
        'stok': 10,
        'tersedia': true,
        'penawaran_spesial': true,
        'label_penawaran': 'MENU BARU',
        'diskon_persen': 25,
        'teks_penawaran': 'Gratis sambal mantap',
        'gambar_url': 'https://artandyo.cloud/storage/produk/hemat.jpg',
      });
      expect(produkSpesial.penawaranSpesial, isTrue);
      expect(produkSpesial.labelPenawaran, 'MENU BARU');
      expect(produkSpesial.diskonPersen, 25);
      expect(produkSpesial.teksPenawaran, 'Gratis sambal mantap');
      expect(
        produkSpesial.gambarUrl,
        'https://artandyo.cloud/storage/produk/hemat.jpg',
      );
    },
  );

  testWidgets('UI tampil Bahasa Inggris saat locale perangkat Inggris', (
    tester,
  ) async {
    _aturLocale(tester, const Locale('en'));

    await tester.pumpWidget(_bungkusAplikasi(const HalamanLogin()));
    await tester.pumpAndSettle();

    expect(find.text('Username / Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Log in with Google'), findsOneWidget);

    await tester.tap(find.text('Log In'));
    await tester.pump();
    expect(find.text('Username or email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);
  });

  test(
    'AuthProvider dan CartProvider mengelola state dengan notifyListeners',
    () async {
      final auth = PengelolaAuth();
      int authNotified = 0;
      auth.addListener(() => authNotified++);

      await auth.simpanSesi(
        tokenBaru: 'jwt.header.payload',
        penggunaBaru: const Pengguna(
          id: 10,
          nama: 'Budi Provider',
          email: 'budi@makanyuk.test',
          phone: '081234567890',
        ),
      );
      expect(auth.sudahMasuk, isTrue);
      expect(auth.pengguna?.nama, 'Budi Provider');
      expect(authNotified, greaterThan(0));

      await auth.keluar();
      expect(auth.sudahMasuk, isFalse);

      final cart = PengelolaKeranjang(LayananApi());
      int cartNotified = 0;
      cart.addListener(() => cartNotified++);
      cart.kosongkan();
      expect(cart.jumlahItem, 0);
      expect(cart.kosong, isTrue);
      expect(cartNotified, 1);
    },
  );
}
