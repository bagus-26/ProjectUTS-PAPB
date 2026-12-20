<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\WebhookLog;
use Illuminate\Http\Request;
use Illuminate\View\View;

class WebhookLogController extends Controller
{
    public function index(Request $request): View
    {
        $filter = (string) $request->query('filter', '');
        $cari = trim((string) $request->query('cari', ''));

        $daftar = WebhookLog::query()
            ->with('pesanan')
            ->when($filter === 'valid', fn ($query) => $query->where('signature_valid', true))
            ->when($filter === 'invalid', fn ($query) => $query->where('signature_valid', false))
            ->when($filter === 'duplikat', fn ($query) => $query->where('duplikat', true))
            ->when($cari !== '', function ($query) use ($cari): void {
                $query->where(function ($inner) use ($cari): void {
                    $inner->where('external_id', 'like', '%'.$cari.'%')
                        ->orWhere('event_id', 'like', '%'.$cari.'%')
                        ->orWhere('status_transaksi', 'like', '%'.$cari.'%');
                });
            })
            ->orderByDesc('id')
            ->paginate(20)
            ->withQueryString();

        return view('admin.webhook.index', [
            'daftar' => $daftar,
            'filter' => $filter,
            'cari' => $cari,
            'totalSemua' => WebhookLog::query()->count(),
            'totalValid' => WebhookLog::query()->where('signature_valid', true)->count(),
            'totalInvalid' => WebhookLog::query()->where('signature_valid', false)->count(),
            'totalDuplikat' => WebhookLog::query()->where('duplikat', true)->count(),
        ]);
    }
}
