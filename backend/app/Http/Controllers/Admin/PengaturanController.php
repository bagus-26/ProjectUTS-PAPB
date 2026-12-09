<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Illuminate\View\View;

class PengaturanController extends Controller
{
    public function index(): View
    {
        $firebaseSiap = filled(config('services.firebase.project_id'))
            && is_file((string) config('services.firebase.credentials'));

        return view('admin.pengaturan.index', [
            'admin' => auth()->user(),
            'sistem' => [
                ['label' => 'Lingkungan', 'nilai' => app()->environment(), 'nada' => app()->isProduction() ? 'success' : 'warning'],
                ['label' => 'Debug mode', 'nilai' => config('app.debug') ? 'Aktif (jangan di produksi)' : 'Nonaktif', 'nada' => config('app.debug') ? 'danger' : 'success'],
                ['label' => 'URL aplikasi', 'nilai' => config('app.url'), 'nada' => 'neutral'],
                ['label' => 'Database', 'nilai' => config('database.default'), 'nada' => 'neutral'],
                ['label' => 'Cache', 'nilai' => config('cache.default'), 'nada' => 'neutral'],
                ['label' => 'Session', 'nilai' => config('session.driver'), 'nada' => 'neutral'],
                ['label' => 'Queue', 'nilai' => config('queue.default'), 'nada' => 'neutral'],
                ['label' => 'Push FCM', 'nilai' => $firebaseSiap ? 'Siap' : 'Belum dikonfigurasi', 'nada' => $firebaseSiap ? 'success' : 'warning'],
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
}
