<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Redirect;

class GoogleAuthController extends Controller
{
    public function redirectToGoogle()
    {
        $clientId = config('services.google.client_id');
        $redirectUri = url('/auth/callback');
        
        return Redirect::to('https://accounts.google.com/o/oauth2/v2/auth')
            ->with('state', uniqid())
            ->with('client_id', $clientId)
            ->with('redirect_uri', $redirectUri)
            ->with('response_type', 'code')
            ->with('scope', 'openid email profile')
            ->with('access_type', 'offline')
            ->with('prompt', 'consent');
    }

    public function handleCallback(Request $request)
    {
        $code = $request->query('code');
        $clientId = config('services.google.client_id');
        $clientSecret = config('services.google.client_secret'); // Need to be configured
        $redirectUri = $request->query('redirect_uri') ?? url('/auth/callback');

        // Exchange code for tokens
        $tokenResponse = Http::asForm()->post('https://oauth2.googleapis.com/token', [
            'client_id' => $clientId,
            'client_secret' => $clientSecret,
            'code' => $code,
            'redirect_uri' => $redirectUri,
            'grant_type' => 'authorization_code',
        ]);

        if ($tokenResponse->failed()) {
            return Redirect::back()->withErrors(['Login Google gagal, coba lagi.']);
        }

        $tokenData = $tokenResponse->json();

        if (empty($tokenData['id_token'])) {
            return Redirect::back()->withErrors(['ID token tidak ditemukan.']);
        }

        $idToken = $tokenData['id_token'];

        // Call the existing API endpoint to log in
        $loginResponse = Http::post('/api/auth/google', [
            'id_token' => $idToken,
        ]);

        if ($loginResponse->failed()) {
            return Redirect::back()->withErrors(['Login Google gagal, coba lagi.']);
        }

        $loginData = $loginResponse->json();

        // Store token in session for subsequent requests
        session(['auth_token' => $loginData['token']]);

        return Redirect::to('/admin/dashboard')
            ->with('sukses', 'Berhasil masuk dengan Google!');
    }
}