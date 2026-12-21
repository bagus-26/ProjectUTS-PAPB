<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\DetailPesanan;
use App\Models\Pesanan;
use App\Models\RiwayatStatusPesanan;
use App\Models\UlasanProduk;
use App\Services\OngkirJarakService;
use App\Services\PembayaranService;
use App\Services\PesananService;
use App\Support\PaginasiApi;
use App\Support\ResponsApi;
use App\Support\StatusPesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;
use Illuminate\Validation\Rule;
use Throwable;

class PesananController extends Controller
{
    public function __construct(
        private readonly PembayaranService $pembayaranService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $query = Pesanan::query()
            ->with(['kurir', 'metodePembayaran', 'detail', 'voucher.promo', 'riwayatStatus', 'ulasan'])
            ->where('pelanggan_id', $this->pelangganId($request))
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        if (PaginasiApi::diminta($request)) {
            $paginator = $query->paginate(
                PaginasiApi::perHalaman($request),
                ['*'],
                'halaman',
                PaginasiApi::halaman($request),
            );
            $items = collect($paginator->items())->map(fn (Pesanan $item): array => $this->representasi($item, true, false))->values();

            return ResponsApi::sukses($items, 'Riwayat pesanan berhasil diambil', 200, PaginasiApi::meta($paginator));
        }

        $pesanan = $query
            ->get()
            ->map(fn (Pesanan $item): array => $this->representasi($item, true, false));

        return ResponsApi::sukses($pesanan, 'Riwayat pesanan berhasil diambil');
    }

    public function show(Request $request, string $id): JsonResponse
    {
        $pesanan = Pesanan::query()
            ->with(['kurir', 'metodePembayaran', 'detail', 'voucher.promo', 'riwayatStatus', 'ulasan'])
            ->where('pelanggan_id', $this->pelangganId($request))
            ->whereKey($id)
            ->first();

        if ($pesanan === null) {
            return ResponsApi::gagal('Pesanan tidak ditemukan.', 404);
        }

        // Sinkronkan status invoice agar pembayaran Xendit terdeteksi
        // walau webhook belum diterima, dengan throttle 15 detik per pesanan.
        // Kegagalan sinkronisasi saat transisi failover DB tidak boleh menggagalkan pembacaan.
        if ($pesanan->status === StatusPesanan::MENUNGGU_PEMBAYARAN) {
            $cacheKey = 'xendit:sinkron:'.$pesanan->id;
            if (Cache::add($cacheKey, 1, Carbon::now()->addSeconds(15))) {
                try {
                    $pesanan = $this->pembayaranService->sinkronkan($pesanan);
                    $pesanan->loadMissing(['riwayatStatus', 'ulasan']);
                } catch (Throwable) {
                    // Abaikan sementara saat server master sedang failover ke replika.
                }
            }
        }

        return ResponsApi::sukses($this->representasi($pesanan, true), 'Rincian pesanan berhasil diambil');
    }

    public function cekPembayaran(Request $request, string $id): JsonResponse
    {
        $pesanan = $this->cariPesananPelanggan($request, $id);

        if ($pesanan === null) {
            return ResponsApi::gagal('Pesanan tidak ditemukan.', 404);
        }

        $pesanan = $this->pembayaranService->sinkronkan($pesanan, true);
        $pesanan->load(['kurir', 'metodePembayaran', 'detail', 'voucher.promo', 'riwayatStatus', 'ulasan']);

        return ResponsApi::sukses($this->representasi($pesanan, true), 'Status pembayaran berhasil diperiksa');
    }

