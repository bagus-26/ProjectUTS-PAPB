<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\DeviceToken;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class DeviceTokenController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'token' => ['required', 'string', 'max:255'],
            'platform' => ['nullable', 'string', Rule::in(['android', 'ios', 'web'])],
            'locale' => ['nullable', 'string', Rule::in(['id', 'en'])],
        ]);

        DeviceToken::query()->updateOrCreate(
            ['token' => $data['token']],
            [
                'pelanggan_id' => $this->pelangganId($request),
                'platform' => $data['platform'] ?? 'android',
                'locale' => $data['locale'] ?? 'id',
            ],
        );

        return ResponsApi::sukses(null, 'Token perangkat tersimpan.');
    }

    public function destroy(Request $request): JsonResponse
    {
        $data = $request->validate([
            'token' => ['required', 'string', 'max:255'],
        ]);

        DeviceToken::query()
            ->where('pelanggan_id', $this->pelangganId($request))
            ->where('token', $data['token'])
            ->delete();

        return ResponsApi::sukses(null, 'Token perangkat dihapus.');
    }
}
