<?php

namespace Tests\Feature;

use App\Models\Keranjang;
use App\Models\Kurir;
use App\Models\MetodePembayaran;
use App\Models\Notifikasi;
use App\Models\Pelanggan;
use App\Models\Pesanan;
use App\Models\Produk;
use App\Models\Toko;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request as ClientRequest;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

class PembatalanRefundTest extends TestCase
{
    use RefreshDatabase;

    private string $statusInvoiceGet = 'PENDING';

    /** @var array<int, string> */
    private array $antreanRefund = ['SUCCEEDED'];

    private int $jumlahRefund = 0;

    protected function setUp(): void
    {
        parent::setUp();

        config()->set('xendit.secret_key', 'xnd_development_uji_rahasia');
        config()->set('xendit.callback_token', 'cb-token-pembatalan');
        $this->pasangHttpXendit();
    }

    private function pasangHttpXendit(): void
    {
        $this->jumlahRefund = 0;

        Http::fake(function (ClientRequest $request) {
            $url = $request->url();

            if ($request->method() === 'POST' && str_ends_with($url, '/v2/invoices')) {
                return Http::response([
                    'id' => 'inv_uji_1',
                    'invoice_url' => 'https://checkout.xendit.co/web/inv_uji_1',
                    'status' => 'PENDING',
                ], 200);
            }

            if ($request->method() === 'GET' && str_contains($url, '/v2/invoices/')) {
                $payload = [
                    'id' => 'inv_uji_1',
                    'status' => $this->statusInvoiceGet,
                ];

                if ($this->statusInvoiceGet === 'PAID') {
                    $payload['paid_amount'] = 55000;
                }

                return Http::response($payload, 200);
            }

            if ($request->method() === 'POST' && str_ends_with($url, '/refunds')) {
                $status = $this->antreanRefund[min($this->jumlahRefund, count($this->antreanRefund) - 1)] ?? 'SUCCEEDED';
                $this->jumlahRefund++;

                return Http::response([
                    'id' => 'rfd_'.$this->jumlahRefund,
                    'status' => $status,
                ], 200);
            }

            if (str_ends_with($url, '/expire!')) {
                return Http::response(['id' => 'inv_uji_1', 'status' => 'EXPIRED'], 200);
            }

            return Http::response([], 404);
        });
    }

    /**
     * @return array{headers: array<string, string>, pelanggan: Pelanggan, produk: Produk, pesanan: Pesanan}
     */
    private function buatPesanan(): array
    {
        $reg = $this->postJson('/api/auth/register', [
            'nama' => 'Sari Pembatalan',
            'email' => 'sari-batal@makanyuk.test',
            'phone' => '081234567801',
            'password' => 'rahasia123',
        ])->assertCreated();

        $headers = ['Authorization' => 'Bearer '.(string) $reg->json('data.token')];

        Toko::query()->create([
            'nama' => 'MakanYuk! Sukun',
            'jam_buka' => '00:00',
            'jam_tutup' => '23:59',
            'tutup_manual' => false,
        ]);

        $kurir = Kurir::query()->create([
            'nama' => 'Kurir Pembatalan',
            'wilayah' => 'Sukun',
            'tarif' => 5000,
            'aktif' => true,
        ]);

        MetodePembayaran::query()->create([
            'kode' => 'xendit_qris',
            'nama' => 'QRIS',
            'aktif' => true,
        ]);

        $produk = Produk::query()->create([
            'nama' => 'Nasi Goreng Batal',
            'harga' => 25000,
            'kategori' => 'Makanan',
            'stok' => 10,
            'tersedia' => true,
        ]);

        $pelanggan = Pelanggan::query()->where('email', 'sari-batal@makanyuk.test')->firstOrFail();

        Keranjang::query()->create([
            'pelanggan_id' => $pelanggan->id,
            'produk_id' => $produk->id,
            'jumlah' => 2,
        ]);

        $checkout = $this->postJson('/api/checkout', [
            'nama_penerima' => 'Sari Pembatalan',
            'alamat_penerima' => 'Jl. S. Supriadi No. 22, Sukun',
            'latitude' => -7.9912,
            'longitude' => 112.6208,
            'kurir_id' => $kurir->id,
            'metode_pembayaran' => 'xendit_qris',
        ], [...$headers, 'X-Kunci-Idempoten' => (string) Str::uuid()])->assertCreated();

        $pesanan = Pesanan::query()->findOrFail((int) $checkout->json('data.id'));

        return compact('headers', 'pelanggan', 'produk', 'pesanan');
    }

