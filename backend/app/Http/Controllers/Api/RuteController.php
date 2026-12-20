<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\OngkirJarakService;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class RuteController extends Controller
{
    public function show(Request $request, OngkirJarakService $ongkirJarak): JsonResponse
    {
        $valid = $request->validate([
            'asal_latitude' => ['required', 'numeric', 'between:-90,90'],
            'asal_longitude' => ['required', 'numeric', 'between:-180,180'],
            'tujuan_latitude' => ['required', 'numeric', 'between:-90,90'],
            'tujuan_longitude' => ['required', 'numeric', 'between:-180,180'],
        ]);

        $rute = $ongkirJarak->ruteLengkap(
            (float) $valid['asal_latitude'],
            (float) $valid['asal_longitude'],
            (float) $valid['tujuan_latitude'],
            (float) $valid['tujuan_longitude'],
        );

        return ResponsApi::sukses($rute, 'Rute perjalanan berhasil diambil');
    }
}