    public function ajukanPembatalan(Request $request, string $id, PesananService $pesananService): JsonResponse
    {
        $data = $request->validate([
            'alasan' => ['required', 'string', 'min:5', 'max:500'],
            'rekening_tujuan' => ['nullable', 'string', 'max:150'],
        ]);

        $alasan = trim((string) $data['alasan']);
        $rekening = trim((string) ($data['rekening_tujuan'] ?? ''));
        $pelangganId = $this->pelangganId($request);

        $pesanan = $this->cariPesananPelanggan($request, $id);

        if ($pesanan === null) {
            return ResponsApi::gagal('Pesanan tidak ditemukan.', 404);
        }

        // Pastikan status pembayaran terbaru sebelum membatalkan pesanan yang
        // masih berstatus menunggu pembayaran.
        if ($pesanan->status === StatusPesanan::MENUNGGU_PEMBAYARAN) {
            $pesanan = $this->pembayaranService->sinkronkan($pesanan, true);
            $pesanan->load(['kurir', 'metodePembayaran', 'detail', 'voucher.promo', 'riwayatStatus', 'ulasan']);
        }

        if ($pesanan->status === StatusPesanan::MENUNGGU_PEMBAYARAN) {
            $pesanan = $pesananService->ubahStatus(
                $pesanan->id,
                StatusPesanan::DIBATALKAN,
                $pelangganId,
                'pelanggan',
                null,
                $alasan,
            );

            return ResponsApi::sukses($this->representasi($pesanan, true), 'Pesanan berhasil dibatalkan.');
        }

        if ($pesanan->status === StatusPesanan::DIBATALKAN) {
            throw new ApiException('Pesanan ini sudah dibatalkan.', 409, [
                'alasan' => 'sudah_dibatalkan',
            ]);
        }

        if (in_array($pesanan->status, [StatusPesanan::DIKIRIM, StatusPesanan::SELESAI], true)) {
            throw new ApiException(
                'Pesanan yang sudah dikirim atau selesai tidak dapat dibatalkan.',
                409,
                [
                    'alasan' => 'tidak_dapat_dibatalkan',
                    'status' => $pesanan->status,
                ],
            );
        }

        if (! in_array($pesanan->status, [
            StatusPesanan::MENUNGGU_KONFIRMASI,
            StatusPesanan::DIBAYAR,
            StatusPesanan::DIPROSES,
        ], true)) {
            throw new ApiException('Status pesanan tidak mendukung pengajuan pembatalan.', 409, [
                'alasan' => 'status_tidak_sesuai',
                'status' => $pesanan->status,
            ]);
        }

        if ($pesanan->permintaan_batal_status === 'menunggu') {
            throw new ApiException(
                'Pengajuan pembatalan pesanan ini masih menunggu konfirmasi admin.',
                409,
                ['alasan' => 'sudah_mengajukan'],
            );
        }

        $pesanan->forceFill([
            'permintaan_batal_pada' => now(),
            'permintaan_batal_alasan' => $alasan,
            'permintaan_batal_rekening' => $rekening !== '' ? $rekening : null,
            'permintaan_batal_status' => 'menunggu',
            'permintaan_batal_catatan_admin' => null,
        ])->save();

        return ResponsApi::sukses(
            $this->representasi($pesanan, true),
            'Pengajuan pembatalan berhasil dikirim. Menunggu konfirmasi admin.',
        );
    }

    public function ubahStatus(Request $request, string $id, PesananService $pesananService): JsonResponse
    {
        $data = $request->validate([
            'status' => ['required', 'string', Rule::in(StatusPesanan::semua())],
            'alasan_pembatalan' => ['nullable', 'string', 'max:500'],
        ]);

        // Pelanggan hanya diizinkan membatalkan pesanan belum dibayar atau
        // mengonfirmasi pesanan yang sudah dikirim menjadi selesai.
        if (! in_array($data['status'], [StatusPesanan::DIBATALKAN, StatusPesanan::SELESAI], true)) {
            return ResponsApi::gagal(
                'Status ini hanya dapat diperbarui oleh admin atau melalui webhook pembayaran terverifikasi.',
                403,
            );
        }

        $pesanan = $pesananService->ubahStatus(
            (int) $id,
            $data['status'],
            $this->pelangganId($request),
            'pelanggan',
            null,
            $data['alasan_pembatalan'] ?? null,
        );

        return ResponsApi::sukses($this->representasi($pesanan, true), 'Status pesanan berhasil diperbarui');
    }