    private function bayarLewatWebhook(array $siap): Pesanan
    {
        $this->postJson('/api/webhooks/payment', [
            'id' => 'inv_uji_1',
            'external_id' => $siap['pesanan']->nomor_pesanan,
            'status' => 'PAID',
            'paid_amount' => 55000,
        ], ['x-callback-token' => 'cb-token-pembatalan'])
            ->assertOk()
            ->assertJsonPath('duplikat', false);

        return $siap['pesanan']->refresh();
    }

    private function buatAdmin(): User
    {
        $admin = User::query()->create([
            'name' => 'Admin Pembatalan',
            'email' => 'admin-batal@makanyuk.test',
            'password' => 'admin12345',
            'email_verified_at' => now(),
        ]);
        $admin->forceFill(['is_admin' => true])->save();

        return $admin;
    }

    public function test_pelanggan_membatalkan_pesanan_belum_dibayar_dan_stok_dikembalikan(): void
    {
        $siap = $this->buatPesanan();
        $siap['produk']->refresh();
        $this->assertSame(8, $siap['produk']->stok);

        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Salah pilih menu, belum dibayar',
        ], $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.status', 'dibatalkan')
            ->assertJsonPath('data.dibatalkan_oleh', 'pelanggan')
            ->assertJsonPath('data.perlu_refund', false)
            ->assertJsonPath('data.refund', null);

