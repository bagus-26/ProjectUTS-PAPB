<?php

namespace App\Support;

class TerjemahanNotifikasi
{
    /**
     * Judul notifikasi sistem yang diterjemahkan untuk push berbahasa Inggris.
     *
     * @var array<string, string>
     */
    private const JUDUL = [
        'Pembayaran diterima' => 'Payment received',
        'Pesanan dikonfirmasi' => 'Order confirmed',
        'Pesanan sedang diproses' => 'Order being processed',
        'Pesanan sedang diracik' => 'Order being prepared',
        'Pesanan dalam pengiriman' => 'Order out for delivery',
        'Pesanan selesai' => 'Order completed',
        'Pesanan dibatalkan' => 'Order cancelled',
        'Status pesanan diperbarui' => 'Order status updated',
        'Poin reward bertambah' => 'Reward points added',
        'Balasan dari CS MakanYuk!' => 'Reply from MakanYuk! Support',
        'Tes Push Notifikasi MakanYuk!' => 'MakanYuk! Push Notification Test',
        'Kode Reset Password MakanYuk!' => 'MakanYuk! Password Reset Code',
        'Kode Verifikasi Email MakanYuk!' => 'MakanYuk! Email Verification Code',
        'Kode Verifikasi Nomor Handphone MakanYuk!' => 'MakanYuk! Phone Number Verification Code',
    ];

    /**
     * Pesan sistem yang terjemahannya identik tanpa data dinamis.
     *
     * @var array<string, string>
     */
    private const PESAN = [
        'Jika notifikasi ini muncul di bilah atas HP Android kamu, koneksi Firebase FCM sudah aktif.' => 'If this notification appears in your Android status bar, Firebase FCM is connected.',
        'Koneksi Firebase FCM Android berhasil mengirim notifikasi ke perangkatmu.' => 'The Android Firebase FCM connection successfully sent a notification to your device.',
    ];

    /**
     * Label status pesanan dari StatusPesanan::label().
     *
     * @var array<string, string>
     */
    private const STATUS = [
        'Menunggu Pembayaran' => 'Awaiting Payment',
        'Menunggu Konfirmasi' => 'Awaiting Confirmation',
        'Sudah Dibayar' => 'Paid',
        'Sedang Diproses' => 'Being Processed',
        'Sedang Diracik' => 'Being Prepared',
        'Dalam Pengiriman' => 'Out for Delivery',
        'Pesanan Selesai' => 'Order Completed',
        'Dibatalkan' => 'Cancelled',
    ];

    /**
     * Alasan pembatalan pilihan pelanggan/admin.
     *
     * @var array<string, string>
     */
    private const ALASAN = [
        'Dibatalkan oleh pelanggan' => 'Cancelled by the customer',
        'Dibatalkan oleh admin tanpa alasan khusus.' => 'Cancelled by the admin without a specific reason.',
        'Dibatalkan oleh pelanggan tanpa alasan khusus.' => 'Cancelled by the customer without a specific reason.',
        'Ingin ubah menu atau alamat' => 'Want to change the menu or address',
        'Ingin ganti metode pembayaran' => 'Want to change the payment method',
        'Menunggu terlalu lama' => 'Waiting too long',
        'Berubah pikiran' => 'Changed my mind',
    ];

    public static function judul(string $judul, string $locale): string
    {
        if ($locale !== 'en') {
            return $judul;
        }

        return self::JUDUL[$judul] ?? $judul;
    }

    public static function pesan(string $pesan, string $locale): string
    {
        if ($locale !== 'en') {
            return $pesan;
        }

        if (isset(self::PESAN[$pesan])) {
            return self::PESAN[$pesan];
        }

        if (preg_match('/^Kode reset password akun MakanYuk! kamu adalah: (.+?)\. Berlaku selama 15 menit\.$/s', $pesan, $cocok) === 1) {
            return "Your MakanYuk! account password reset code is: {$cocok[1]}. Valid for 15 minutes.";
        }

        if (preg_match('/^Kode verifikasi (Email|Nomor Handphone) kamu adalah: (.+?)\. Berlaku selama 15 menit\.$/s', $pesan, $cocok) === 1) {
            $saluran = $cocok[1] === 'Email' ? 'Email' : 'Phone Number';

            return "Your {$saluran} verification code is: {$cocok[2]}. Valid for 15 minutes.";
        }

        if (preg_match('/^Pesanan (.+?) telah dibatalkan\. Alasan: (.+)$/s', $pesan, $cocok) === 1) {
            $alasan = trim($cocok[2]);
            $alasanInggris = self::ALASAN[$alasan] ?? $alasan;

            return "Order {$cocok[1]} has been cancelled. Reason: {$alasanInggris}";
        }

        if (preg_match('/^Pesanan (.+?) kini berstatus (.+?)\.$/s', $pesan, $cocok) === 1) {
            $status = self::STATUS[$cocok[2]] ?? $cocok[2];

            return "Order {$cocok[1]} is now {$status}.";
        }

        $pola = [
            '/^Pembayaran pesanan (.+?) diterima\. Admin akan segera mengonfirmasi\.$/s' => 'Payment for order {0} received. Admin will confirm shortly.',
            '/^Pesanan (.+?) sudah dikonfirmasi dan akan segera diproses\.$/s' => 'Order {0} has been confirmed and will be processed shortly.',
            '/^Pesanan (.+?) sudah dikonfirmasi dan akan segera diracik\.$/s' => 'Order {0} has been confirmed and will be prepared shortly.',
            '/^Pesanan (.+?) sedang disiapkan oleh dapur\.$/s' => 'Order {0} is being prepared by the kitchen.',
            '/^Pesanan (.+?) sedang diantar\. Kurir: (.+?)\.$/s' => 'Order {0} is on its way. Courier: {1}.',
            '/^Pesanan (.+?) sedang diantar\.$/s' => 'Order {0} is on its way.',
            '/^Pesanan (.+?) sudah selesai\. Terima kasih sudah memesan!$/s' => 'Order {0} is complete. Thank you for ordering!',
            '/^Pesanan (.+?) selesai\. Kamu mendapat (\d+) poin reward\.$/s' => 'Order {0} completed. You earned {1} reward points.',
            '/^Pesanan (.+?) telah dibatalkan\.$/s' => 'Order {0} has been cancelled.',
        ];

        foreach ($pola as $regex => $templat) {
            if (preg_match($regex, $pesan, $cocok) === 1) {
                return (string) preg_replace_callback(
                    '/\{(\d+)\}/',
                    static fn (array $m): string => $cocok[((int) $m[1]) + 1] ?? '',
                    $templat,
                );
            }
        }

        return $pesan;
    }
}
