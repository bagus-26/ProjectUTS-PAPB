<?php

namespace App\Models;

use App\Support\StatusPesanan;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Pesanan extends Model
{
    protected $table = 'pesanan';

    protected $fillable = [
        'nomor_pesanan',
        'pelanggan_id',
        'kurir_id',
        'kurir_user_id',
        'kurir_nama_petugas',
        'kurir_telepon',
        'kurir_latitude',
        'kurir_longitude',
        'estimasi_tiba_menit',
        'metode_pembayaran_id',
        'nama_penerima',
        'phone',
        'region',
        'street_address',
        'detail_note',
        'label',
        'latitude',
        'longitude',
        'user_voucher_id',
        'discount_amount',
        'poin_diberikan',
        'alamat_penerima',
        'subtotal',
        'ongkos_kirim',
        'total',
        'status',
        'alasan_pembatalan',
        'catatan_admin_pembatalan',
        'dibatalkan_oleh',
        'kunci_idempoten',
        'xendit_invoice_id',
        'xendit_invoice_url',
        'xendit_status',
        'dibayar_pada',
        'dikirim_at',
        'selesai_at',
        'dibatalkan_pada',
        'permintaan_batal_pada',
        'permintaan_batal_alasan',
        'permintaan_batal_rekening',
        'permintaan_batal_status',
        'permintaan_batal_catatan_admin',
        'refund_status',
        'refund_amount',
        'refund_method',
        'xendit_refund_id',
        'refund_rekening_tujuan',
        'refund_failure_reason',
        'refund_catatan_admin',
        'refunded_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'subtotal' => 'integer',
            'ongkos_kirim' => 'integer',
            'total' => 'integer',
            'discount_amount' => 'integer',
            'poin_diberikan' => 'integer',
            'latitude' => 'float',
            'longitude' => 'float',
            'kurir_latitude' => 'float',
            'kurir_longitude' => 'float',
            'estimasi_tiba_menit' => 'integer',
            'dibayar_pada' => 'datetime',
            'dikirim_at' => 'datetime',
            'selesai_at' => 'datetime',
            'dibatalkan_pada' => 'datetime',
            'permintaan_batal_pada' => 'datetime',
            'refund_amount' => 'integer',
            'refunded_at' => 'datetime',
        ];
    }

    /**
     * Pesanan pernah menerima pembayaran sehingga pembatalan wajib refund.
     */
    public function sudahDibayar(): bool
    {
        return $this->dibayar_pada !== null
            || in_array(strtoupper((string) $this->xendit_status), ['PAID', 'SETTLED'], true)
            || in_array($this->status, [
                StatusPesanan::MENUNGGU_KONFIRMASI,
                StatusPesanan::DIBAYAR,
                StatusPesanan::DIPROSES,
                StatusPesanan::DIKIRIM,
                StatusPesanan::SELESAI,
            ], true);
    }

    /**
     * Pesanan dibatalkan setelah dibayar dan belum selesai direfund.
     */
    public function memerlukanRefund(): bool
    {
        if ($this->status !== StatusPesanan::DIBATALKAN) {
            return false;
        }

        return $this->sudahDibayar() || $this->refund_status !== null;
    }

    /**
     * @return BelongsTo<Pelanggan, $this>
     */
    public function pelanggan(): BelongsTo
    {
        return $this->belongsTo(Pelanggan::class);
    }

    /**
     * @return BelongsTo<Kurir, $this>
     */
    public function kurir(): BelongsTo
    {
        return $this->belongsTo(Kurir::class);
    }

    /**
     * @return BelongsTo<User, $this>
     */
    public function kurirPetugas(): BelongsTo
    {
        return $this->belongsTo(User::class, 'kurir_user_id');
    }

    /**
     * @return BelongsTo<MetodePembayaran, $this>
     */
    public function metodePembayaran(): BelongsTo
    {
        return $this->belongsTo(MetodePembayaran::class);
    }

    /**
     * @return BelongsTo<UserVoucher, $this>
     */
    public function voucher(): BelongsTo
    {
        return $this->belongsTo(UserVoucher::class, 'user_voucher_id');
    }

    /**
     * @return HasMany<DetailPesanan, $this>
     */
    public function detail(): HasMany
    {
        return $this->hasMany(DetailPesanan::class);
    }

    /**
     * @return HasMany<RiwayatStatusPesanan, $this>
     */
    public function riwayatStatus(): HasMany
    {
        return $this->hasMany(RiwayatStatusPesanan::class)->orderBy('id');
    }

    /**
     * @return HasMany<WebhookLog, $this>
     */
    public function webhookLogs(): HasMany
    {
        return $this->hasMany(WebhookLog::class)->orderByDesc('id');
    }

    /**
     * @return HasMany<UlasanProduk, $this>
     */
    public function ulasan(): HasMany
    {
        return $this->hasMany(UlasanProduk::class)->orderBy('id');
    }
}
