# Laporan Hasil Stress Test 100 Pengguna Simultan (`OPT-BON-02`)

- **Waktu Pengujian (UTC):** 2026-12-18T13:18:35.393015+00:00
- **Target Proxy VPS:** `https://artandyo.cloud`
- **Puncak Virtual Users:** `100 VU` (Ramp-up 30s → Sustain 60s → Ramp-down 15s)
- **Durasi Aktual:** `105.72 detik`

## Ringkasan Metrik

| ID | Metrik / Bukti Uji Beban | Hasil Pengukuran | Ambang Batas (Target) | Status |
|---|---|---|---|---|
| `STR-01` | **Error Rate (HTTP 5xx / 401 / Timeout)** | `0.0%` (0/9320 gagal) | `< 5%` | **PASS** |
| `STR-02` | **Response Time (Latency P95)** | `p95 = 925.09 ms` (avg `385.73 ms`, p50 `330.0 ms`, max `7230.34 ms`) | `p(95) < 2000 ms` | **PASS** |
| `STR-03` | **Throughput (Requests/sec)** | `88.16 req/s` (`9320` total request) | Stabil selama sustain 100 VU | **PASS** |
| `STR-04` | **Distribusi Round Robin (`X-Server-ID`)** | `server-2`: `4660` (`50.0%`), `server-3`: `4660` (`50.0%`) | Seimbang (~45%–55%) | **PASS** |
| `STR-05` | **Artifak Uji Beban** | `loadtest/stress_100vu.js`, `loadtest/stress_100vu.py`, & laporan ini | Tersedia di GitHub | **PASS** |

## Rincian Kode Status & Endpoint

- **Status HTTP:** `{"200": 9320}`
- **Distribusi Endpoint:** `{"/up": 2331, "/api/produk": 2327, "/api/produk/6": 453, "/api/pesanan": 2333, "/api/produk/5": 469, "/api/produk/4": 447, "/api/produk/3": 472, "/api/produk/2": 488}`
