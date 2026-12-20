@php
    $nama = $nama ?? 'dot';
    $kelas = $kelas ?? '';
@endphp
<svg class="ikon {{ $kelas }}" viewBox="0 0 24 24" fill="none" stroke="currentColor"
     stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
    @switch($nama)
        @case('dashboard')
            <rect x="3" y="3" width="7" height="7" rx="1.5"/>
            <rect x="14" y="3" width="7" height="7" rx="1.5"/>
            <rect x="3" y="14" width="7" height="7" rx="1.5"/>
            <rect x="14" y="14" width="7" height="7" rx="1.5"/>
            @break
        @case('receipt')
            <path d="M5 3h14v18l-3-2-2 2-2-2-2 2-2-2-3 2V3Z"/>
            <path d="M9 8h6M9 12h6M9 16h3"/>
            @break
        @case('utensils')
            <path d="M7 3v6a2.5 2.5 0 0 0 5 0V3"/>
            <path d="M9.5 11v10"/>
            <path d="M16 3c-1.5 1.8-2 3.4-2 5.5 0 1.6.7 2.6 2 3.2V21"/>
            @break
        @case('ticket')
            <path d="M3 8a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-2a2 2 0 0 0 0-4V8Z"/>
            <path d="M13 7v2M13 11v2M13 15v2"/>
            @break
        @case('chat')
            <path d="M21 12a8 8 0 0 1-8 8H5l-2 2V12a8 8 0 0 1 8-8h2a8 8 0 0 1 8 8Z"/>
            <path d="M8.5 10h7M8.5 14h4"/>
            @break
        @case('clock')
            <circle cx="12" cy="12" r="9"/>
            <path d="M12 7v5l3 2"/>
            @break
        @case('settings')
            <path d="M4 7h16M4 12h16M4 17h16"/>
            <circle cx="9" cy="7" r="2"/>
            <circle cx="15" cy="12" r="2"/>
            <circle cx="9" cy="17" r="2"/>
            @break
        @case('book')
            <path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/>
            <path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2Z"/>
            @break
        @case('package')
            <path d="m7.5 4.3 9 5.1"/>
            <path d="M21 8a2 2 0 0 0-1-1.7l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.7l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z"/>
            <path d="m3.3 7 8.7 5 8.7-5M12 22V12"/>
            @break
        @case('wallet')
            <path d="M19 7V5a2 2 0 0 0-2-2H5a2 2 0 0 0 0 4h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5"/>
            <path d="M16 12h2"/>
            @break
        @case('alert')
            <circle cx="12" cy="12" r="9"/>
            <path d="M12 8v4M12 16h.01"/>
            @break
        @case('inbox')
            <path d="M22 12h-6l-2 3h-4l-2-3H2"/>
            <path d="M5.5 5.1 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.5-6.9A2 2 0 0 0 16.8 4H7.2a2 2 0 0 0-1.7 1.1Z"/>
            @break
        @case('logout')
            <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/>
            <path d="m16 17 5-5-5-5M21 12H9"/>
            @break
        @case('plus')
            <path d="M12 5v14M5 12h14"/>
            @break
        @case('tag')
            <path d="M20.6 13.4 13.4 20.6a2 2 0 0 1-2.8 0L2 12V2h10l8.6 8.6a2 2 0 0 1 0 2.8Z"/>
            <circle cx="7" cy="7" r="1.4"/>
            @break
        @case('check')
            <path d="m20 6-11 11-5-5"/>
            @break
        @case('search')
            <circle cx="11" cy="11" r="7"/>
            <path d="m20 20-4-4"/>
            @break
        @case('arrow-left')
            <path d="M19 12H5M12 19l-7-7 7-7"/>
            @break
        @case('star')
            <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/>
            @break
    @endswitch
</svg>
