@extends('layouts.app')

@section('content')
<div class="container mx-auto px-4 py-12 min-h-screen flex flex-col items-center justify-center">
    <div class="w-full max-w-md space-y-6 text-center">
        <h2 class="text-2xl font-bold text-gray-800">Masuk ke Akun Anda</h2>
        <p class="text-gray-600">Masuk dengan Google untuk mengakses seluruh fitur aplikasi.</p>
        
        <a href="{{ route('login.google') }}" 
           class="btn btn-google btn-block">
            <svg class="w-6 h-6 mr-2" fill="currentColor" viewBox="0 0 24 24">
                <path d="M16.37,13.16H8.63a3.37,3.37,0,0,1-3.37,-3.37L8.63,3.16A3.37,3.37,0,0,1,16.37,13.16zM10,9.5A5,5,0,0,0,5,4.5A5,5,0,0,0,10,4.5z"/>
            </svg>
            Masuk dengan Google
        </a>
    </div>
</div>
@endsection
@endsection