    public function tracking(Request $request, string $id, OngkirJarakService $ongkirJarak): JsonResponse
    {
        $pesanan = Pesanan::query()
            ->with(['kurir', 'riwayatStatus'])
            ->where('pelanggan_id', $this->pelangganId($request))
            ->whereKey($id)
            ->first();

        if ($pesanan === null) {
            return ResponsApi::gagal('Pesanan tidak ditemukan.', 404);
        }

        $patokan = $ongkirJarak->koordinatPatokan($pesanan->kurir);
        $tokoLat = $patokan['latitude'];
        $tokoLng = $patokan['longitude'];
        $kurirLat = $pesanan->kurir_latitude;
        $kurirLng = $pesanan->kurir_longitude;

        if ($kurirLat === null && $kurirLng === null
            && $pesanan->status === StatusPesanan::DIKIRIM
            && $pesanan->latitude !== null
            && $pesanan->longitude !== null) {
            $kurirLat = round(($tokoLat + $pesanan->latitude) / 2, 6);
            $kurirLng = round(($tokoLng + $pesanan->longitude) / 2, 6);
        }

        $ruteTokoKeTujuan = $ongkirJarak->ruteLengkap($tokoLat, $tokoLng, $pesanan->latitude, $pesanan->longitude);
        $ruteKurirKeTujuan = $ongkirJarak->ruteLengkap($kurirLat, $kurirLng, $pesanan->latitude, $pesanan->longitude);
        $jarakTokoKeTujuan = $ruteTokoKeTujuan['jarak_km'];
        $jarakKurirKeTujuan = $ruteKurirKeTujuan['jarak_km'];

        return ResponsApi::sukses([
            'pesanan_id' => $pesanan->id,
            'nomor_pesanan' => $pesanan->nomor_pesanan,
            'status' => $pesanan->status,
            'kurir_nama' => $pesanan->kurir?->nama,
            'kurir_nama_petugas' => $pesanan->kurir_nama_petugas ?? $pesanan->kurir?->nama,
            'kurir_telepon' => $pesanan->kurir_telepon,
            'kurir_latitude' => $kurirLat,
            'kurir_longitude' => $kurirLng,
            'estimasi_tiba_menit' => $pesanan->estimasi_tiba_menit,
            'tujuan_latitude' => $pesanan->latitude,
            'tujuan_longitude' => $pesanan->longitude,
            'toko_latitude' => $tokoLat,
            'toko_longitude' => $tokoLng,
            'patokan_nama' => $patokan['nama'],
            'jarak_toko_ke_tujuan_km' => $jarakTokoKeTujuan,
            'jarak_kurir_ke_tujuan_km' => $jarakKurirKeTujuan,
            'rute_toko_ke_tujuan' => $ruteTokoKeTujuan['polyline'],
            'rute_kurir_ke_tujuan' => $ruteKurirKeTujuan['polyline'],
            'rute_mengikuti_jalan' => $ruteTokoKeTujuan['mengikuti_jalan']
                || $ruteKurirKeTujuan['mengikuti_jalan'],
            'dibuat_pada' => $pesanan->created_at?->toIso8601String(),
            'dibayar_pada' => $pesanan->dibayar_pada?->toIso8601String(),
            'dikirim_at' => $pesanan->dikirim_at?->toIso8601String(),
            'selesai_at' => $pesanan->selesai_at?->toIso8601String(),
            'riwayat_status' => $this->formatRiwayatStatus($pesanan->riwayatStatus),
        ], 'Status pelacakan pesanan berhasil diambil');
    }

    private function cariPesananPelanggan(Request $request, string $id): ?Pesanan
    {
        return Pesanan::query()
            ->with(['kurir', 'metodePembayaran', 'detail', 'voucher.promo', 'riwayatStatus', 'ulasan'])
            ->where('pelanggan_id', $this->pelangganId($request))
            ->whereKey($id)
            ->first();
    }