        $siap['pesanan']->refresh();
        $siap['produk']->refresh();
        $this->assertSame('dibatalkan', $siap['pesanan']->status);
        $this->assertNull($siap['pesanan']->permintaan_batal_status);
        $this->assertSame(10, $siap['produk']->stok);

        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Coba batalkan lagi',
        ], $siap['headers'])->assertStatus(409);
    }

    public function test_cek_pembayaran_memaksa_sinkron_xendit_dan_pesanan_terbayar_menunggu_konfirmasi_admin(): void
    {
        $siap = $this->buatPesanan();
        $this->statusInvoiceGet = 'PAID';

        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/cek-pembayaran', [], $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.status', 'dibayar');

        $siap['pesanan']->refresh();
        $this->assertSame('dibayar', $siap['pesanan']->status);
        $this->assertNotNull($siap['pesanan']->dibayar_pada);

        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Toko kehabisan bahan setelah saya bayar',
            'rekening_tujuan' => 'BCA 1234567890 a.n. Sari',
        ], $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.status', 'dibayar')
            ->assertJsonPath('data.permintaan_batal.status', 'menunggu')
            ->assertJsonPath('data.permintaan_batal.alasan', 'Toko kehabisan bahan setelah saya bayar')
            ->assertJsonPath('data.refund', null);

        $siap['pesanan']->refresh();
        $this->assertSame('dibayar', $siap['pesanan']->status);
        $this->assertSame('menunggu', $siap['pesanan']->permintaan_batal_status);
        $this->assertSame('BCA 1234567890 a.n. Sari', $siap['pesanan']->permintaan_batal_rekening);
        $this->assertNotNull($siap['pesanan']->permintaan_batal_pada);

        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Pengajuan ganda',
        ], $siap['headers'])->assertStatus(409);
    }

    public function test_ajukan_pembatalan_menyinkronkan_invoice_terbayar_sebelum_mengajukan(): void
    {
        $siap = $this->buatPesanan();
        $this->statusInvoiceGet = 'PAID';

        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Sudah transfer lewat QRIS tapi webhook belum masuk',
        ], $siap['headers'])
            ->assertOk()
            ->assertJsonPath('data.status', 'dibayar')
            ->assertJsonPath('data.permintaan_batal.status', 'menunggu');

        $siap['pesanan']->refresh();
        $this->assertSame('dibayar', $siap['pesanan']->status);
        $this->assertSame('menunggu', $siap['pesanan']->permintaan_batal_status);
    }

    public function test_pengajuan_pembatalan_ditolak_untuk_pesanan_dikirim_atau_selesai(): void
    {
        $siap = $this->buatPesanan();

        $siap['pesanan']->forceFill(['status' => 'dikirim'])->save();
        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Mau batalkan saat kurir sudah jalan',
        ], $siap['headers'])
            ->assertStatus(409)
            ->assertJsonPath('data.alasan', 'tidak_dapat_dibatalkan');

        $siap['pesanan']->forceFill(['status' => 'selesai'])->save();
        $this->postJson('/api/pesanan/'.$siap['pesanan']->id.'/ajukan-pembatalan', [
            'alasan' => 'Mau batalkan setelah pesanan selesai',
        ], $siap['headers'])
            ->assertStatus(409)
            ->assertJsonPath('data.alasan', 'tidak_dapat_dibatalkan');
    }

    public function test_admin_menyetujui_pembatalan_dan_refund_xendit_berhasil(): void
    {
        $siap = $this->buatPesanan();
        $pesanan = $this->bayarLewatWebhook($siap);
        $admin = $this->buatAdmin();

        $this->postJson('/api/pesanan/'.$pesanan->id.'/ajukan-pembatalan', [
            'alasan' => 'Toko mengonfirmasi stok habis',
            'rekening_tujuan' => 'BCA 1234567890 a.n. Sari',
        ], $siap['headers'])->assertOk();

        $this->actingAs($admin)
            ->get('/admin/pesanan/'.$pesanan->id)
            ->assertOk()
            ->assertSee('Pengajuan Pembatalan Pelanggan')
            ->assertSee('Setujui &amp; Refund', false);

        $this->actingAs($admin)
            ->get('/admin/pesanan')
            ->assertOk()
            ->assertSee('Minta Batal')
            ->assertSee($pesanan->nomor_pesanan);

        $this->actingAs($admin)
            ->get('/admin/ulasan-pembatalan?tab=pembatalan')
            ->assertOk()
            ->assertSee('Pengajuan Pembatalan Menunggu Konfirmasi')
            ->assertSee($pesanan->nomor_pesanan);

        $this->antreanRefund = ['SUCCEEDED'];

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/pembatalan/setujui', [
                'catatan_admin' => 'Stok habis dikonfirmasi dapur',
            ])
            ->assertRedirect();

        $pesanan->refresh();
        $siap['produk']->refresh();
        $this->assertSame('dibatalkan', $pesanan->status);
        $this->assertSame('disetujui', $pesanan->permintaan_batal_status);
        $this->assertSame('Stok habis dikonfirmasi dapur', $pesanan->permintaan_batal_catatan_admin);
        $this->assertSame('berhasil', $pesanan->refund_status);
        $this->assertSame(55000, $pesanan->refund_amount);
        $this->assertSame('Xendit', $pesanan->refund_method);
        $this->assertSame('rfd_1', $pesanan->xendit_refund_id);
        $this->assertSame('BCA 1234567890 a.n. Sari', $pesanan->refund_rekening_tujuan);
        $this->assertNotNull($pesanan->refunded_at);
        $this->assertSame(10, $siap['produk']->stok);

        Http::assertSent(fn (ClientRequest $request): bool => $request->method() === 'POST'
            && $request->url() === 'https://api.xendit.co/refunds'
            && $request->hasHeader('Idempotency-key', 'refund-'.$pesanan->nomor_pesanan)
            && (int) $request['amount'] === 55000
            && $request['invoice_id'] === 'inv_uji_1');

        $this->actingAs($admin)
            ->get('/admin/pesanan/'.$pesanan->id)
            ->assertOk()
            ->assertSee('Refund Berhasil')
            ->assertSee('rfd_1');
    }

    public function test_admin_menolak_pengajuan_wajib_catatan_dan_mengirim_notifikasi(): void
    {
        $siap = $this->buatPesanan();
        $pesanan = $this->bayarLewatWebhook($siap);
        $admin = $this->buatAdmin();

        $this->postJson('/api/pesanan/'.$pesanan->id.'/ajukan-pembatalan', [
            'alasan' => 'Berubah pikiran',
        ], $siap['headers'])->assertOk();

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/pembatalan/tolak', [
                'catatan_admin' => '',
            ])
            ->assertSessionHasErrors('catatan_admin');

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/pembatalan/tolak', [
                'catatan_admin' => 'Pesanan sudah dalam pengantaran',
            ])
            ->assertRedirect();

        $pesanan->refresh();
        $this->assertSame('dibayar', $pesanan->status);
        $this->assertSame('ditolak', $pesanan->permintaan_batal_status);
        $this->assertSame('Pesanan sudah dalam pengantaran', $pesanan->permintaan_batal_catatan_admin);
        $this->assertDatabaseHas('notifikasi', [
            'user_id' => $siap['pelanggan']->id,
            'judul' => 'Pengajuan pembatalan ditolak',
        ]);
        $this->assertTrue(
            Notifikasi::query()
                ->where('user_id', $siap['pelanggan']->id)
                ->where('pesan', 'like', '%Pesanan sudah dalam pengantaran%')
                ->exists(),
        );
    }

    public function test_refund_gagal_atau_pending_dapat_dicoba_ulang_dan_berhasil(): void
    {
        $siap = $this->buatPesanan();
        $pesanan = $this->bayarLewatWebhook($siap);
        $admin = $this->buatAdmin();

        $this->antreanRefund = ['PENDING', 'SUCCEEDED'];

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/status', [
                'status' => 'dibatalkan',
                'alasan_pembatalan' => 'Stok habis setelah pembayaran',
            ])
            ->assertRedirect();

        $pesanan->refresh();
        $this->assertSame('dibatalkan', $pesanan->status);
        $this->assertSame('diproses', $pesanan->refund_status);
        $this->assertSame('rfd_1', $pesanan->xendit_refund_id);

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/refund/proses')
            ->assertRedirect();

        $pesanan->refresh();
        $this->assertSame('berhasil', $pesanan->refund_status);
        $this->assertSame('rfd_2', $pesanan->xendit_refund_id);
        $this->assertNotNull($pesanan->refunded_at);
        $this->assertSame(2, $this->jumlahRefund);

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/refund/proses')
            ->assertRedirect();

        $this->assertSame(2, $this->jumlahRefund);
    }

    public function test_admin_dapat_menyelesaikan_refund_secara_manual(): void
    {
        $siap = $this->buatPesanan();
        $pesanan = $this->bayarLewatWebhook($siap);
        $admin = $this->buatAdmin();

        $this->antreanRefund = ['FAILED'];

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/status', [
                'status' => 'dibatalkan',
                'alasan_pembatalan' => 'Dibatalkan admin',
            ])
            ->assertRedirect();

        $pesanan->refresh();
        $this->assertSame('gagal', $pesanan->refund_status);

        $this->actingAs($admin)
            ->patch('/admin/pesanan/'.$pesanan->id.'/refund/manual', [
                'catatan' => 'Ditransfer manual via BCA, ref TRX-001',
                'rekening_tujuan' => 'BCA 999888777 a.n. Sari',
            ])
            ->assertRedirect();

        $pesanan->refresh();
        $this->assertSame('berhasil', $pesanan->refund_status);
        $this->assertSame('Transfer Manual', $pesanan->refund_method);
        $this->assertSame('BCA 999888777 a.n. Sari', $pesanan->refund_rekening_tujuan);
        $this->assertSame('Ditransfer manual via BCA, ref TRX-001', $pesanan->refund_catatan_admin);
        $this->assertNull($pesanan->refund_failure_reason);
        $this->assertNotNull($pesanan->refunded_at);
    }
}
