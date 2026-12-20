<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\JamOperasiToko;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;

class TokoController extends Controller
{
    public function show(JamOperasiToko $jamOperasiToko): JsonResponse
    {
        $toko = $jamOperasiToko->toko();
        $status = $jamOperasiToko->status();

        return ResponsApi::sukses([
            'nama' => $toko->nama,
            'jam_buka' => $status['jam_buka'],
            'jam_tutup' => $status['jam_tutup'],
            'tutup_manual' => $status['tutup_manual'],
            'buka' => $status['buka'],
            'pesan' => $status['pesan'],
        ], 'Informasi operasional toko berhasil diambil');
    }
}