    /**
     * @return array<string, mixed>
     */
    private function representasi(Pesanan $pesanan, bool $denganDetail = false, bool $gunakanRuteJalan = true): array
    {
        $ongkirJarak = app(OngkirJarakService::class);
        $patokan = $ongkirJarak->koordinatPatokan($pesanan->kurir);
        $jarakToko = $ongkirJarak->jarakAntarTitikKm(
            $patokan['latitude'],
            $patokan['longitude'],
            $pesanan->latitude,
            $pesanan->longitude,
            $gunakanRuteJalan,
        );
        $jarakKurir = $ongkirJarak->jarakAntarTitikKm(
            $pesanan->kurir_latitude,
            $pesanan->kurir_longitude,
            $pesanan->latitude,
            $pesanan->longitude,
            $gunakanRuteJalan,
        );

        $perluRefund = $pesanan->memerlukanRefund();
        $permintaanBatal = ($pesanan->permintaan_batal_status !== null
            || $pesanan->permintaan_batal_pada !== null
            || $pesanan->permintaan_batal_alasan !== null)
            ? [
                'status' => $pesanan->permintaan_batal_status,
                'alasan' => $pesanan->permintaan_batal_alasan,
                'rekening_tujuan' => $pesanan->permintaan_batal_rekening,
                'diminta_pada' => $pesanan->permintaan_batal_pada?->toIso8601String(),
                'catatan_admin' => $pesanan->permintaan_batal_catatan_admin,
            ]
            : null;
        $refund = ($perluRefund || $pesanan->refund_status !== null)
            ? [
                'perlu_refund' => $perluRefund,
                'status' => $pesanan->refund_status,
                'jumlah' => $pesanan->refund_amount ?? ($perluRefund ? (int) $pesanan->total : null),
                'metode' => $pesanan->refund_method,
                'referensi' => $pesanan->xendit_refund_id,
                'rekening_tujuan' => $pesanan->refund_rekening_tujuan ?: $pesanan->permintaan_batal_rekening,
                'catatan' => $pesanan->refund_catatan_admin ?: $pesanan->refund_failure_reason,
                'alasan_gagal' => $pesanan->refund_failure_reason,
                'dikembalikan_pada' => $pesanan->refunded_at?->toIso8601String(),
            ]
            : null;

        $data = [
            'id' => $pesanan->id,
            'nomor_pesanan' => $pesanan->nomor_pesanan,
            'pelanggan_id' => $pesanan->pelanggan_id,
            'kurir_id' => $pesanan->kurir_id,
            'metode_pembayaran_id' => $pesanan->metode_pembayaran_id,
            'nama_penerima' => $pesanan->nama_penerima,
            'alamat_penerima' => $pesanan->alamat_penerima,
            'phone' => $pesanan->phone,
            'region' => $pesanan->region,
            'street_address' => $pesanan->street_address,
            'detail_note' => $pesanan->detail_note,
            'label' => $pesanan->label,
            'latitude' => $pesanan->latitude,
            'longitude' => $pesanan->longitude,
            'user_voucher_id' => $pesanan->user_voucher_id,
            'discount_amount' => $pesanan->discount_amount,
            'poin_diberikan' => $pesanan->poin_diberikan,
            'subtotal' => $pesanan->subtotal,
            'ongkos_kirim' => $pesanan->ongkos_kirim,
            'total' => $pesanan->total,
            'status' => $pesanan->status,
            'alasan_pembatalan' => $pesanan->alasan_pembatalan,
            'catatan_admin_pembatalan' => $pesanan->catatan_admin_pembatalan,
            'dibatalkan_oleh' => $pesanan->dibatalkan_oleh,
            'dibatalkan_pada' => $pesanan->dibatalkan_pada?->toIso8601String(),
            'permintaan_batal' => $permintaanBatal,
            'perlu_refund' => $perluRefund,
            'refund' => $refund,
            'refunded_at' => $pesanan->refunded_at?->toIso8601String(),
            'pembayaran' => $this->pembayaranService->ringkasan($pesanan),
            'voucher' => $pesanan->voucher === null ? null : [
                'id' => $pesanan->voucher->id,
                'status' => $pesanan->voucher->status,
                'promo' => $pesanan->voucher->promo === null ? null : [
                    'id' => $pesanan->voucher->promo->id,
                    'code' => $pesanan->voucher->promo->code,
                    'title' => $pesanan->voucher->promo->title,
                    'discount_type' => $pesanan->voucher->promo->discount_type,
                    'discount_value' => $pesanan->voucher->promo->discount_value,
                ],
            ],
            'metode_pembayaran' => [
                'kode' => $pesanan->metodePembayaran?->kode,
                'nama' => $pesanan->metodePembayaran?->nama,
            ],
            'kurir' => [
                'id' => $pesanan->kurir?->id,
                'nama' => $pesanan->kurir?->nama,
                'wilayah' => $pesanan->kurir?->wilayah,
                'patokan_nama' => $patokan['nama'],
                'patokan_latitude' => $patokan['latitude'],
                'patokan_longitude' => $patokan['longitude'],
            ],
            'kurir_nama_petugas' => $pesanan->kurir_nama_petugas,
            'kurir_telepon' => $pesanan->kurir_telepon,
            'kurir_latitude' => $pesanan->kurir_latitude,
            'kurir_longitude' => $pesanan->kurir_longitude,
            'toko_latitude' => $patokan['latitude'],
            'toko_longitude' => $patokan['longitude'],
            'jarak_toko_ke_tujuan_km' => $jarakToko,
            'jarak_kurir_ke_tujuan_km' => $jarakKurir,
            'estimasi_tiba_menit' => $pesanan->estimasi_tiba_menit,
            'dibayar_pada' => $pesanan->dibayar_pada?->toIso8601String(),
            'dikirim_at' => $pesanan->dikirim_at?->toIso8601String(),
            'selesai_at' => $pesanan->selesai_at?->toIso8601String(),
            'created_at' => $pesanan->created_at?->toIso8601String(),
            'riwayat_status' => $this->formatRiwayatStatus($pesanan->riwayatStatus),
        ];

        if ($denganDetail) {
            $pesanan->loadMissing('ulasan');
            $ulasanMap = $pesanan->ulasan
                ->where('pelanggan_id', $pesanan->pelanggan_id)
                ->keyBy('produk_id');

            $data['items'] = $pesanan->detail->map(function (DetailPesanan $item) use ($ulasanMap): array {
                /** @var UlasanProduk|null $ulasan */
                $ulasan = $item->produk_id !== null ? $ulasanMap->get($item->produk_id) : null;

                return [
                    'id' => $item->id,
                    'produk_id' => $item->produk_id,
                    'nama_produk' => $item->nama_produk,
                    'varian_nama' => $item->varian_nama,
                    'harga_dasar' => $item->harga_dasar,
                    'tambahan_harga' => $item->tambahan_harga,
                    'harga_satuan' => $item->harga_satuan,
                    'jumlah' => $item->jumlah,
                    'subtotal' => $item->subtotal,
                    'tingkat_pedas' => $item->tingkat_pedas,
                    'catatan' => $item->catatan,
                    'ulasan_saya' => $ulasan === null ? null : [
                        'id' => $ulasan->id,
                        'rating' => $ulasan->rating,
                        'komentar' => $ulasan->komentar,
                        'foto_url' => $ulasan->foto_url,
                        'video_url' => $ulasan->video_url,
                        'created_at' => $ulasan->created_at?->toIso8601String(),
                    ],
                ];
            })->values();
        }

        return $data;
    }

    /**
     * Memformat daftar riwayat perubahan status agar seragam pada rincian dan tracking.
     *
     * @param  Collection<int, RiwayatStatusPesanan>  $riwayat
     * @return Collection<int, array<string, mixed>>
     */
    private function formatRiwayatStatus(Collection $riwayat): Collection
    {
        return $riwayat->map(fn (RiwayatStatusPesanan $item): array => [
            'status_lama' => $item->status_lama,
            'status_baru' => $item->status_baru,
            'label_status' => StatusPesanan::label($item->status_baru),
            'aktor' => $item->aktor,
            'catatan' => $item->catatan,
            'waktu' => $item->created_at?->toIso8601String(),
        ])->values();
    }
}
