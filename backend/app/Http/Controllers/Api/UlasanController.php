<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\UlasanProduk;
use App\Support\ResponsApi;
use App\Support\StatusPesanan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class UlasanController extends Controller
{
    public function index(string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $ulasan = UlasanProduk::query()
            ->with('pelanggan:id,nama,avatar')
            ->where('produk_id', $produk->id)
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->get();

        $jumlah = $ulasan->count();
        $rata = $jumlah > 0 ? round((float) $ulasan->avg('rating'), 1) : 0.0;

        return ResponsApi::sukses([
            'rating_rata_rata' => $rata,
            'jumlah_ulasan' => $jumlah,
            'ulasan' => $ulasan->map(fn (UlasanProduk $item): array => [
                'id' => $item->id,
                'pesanan_id' => $item->pesanan_id,
                'pelanggan_nama' => $item->pelanggan?->nama ?? 'Pelanggan',
                'pelanggan_avatar' => $item->pelanggan?->avatar,
                'rating' => $item->rating,
                'komentar' => $item->komentar,
                'foto_url' => $item->foto_url,
                'video_url' => $item->video_url,
                'created_at' => $item->created_at?->toIso8601String(),
            ])->values(),
        ], 'Ulasan produk berhasil diambil');
    }

    public function store(Request $request, string $id): JsonResponse
    {
        $produk = Produk::query()->find($id);

        if ($produk === null) {
            return ResponsApi::gagal('Produk tidak ditemukan.', 404);
        }

        $data = $request->validate([
            'rating' => ['required', 'integer', 'min:1', 'max:5'],
            'komentar' => ['nullable', 'string', 'max:500'],
            'pesanan_id' => ['nullable', 'integer', 'exists:pesanan,id'],
            'foto' => ['nullable', 'file', 'mimes:jpg,jpeg,png,webp', 'max:5120'],
            'foto_base64' => ['nullable', 'string', 'max:7000000'],
            'hapus_foto' => ['nullable', 'boolean'],
            'video' => ['nullable', 'file', 'mimes:mp4,mov,webm,mkv,3gp', 'max:10240'],
            'hapus_video' => ['nullable', 'boolean'],
        ], [
            'rating.required' => 'Rating bintang wajib dipilih.',
            'rating.min' => 'Rating minimal 1 bintang.',
            'rating.max' => 'Rating maksimal 5 bintang.',
            'foto.mimes' => 'Format foto ulasan harus JPG, PNG, atau WebP.',
            'foto.max' => 'Ukuran foto ulasan maksimal 5 MB.',
            'video.mimes' => 'Format video ulasan harus MP4, MOV, WebM, MKV, atau 3GP.',
            'video.max' => 'Ukuran video ulasan maksimal 10 MB.',
        ]);

        $pelangganId = $this->pelangganId($request);
        $pesananId = isset($data['pesanan_id']) ? (int) $data['pesanan_id'] : null;

        if ($pesananId !== null) {
            $pesanan = Pesanan::query()
                ->with('detail:id,pesanan_id,produk_id')
                ->whereKey($pesananId)
                ->where('pelanggan_id', $pelangganId)
                ->first();

            if ($pesanan === null) {
                return ResponsApi::gagal('Pesanan tidak ditemukan atau bukan milik akun ini.', 404);
            }

            if ($pesanan->status !== StatusPesanan::SELESAI) {
                return ResponsApi::gagal('Ulasan hanya dapat dikirim setelah pesanan selesai.', 422, null, [
                    'pesanan_id' => ['Ulasan hanya dapat dikirim setelah pesanan selesai.'],
                ]);
            }

            $adaDiPesanan = $pesanan->detail->contains(fn ($detail): bool => (int) $detail->produk_id === (int) $produk->id);
            if (! $adaDiPesanan) {
                return ResponsApi::gagal('Menu ini tidak terdapat dalam pesanan tersebut.', 422, null, [
                    'pesanan_id' => ['Menu ini tidak terdapat dalam pesanan tersebut.'],
                ]);
            }
        }

        $atributCari = [
            'pelanggan_id' => $pelangganId,
            'produk_id' => $produk->id,
            'pesanan_id' => $pesananId,
        ];

        $ulasanLama = UlasanProduk::query()->where($atributCari)->first();

        $nilai = [
            'rating' => (int) $data['rating'],
            'komentar' => isset($data['komentar']) && trim((string) $data['komentar']) !== ''
                ? trim((string) $data['komentar'])
                : null,
        ];

        if ($request->hasFile('foto')) {
            $berkas = $request->file('foto');
            $isi = file_get_contents($berkas->getRealPath());
            if ($isi !== false) {
                $nilai['foto'] = base64_encode($isi);
                $nilai['foto_mime'] = $berkas->getMimeType() ?: 'image/jpeg';
            }
        } elseif (! empty($data['foto_base64'])) {
            $mentah = trim((string) $data['foto_base64']);
            $mime = 'image/jpeg';
            if (preg_match('/^data:(image\/[a-zA-Z0-9.+-]+);base64,(.*)$/s', $mentah, $cocok) === 1) {
                $mime = strtolower($cocok[1]);
                $mentah = $cocok[2];
            }
            $biner = base64_decode($mentah, true);
            if ($biner === false) {
                return ResponsApi::gagal('Data foto ulasan tidak valid.', 422, null, [
                    'foto_base64' => ['Data foto ulasan tidak valid.'],
                ]);
            }
            $nilai['foto'] = base64_encode($biner);
            $nilai['foto_mime'] = $mime;
        } elseif ($request->boolean('hapus_foto')) {
            $nilai['foto'] = null;
            $nilai['foto_mime'] = null;
        } elseif ($ulasanLama !== null) {
            $nilai['foto'] = $ulasanLama->foto;
            $nilai['foto_mime'] = $ulasanLama->foto_mime;
        }

        if ($request->hasFile('video')) {
            $berkasVideo = $request->file('video');
            $isiVideo = file_get_contents($berkasVideo->getRealPath());
            if ($isiVideo !== false) {
                $nilai['video'] = base64_encode($isiVideo);
                $nilai['video_mime'] = $berkasVideo->getMimeType() ?: 'video/mp4';
            }
        } elseif ($request->boolean('hapus_video')) {
            $nilai['video'] = null;
            $nilai['video_mime'] = null;
        } elseif ($ulasanLama !== null) {
            $nilai['video'] = $ulasanLama->video;
            $nilai['video_mime'] = $ulasanLama->video_mime;
        }

        $ulasan = UlasanProduk::query()->updateOrCreate($atributCari, $nilai);

        $ringkasan = UlasanProduk::query()
            ->where('produk_id', $produk->id)
            ->selectRaw('COUNT(*) as jumlah, AVG(rating) as rata')
            ->first();

        return ResponsApi::sukses([
            'id' => $ulasan->id,
            'rating' => $ulasan->rating,
            'komentar' => $ulasan->komentar,
            'foto_url' => $ulasan->foto_url,
            'video_url' => $ulasan->video_url,
            'rating_rata_rata' => $ringkasan && $ringkasan->rata !== null
                ? round((float) $ringkasan->rata, 1)
                : (float) $ulasan->rating,
            'jumlah_ulasan' => (int) ($ringkasan->jumlah ?? 1),
        ], 'Terima kasih atas ulasanmu!', 201);
    }

    public function foto(string $id): Response
    {
        $ulasan = UlasanProduk::query()->find($id);

        if ($ulasan === null || ! is_string($ulasan->foto) || $ulasan->foto === '') {
            return response('Foto ulasan tidak ditemukan.', 404);
        }

        $biner = base64_decode($ulasan->foto, true);

        if ($biner === false) {
            return response('Foto ulasan rusak.', 404);
        }

        return response($biner, 200, [
            'Content-Type' => $ulasan->foto_mime ?: 'image/jpeg',
            'Cache-Control' => 'public, max-age=86400',
        ]);
    }

    public function video(Request $request, string $id): Response
    {
        $ulasan = UlasanProduk::query()->find($id);

        if ($ulasan === null || ! is_string($ulasan->video) || $ulasan->video === '') {
            return response('Video ulasan tidak ditemukan.', 404);
        }

        $biner = base64_decode($ulasan->video, true);

        if ($biner === false) {
            return response('Video ulasan rusak.', 404);
        }

        $total = strlen($biner);
        $mime = $ulasan->video_mime ?: 'video/mp4';
        $rangeHeader = (string) $request->header('Range', '');

        if ($rangeHeader !== '' && preg_match('/bytes=(\d+)-(\d*)/', $rangeHeader, $cocok) === 1) {
            $mulai = (int) $cocok[1];
            $akhir = $cocok[2] !== '' ? min((int) $cocok[2], $total - 1) : ($total - 1);

            if ($mulai >= $total || $mulai > $akhir) {
                return response('', 416, [
                    'Content-Range' => "bytes */{$total}",
                ]);
            }

            $panjang = $akhir - $mulai + 1;

            return response(substr($biner, $mulai, $panjang), 206, [
                'Content-Type' => $mime,
                'Accept-Ranges' => 'bytes',
                'Content-Range' => "bytes {$mulai}-{$akhir}/{$total}",
                'Content-Length' => (string) $panjang,
                'Cache-Control' => 'public, max-age=86400',
            ]);
        }

        return response($biner, 200, [
            'Content-Type' => $mime,
            'Accept-Ranges' => 'bytes',
            'Content-Length' => (string) $total,
            'Cache-Control' => 'public, max-age=86400',
        ]);
    }
}
