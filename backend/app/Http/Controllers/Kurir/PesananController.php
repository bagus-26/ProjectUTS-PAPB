<?php

namespace App\Http\Controllers\Kurir;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\Pesanan;
use App\Models\User;
use App\Services\OngkirJarakService;
use App\Services\PesananService;
use App\Support\StatusPesanan;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class PesananController extends Controller
{
    public function index(Request $request): View
    {
        $user = $request->user();

        $aktif = $this->queryBisaDiakses($user)
            ->whereIn('status', [StatusPesanan::DIPROSES, StatusPesanan::DIKIRIM])
            ->orderByRaw('CASE WHEN status = ? THEN 0 ELSE 1 END', [StatusPesanan::DIKIRIM])
            ->orderBy('created_at')
            ->get();

        $riwayat = Pesanan::query()
            ->with(['pelanggan', 'kurir', 'metodePembayaran'])
            ->where('kurir_user_id', $user->id)
            ->whereIn('status', [StatusPesanan::SELESAI, StatusPesanan::DIBATALKAN])
            ->orderByDesc('updated_at')
            ->limit(10)
            ->get();

        $selesaiHariIni = Pesanan::query()
            ->where('kurir_user_id', $user->id)
            ->where('status', StatusPesanan::SELESAI)
            ->whereDate('selesai_at', today())
            ->count();

        return view('kurir.dashboard', [
            'user' => $user,
            'kurir' => $user->kurirZona,
            'aktif' => $aktif,
            'riwayat' => $riwayat,
            'jumlahDiproses' => $aktif->where('status', StatusPesanan::DIPROSES)->count(),
            'jumlahDikirim' => $aktif->where('status', StatusPesanan::DIKIRIM)->count(),
            'selesaiHariIni' => $selesaiHariIni,
        ]);
    }

    public function show(Request $request, Pesanan $pesanan, OngkirJarakService $ongkirJarak): View
    {
        $user = $request->user();

        abort_unless($this->bolehAkses($user, $pesanan), 403, 'Pesanan ini bukan wilayah pengantaran Anda.');

        $pesanan->load([
            'pelanggan',
            'kurir',
            'metodePembayaran',
            'detail',
            'riwayatStatus',
        ]);

        $patokan = $ongkirJarak->koordinatPatokan($pesanan->kurir);

        return view('kurir.pesanan.show', [
            'user' => $user,
            'pesanan' => $pesanan,
            'patokan' => $patokan,
            'bisaMulaiAntar' => $pesanan->status === StatusPesanan::DIPROSES,
            'bisaSelesaikan' => $pesanan->status === StatusPesanan::DIKIRIM,
        ]);
    }

    public function ubahStatus(Request $request, Pesanan $pesanan, PesananService $pesananService): RedirectResponse
    {
        $user = $request->user();

        abort_unless($this->bolehAkses($user, $pesanan), 403, 'Pesanan ini bukan wilayah pengantaran Anda.');

        $data = $request->validate([
            'status' => ['required', 'string', Rule::in([StatusPesanan::DIKIRIM, StatusPesanan::SELESAI])],
            'catatan' => ['nullable', 'string', 'max:300'],
        ]);

        $tujuan = $data['status'];

        if ($tujuan === StatusPesanan::DIKIRIM && $pesanan->status !== StatusPesanan::DIPROSES) {
            return redirect()->back()->with('galat', 'Hanya pesanan yang sedang diproses yang dapat mulai diantar.');
        }

        if ($tujuan === StatusPesanan::SELESAI && $pesanan->status !== StatusPesanan::DIKIRIM) {
            return redirect()->back()->with('galat', 'Hanya pesanan yang sedang dikirim yang dapat diselesaikan.');
        }

        $perubahanKurir = [];
        if ($pesanan->kurir_user_id === null) {
            $perubahanKurir['kurir_user_id'] = $user->id;
        }
        if (trim((string) $pesanan->kurir_nama_petugas) === '') {
            $perubahanKurir['kurir_nama_petugas'] = $user->name;
        }
        if (trim((string) $pesanan->kurir_telepon) === '') {
            $perubahanKurir['kurir_telepon'] = $user->phone;
        }
        if ($perubahanKurir !== []) {
            $pesanan->forceFill($perubahanKurir)->save();
        }

        $catatan = trim((string) ($data['catatan'] ?? ''));
        $catatanRiwayat = $catatan !== ''
            ? $catatan
            : ($tujuan === StatusPesanan::DIKIRIM
                ? 'Kurir '.$user->name.' mulai mengantar pesanan.'
                : 'Pesanan diterima pelanggan dan diselesaikan kurir '.$user->name.'.');

        try {
            $pesananService->ubahStatus(
                $pesanan->id,
                $tujuan,
                null,
                'kurir',
                $catatanRiwayat,
            );
        } catch (ApiException $exception) {
            return redirect()->back()->with('galat', $exception->getMessage());
        }

        return redirect()
            ->route('kurir.pesanan.show', $pesanan)
            ->with(
                'sukses',
                $tujuan === StatusPesanan::DIKIRIM
                    ? "Pesanan {$pesanan->nomor_pesanan} mulai diantar. Perbarui lokasi kurir bila perlu."
                    : "Pesanan {$pesanan->nomor_pesanan} selesai diantar. Terima kasih!",
            );
    }

    public function perbaruiTracking(
        Request $request,
        Pesanan $pesanan,
        OngkirJarakService $ongkirJarak,
    ): RedirectResponse {
        $user = $request->user();

        abort_unless($this->bolehAkses($user, $pesanan), 403, 'Pesanan ini bukan wilayah pengantaran Anda.');

        $data = $request->validate([
            'kurir_latitude' => ['required', 'numeric', 'between:-90,90'],
            'kurir_longitude' => ['required', 'numeric', 'between:-180,180'],
            'estimasi_tiba_menit' => ['nullable', 'integer', 'min:1', 'max:360'],
            'kurir_telepon' => ['nullable', 'string', 'max:30'],
        ]);

        $perubahan = [
            'kurir_latitude' => (float) $data['kurir_latitude'],
            'kurir_longitude' => (float) $data['kurir_longitude'],
        ];

        if (! empty($data['estimasi_tiba_menit'])) {
            $perubahan['estimasi_tiba_menit'] = (int) $data['estimasi_tiba_menit'];
        } elseif ($pesanan->latitude !== null && $pesanan->longitude !== null) {
            $jarakSisa = $ongkirJarak->jarakAntarTitikKm(
                (float) $data['kurir_latitude'],
                (float) $data['kurir_longitude'],
                $pesanan->latitude,
                $pesanan->longitude,
                false,
            );
            if ($jarakSisa !== null) {
                $perubahan['estimasi_tiba_menit'] = max(3, (int) round($jarakSisa * 3.5 + 3));
            }
        }

        if (filled($data['kurir_telepon'] ?? null)) {
            $perubahan['kurir_telepon'] = trim((string) $data['kurir_telepon']);
        } elseif (trim((string) $pesanan->kurir_telepon) === '' && filled($user->phone)) {
            $perubahan['kurir_telepon'] = $user->phone;
        }

        if ($pesanan->kurir_user_id === null) {
            $perubahan['kurir_user_id'] = $user->id;
        }
        if (trim((string) $pesanan->kurir_nama_petugas) === '') {
            $perubahan['kurir_nama_petugas'] = $user->name;
        }

        $pesanan->forceFill($perubahan)->save();

        return redirect()
            ->route('kurir.pesanan.show', $pesanan)
            ->with('sukses', 'Lokasi kurir berhasil diperbarui untuk pesanan '.$pesanan->nomor_pesanan.'.');
    }

    /**
     * @return Builder<Pesanan>
     */
    private function queryBisaDiakses(User $user): Builder
    {
        return Pesanan::query()
            ->with(['pelanggan', 'kurir', 'metodePembayaran', 'detail'])
            ->where(function (Builder $query) use ($user): void {
                $query->where('kurir_user_id', $user->id);

                if ($user->kurir_id !== null) {
                    $query->orWhere(function (Builder $sub) use ($user): void {
                        $sub->whereNull('kurir_user_id')
                            ->where('kurir_id', $user->kurir_id);
                    });
                } elseif ((bool) $user->is_admin) {
                    $query->orWhereNull('kurir_user_id');
                }
            });
    }

    private function bolehAkses(User $user, Pesanan $pesanan): bool
    {
        if ((int) $pesanan->kurir_user_id === (int) $user->id) {
            return true;
        }

        if ($pesanan->kurir_user_id !== null) {
            return false;
        }

        if (! in_array($pesanan->status, [StatusPesanan::DIPROSES, StatusPesanan::DIKIRIM], true)) {
            return false;
        }

        if ($user->kurir_id !== null) {
            return (int) $pesanan->kurir_id === (int) $user->kurir_id;
        }

        return (bool) $user->is_admin;
    }
}
