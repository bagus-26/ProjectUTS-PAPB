<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CheckoutController;
use App\Http\Controllers\Api\DeviceTokenController;
use App\Http\Controllers\Api\FavoritController;
use App\Http\Controllers\Api\KategoriController;
use App\Http\Controllers\Api\KeranjangController;
use App\Http\Controllers\Api\KurirController;
use App\Http\Controllers\Api\MetodePembayaranController;
use App\Http\Controllers\Api\NotifikasiController;
use App\Http\Controllers\Api\PembayaranController;
use App\Http\Controllers\Api\PesananController;
use App\Http\Controllers\Api\ProdukController;
use App\Http\Controllers\Api\ProfilController;
use App\Http\Controllers\Api\PromoController;
use App\Http\Controllers\Api\RuteController;
use App\Http\Controllers\Api\SupportController;
use App\Http\Controllers\Api\TokoController;
use App\Http\Controllers\Api\UlasanController;
use App\Http\Controllers\Api\XenditCallbackController;
use Illuminate\Support\Facades\Route;

Route::post('/auth/google', [AuthController::class, 'masukDenganGoogle'])->middleware('throttle:10,1');
Route::post('/auth/register', [AuthController::class, 'daftar'])->middleware('throttle:10,1');
Route::post('/auth/login', [AuthController::class, 'masuk'])->middleware('throttle:10,1');
Route::post('/auth/forgot-password', [AuthController::class, 'lupaPassword'])->middleware('throttle:10,1');
Route::post('/auth/reset-password', [AuthController::class, 'resetPassword'])->middleware('throttle:10,1');
Route::post('/auth/verify/request', [AuthController::class, 'mintaVerifikasi'])->middleware('throttle:10,1');
Route::post('/auth/verify/confirm', [AuthController::class, 'konfirmasiVerifikasi'])->middleware('throttle:10,1');
Route::get('/auth/me', [AuthController::class, 'profil']);
Route::post('/auth/logout', [AuthController::class, 'keluar']);

// Katalog menu: endpoint utama dan alias /menus untuk klien baru.
Route::get('/produk', [ProdukController::class, 'index']);
Route::get('/menus', [ProdukController::class, 'index']);
Route::get('/produk/{id}', [ProdukController::class, 'show']);
Route::get('/menus/{id}', [ProdukController::class, 'show']);
Route::get('/produk/{id}/gambar', [ProdukController::class, 'gambar']);
Route::get('/produk/{id}/ulasan', [UlasanController::class, 'index']);
Route::post('/produk/{id}/ulasan', [UlasanController::class, 'store']);
Route::get('/ulasan/{id}/foto', [UlasanController::class, 'foto']);
Route::get('/ulasan/{id}/video', [UlasanController::class, 'video']);

// Pengelolaan katalog hanya untuk admin panel web (guard `auth` + `admin`).
// Route admin yang sama di API tetap dijaga oleh middleware `admin` agar
// token pelanggan biasa tidak dapat mengakses atau mengubah data produk.
Route::middleware('admin')->group(function (): void {
    Route::get('/admin/menus', [ProdukController::class, 'adminIndex']);
    Route::patch('/admin/menus/{id}/stock', [ProdukController::class, 'ubahStok']);
    Route::post('/produk', [ProdukController::class, 'store']);
    Route::put('/produk/{id}', [ProdukController::class, 'update']);
    Route::delete('/produk/{id}', [ProdukController::class, 'destroy']);
});

Route::get('/kategori', [KategoriController::class, 'index']);

Route::get('/keranjang', [KeranjangController::class, 'index']);
Route::post('/keranjang', [KeranjangController::class, 'store']);
Route::put('/keranjang/{id}', [KeranjangController::class, 'update']);
Route::delete('/keranjang/{id}', [KeranjangController::class, 'destroy']);

Route::get('/kurir', [KurirController::class, 'index']);
Route::get('/rute', [RuteController::class, 'show'])->middleware('throttle:120,1');
Route::get('/metode-pembayaran', [MetodePembayaranController::class, 'index']);
Route::get('/toko', [TokoController::class, 'show']);

Route::post('/checkout', [CheckoutController::class, 'store']);
Route::post('/orders', [CheckoutController::class, 'store']);

Route::post('/xendit/callback', [XenditCallbackController::class, 'store']);
Route::post('/webhooks/payment', [XenditCallbackController::class, 'store']);

Route::get('/pesanan', [PesananController::class, 'index']);
Route::get('/orders', [PesananController::class, 'index']);
Route::get('/pesanan/{id}', [PesananController::class, 'show']);
Route::get('/orders/{id}', [PesananController::class, 'show']);
Route::get('/pesanan/{id}/tracking', [PesananController::class, 'tracking']);
Route::post('/pesanan/{id}/pembayaran', [PembayaranController::class, 'store']);
Route::post('/pesanan/{id}/cek-pembayaran', [PesananController::class, 'cekPembayaran']);
Route::post('/pesanan/{id}/ajukan-pembatalan', [PesananController::class, 'ajukanPembatalan']);
Route::patch('/pesanan/{id}/status', [PesananController::class, 'ubahStatus']);

Route::get('/favorit', [FavoritController::class, 'index']);
Route::post('/favorit/{produkId}', [FavoritController::class, 'store']);
Route::delete('/favorit/{produkId}', [FavoritController::class, 'destroy']);

Route::get('/promos', [PromoController::class, 'index']);
Route::post('/promos/redeem-code', [PromoController::class, 'redeemCode']);
Route::post('/promos/redeem-point', [PromoController::class, 'redeemPoint']);

Route::get('/support/messages', [SupportController::class, 'index']);
Route::post('/support/messages', [SupportController::class, 'store'])->middleware('throttle:20,1');
Route::get('/support/unread-count', [SupportController::class, 'unreadCount']);

Route::get('/notifications', [NotifikasiController::class, 'index']);
Route::post('/notifications/read', [NotifikasiController::class, 'markAllRead']);
Route::post('/notifications/{id}/read', [NotifikasiController::class, 'markOneRead']);

Route::post('/device-tokens', [DeviceTokenController::class, 'store'])->middleware('throttle:30,1');
Route::delete('/device-tokens', [DeviceTokenController::class, 'destroy'])->middleware('throttle:30,1');

Route::get('/profil', [ProfilController::class, 'show']);
Route::patch('/profil', [ProfilController::class, 'update']);
Route::post('/profil/avatar', [ProfilController::class, 'unggahAvatar'])->middleware('throttle:20,1');
Route::get('/pelanggan/profil', [ProfilController::class, 'show']);
