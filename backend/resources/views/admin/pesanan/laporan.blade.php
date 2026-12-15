<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Laporan Penjualan MakanYuk!</title>
    <style>
        body { font-family: system-ui, -apple-system, sans-serif; color: #1f2937; margin: 24px; }
        .head { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #4e342e; padding-bottom: 12px; margin-bottom: 16px; }
        h1 { margin: 0 0 4px; color: #4e342e; font-size: 22px; }
        .meta { font-size: 13px; color: #4b5563; }
        .summary { display: flex; gap: 24px; margin-bottom: 16px; background: #faf5ef; padding: 12px 16px; border-radius: 8px; }
        table { width: 100%; border-collapse: collapse; font-size: 13px; }
        th, td { border: 1px solid #d1d5db; padding: 8px 10px; text-align: left; }
        th { background: #f3ece4; color: #4e342e; }
        .num { text-align: right; white-space: nowrap; }
        .btn-print { background: #4e342e; color: #fff; border: none; padding: 8px 14px; border-radius: 6px; cursor: pointer; font-weight: 600; }
        @media print {
            .no-print { display: none; }
            body { margin: 8px; }
        }
    </style>
</head>
<body>
    <div class="head">
        <div>
            <h1>Laporan Penjualan — MakanYuk!</h1>
            <div class="meta">
                Dicetak: {{ $dibuatPada }}
                @if ($filter['status'] !== '') · Status: {{ \App\Support\StatusPesanan::label($filter['status']) }} @endif
                @if ($filter['dari'] !== '') · Dari: {{ $filter['dari'] }} @endif
                @if ($filter['sampai'] !== '') · Sampai: {{ $filter['sampai'] }} @endif
            </div>
        </div>
        <button class="btn-print no-print" type="button" onclick="window.print()">Cetak / Simpan PDF</button>
    </div>

    <div class="summary">
        <div><strong>Jumlah Pesanan:</strong> {{ number_format($pesanan->count(), 0, ',', '.') }}</div>
        <div><strong>Total Pendapatan Sah:</strong> {{ $totalPendapatan }}</div>
    </div>

    <table>
        <thead>
            <tr>
                <th>Nomor Pesanan</th>
                <th>Tanggal</th>
                <th>Penerima</th>
                <th>Kurir</th>
                <th>Metode</th>
                <th>Status</th>
                <th class="num">Total</th>
            </tr>
        </thead>
        <tbody>
            @forelse ($pesanan as $item)
                <tr>
                    <td>{{ $item->nomor_pesanan }}</td>
                    <td>{{ $item->created_at?->format('d/m/Y H:i') }}</td>
                    <td>{{ $item->nama_penerima }}</td>
                    <td>{{ $item->kurir?->nama ?? '-' }}</td>
                    <td>{{ $item->metodePembayaran?->nama ?? '-' }}</td>
                    <td>{{ \App\Support\StatusPesanan::label($item->status) }}</td>
                    <td class="num">{{ \App\Support\Uang::rupiah($item->total) }}</td>
                </tr>
            @empty
                <tr>
                    <td colspan="7">Tidak ada data pesanan untuk filter saat ini.</td>
                </tr>
            @endforelse
        </tbody>
    </table>
</body>
</html>
