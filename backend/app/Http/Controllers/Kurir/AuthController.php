<?php

namespace App\Http\Controllers\Kurir;

use App\Http\Controllers\Controller;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\ValidationException;
use Illuminate\View\View;

class AuthController extends Controller
{
    public function tampilkanLogin(): View|RedirectResponse
    {
        if (Auth::check() && Auth::user()?->apakahKurir()) {
            return redirect()->route('kurir.dashboard');
        }

        return view('kurir.auth.login');
    }

    public function login(Request $request): RedirectResponse
    {
        $kredensial = $request->validate([
            'email' => ['required', 'string', 'email'],
            'password' => ['required', 'string'],
        ]);

        $berhasil = Auth::attempt([
            'email' => $kredensial['email'],
            'password' => $kredensial['password'],
            'aktif' => true,
        ], $request->boolean('ingat'));

        if (! $berhasil || ! Auth::user()?->apakahKurir()) {
            Auth::logout();
            $request->session()->invalidate();
            $request->session()->regenerateToken();

            throw ValidationException::withMessages([
                'email' => 'Email atau kata sandi kurir tidak sesuai, atau akun tidak aktif.',
            ]);
        }

        $request->session()->regenerate();

        return redirect()->intended(route('kurir.dashboard'));
    }

    public function logout(Request $request): RedirectResponse
    {
        Auth::logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return redirect()->route('kurir.login');
    }
}
