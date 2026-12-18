<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class WebhookLog extends Model
{
    protected $table = 'webhook_logs';

    protected $fillable = [
        'provider',
        'event_id',
        'external_id',
        'pesanan_id',
        'status_transaksi',
        'signature_valid',
        'duplikat',
        'diproses',
        'http_status',
        'catatan',
        'ip_pengirim',
        'payload',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'signature_valid' => 'boolean',
            'duplikat' => 'boolean',
            'diproses' => 'boolean',
            'http_status' => 'integer',
            'payload' => 'array',
        ];
    }

    /**
     * @return BelongsTo<Pesanan, $this>
     */
    public function pesanan(): BelongsTo
    {
        return $this->belongsTo(Pesanan::class);
    }
}
