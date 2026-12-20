<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\WebhookLog;
use App\Services\PembayaranService;
use App\Support\ResponsApi;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Webhook invoice Xendit.
 *
 * Endpoint ini memverifikasi header `x-callback-token`, mencatat seluruh request
 * ke tabel `webhook_logs` (termasuk percobaan invalid & notifikasi duplikat),
 * serta memproses status pembayaran secara idempoten.
 */
class XenditCallbackController extends Controller
{
    public function __construct(
        private readonly PembayaranService $pembayaranService,
    ) {}

    public function store(Request $request): JsonResponse
    {
        $token = (string) config('xendit.callback_token');
        $diberikan = (string) $request->header('x-callback-token', '');
        $payloadMentah = $request->all();

        if ($token === '' || ! hash_equals($token, $diberikan)) {
            WebhookLog::query()->create([
                'provider' => 'xendit',
                'event_id' => isset($payloadMentah['id']) ? (string) $payloadMentah['id'] : null,
                'external_id' => isset($payloadMentah['external_id']) ? (string) $payloadMentah['external_id'] : null,
                'status_transaksi' => isset($payloadMentah['status']) ? strtoupper((string) $payloadMentah['status']) : null,
                'signature_valid' => false,
                'duplikat' => false,
                'diproses' => false,
                'http_status' => 401,
                'catatan' => 'Token callback tidak sah atau kosong.',
                'ip_pengirim' => $request->ip(),
                'payload' => $payloadMentah,
            ]);

            return ResponsApi::gagal('Token callback tidak sah.', 401);
        }

        $data = $request->validate([
            'id' => ['required', 'string'],
            'external_id' => ['required', 'string'],
            'status' => ['required', 'string'],
        ]);

        // Sertakan seluruh payload agar nominal pembayaran (`paid_amount` /
        // `amount`) tetap tersedia untuk verifikasi terhadap total pesanan.
        $hasil = $this->pembayaranService->tanganiCallback($request->all());

        WebhookLog::query()->create([
            'provider' => 'xendit',
            'event_id' => (string) $data['id'],
            'external_id' => (string) $data['external_id'],
            'pesanan_id' => $hasil['pesanan_id'],
            'status_transaksi' => strtoupper((string) $data['status']),
            'signature_valid' => true,
            'duplikat' => $hasil['duplikat'],
            'diproses' => $hasil['diproses'],
            'http_status' => 200,
            'catatan' => $hasil['catatan'],
            'ip_pengirim' => $request->ip(),
            'payload' => $payloadMentah,
        ]);

        return response()->json([
            'status' => 'sukses',
            'message' => 'Callback Xendit diproses.',
            'duplikat' => $hasil['duplikat'],
        ]);
    }
}
