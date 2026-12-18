<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\DeviceToken;
use App\Models\PengaturanSistem;
use App\Services\FcmService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class PengaturanController extends Controller
{
    public function index(FcmService $fcmService): View
    {
        $firebaseSiap = $fcmService->terkonfigurasi();
        $kredensial = $fcmService->bacaKredensial();
        $jumlahPerangkat = DeviceToken::query()->count();

        return view('admin.pengaturan.index', [
            'admin' => auth()->user(),
            'firebaseProjectId' => $fcmService->projectId(),
            'firebaseClientEmail' => is_array($kredensial) ? ($kredensial['client_email'] ?? null) : null,
            'firebaseSiap' => $firebaseSiap,
            'jumlahPerangkat' => $jumlahPerangkat,
            'sistem' => [
                ['label' => 'Lingkungan', 'nilai' => app()->environment(), 'nada' => app()->isProduction() ? 'success' : 'warning'],
                ['label' => 'Debug mode', 'nilai' => config('app.debug') ? 'Aktif (jangan di produksi)' : 'Nonaktif', 'nada' => config('app.debug') ? 'danger' : 'success'],
                ['label' => 'URL aplikasi', 'nilai' => config('app.url'), 'nada' => 'neutral'],
                ['label' => 'Database', 'nilai' => config('database.default'), 'nada' => 'neutral'],
                ['label' => 'Cache', 'nilai' => config('cache.default'), 'nada' => 'neutral'],
                ['label' => 'Session', 'nilai' => config('session.driver'), 'nada' => 'neutral'],
                ['label' => 'Queue', 'nilai' => config('queue.default'), 'nada' => 'neutral'],
                ['label' => 'Push FCM', 'nilai' => $firebaseSiap ? "Siap ({$jumlahPerangkat} perangkat)" : 'Belum dikonfigurasi', 'nada' => $firebaseSiap ? 'success' : 'warning'],
                ['label' => 'Penyimpanan', 'nilai' => is_writable(storage_path()) ? 'Bisa ditulis' : 'Tidak bisa ditulis', 'nada' => is_writable(storage_path()) ? 'success' : 'danger'],
                ['label' => 'PHP / Laravel', 'nilai' => PHP_VERSION.' / '.app()->version(), 'nada' => 'neutral'],
            ],
        ]);
    }

    public function updateAkun(Request $request): RedirectResponse
    {
        $admin = $request->user();

        $data = $request->validate([
            'name' => ['required', 'string', 'max:100'],
            'email' => [
                'required',
                'string',
                'email',
                'max:150',
                Rule::unique('users', 'email')->ignore($admin->id),
            ],
        ]);

        $admin->update($data);

        return redirect()->route('admin.pengaturan')->with('sukses', 'Profil admin diperbarui.');
    }

    public function updateSandi(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'password_lama' => ['required', 'current_password'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        $request->user()->update([
            'password' => Hash::make($data['password']),
        ]);

        $request->session()->regenerate();

        return redirect()->route('admin.pengaturan')->with('sukses', 'Kata sandi admin diperbarui.');
    }

    public function updateFcm(Request $request): RedirectResponse
    {
        $data = $request->validate([
            'firebase_project_id' => ['required', 'string', 'max:120'],
            'service_account_file' => ['nullable', 'file', 'mimes:json,txt', 'max:512'],
            'firebase_service_account_json' => ['nullable', 'string', 'max:20000'],
        ]);

        PengaturanSistem::simpan('firebase_project_id', trim($data['firebase_project_id']));

        $jsonMentah = null;
        if ($request->hasFile('service_account_file')) {
            $jsonMentah = file_get_contents($request->file('service_account_file')->getRealPath()) ?: null;
        } elseif (! empty($data['firebase_service_account_json'])) {
            $jsonMentah = trim((string) $data['firebase_service_account_json']);
        }

        if ($jsonMentah !== null && $jsonMentah !== '') {
            $parsed = json_decode($jsonMentah, true);
            if (
                ! is_array($parsed)
                || ! is_string($parsed['client_email'] ?? null)
                || ! is_string($parsed['private_key'] ?? null)
            ) {
                return redirect()->back()->with('galat', 'Isi Service Account JSON Firebase tidak valid (harus memuat client_email dan private_key).');
            }

            if (is_string($parsed['project_id'] ?? null) && trim($parsed['project_id']) !== '') {
                PengaturanSistem::simpan('firebase_project_id', trim($parsed['project_id']));
            }

            PengaturanSistem::simpan('firebase_service_account_json', json_encode($parsed, JSON_UNESCAPED_SLASHES));
            Cache::flush();
        }

        return redirect()->route('admin.pengaturan')->with('sukses', 'Konfigurasi Firebase FCM berhasil disimpan.');
    }

    public function tesFcm(FcmService $fcmService): RedirectResponse
    {
        $hasil = $fcmService->kirimTes();

        $kunci = $hasil['terkirim'] > 0 ? 'sukses' : ($hasil['gagal'] > 0 ? 'galat' : 'sukses');

        return redirect()->route('admin.pengaturan')->with($kunci, $hasil['pesan']);
    }
}
