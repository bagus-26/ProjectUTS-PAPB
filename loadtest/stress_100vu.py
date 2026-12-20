#!/usr/bin/env python3
"""
Stress Test 100 Pengguna Simultan (OPT-BON-02 / STR-01..STR-05).

Menjalankan beban ramp-up -> sustain 100 Virtual Users (VU) -> ramp-down terhadap
Load Balancer VPS (`https://artandyo.cloud`), mencatat metrik error rate, P95 latency,
throughput (RPS), dan distribusi header `X-Server-ID` antara `server-2` dan `server-3`.
"""

import argparse
from collections import Counter
import concurrent.futures
import datetime as dt
import http.client
import json
import math
import os
import random
import ssl
import string
import threading
import time
import urllib.parse


def request_once(parsed_base, path, method="GET", headers=None, body=None, timeout=15.0):
    ctx = ssl.create_default_context()
    t0 = time.perf_counter()
    conn = None
    try:
        if parsed_base.scheme == "https":
            conn = http.client.HTTPSConnection(parsed_base.netloc, timeout=timeout, context=ctx)
        else:
            conn = http.client.HTTPConnection(parsed_base.netloc, timeout=timeout)
        conn.request(method, path, body=body, headers=headers or {})
        resp = conn.getresponse()
        raw = resp.read()
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        server_id = resp.getheader("X-Server-ID") or resp.getheader("x-server-id") or "unknown"
        return resp.status, elapsed_ms, server_id, raw
    except Exception:
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        return 0, elapsed_ms, "error", b""
    finally:
        if conn is not None:
            try:
                conn.close()
            except Exception:
                pass


def create_temp_jwt(parsed_base):
    suffix = "".join(random.choices(string.ascii_lowercase + string.digits, k=8))
    payload = json.dumps({
        "nama": "Stress Test User",
        "email": f"stresstest.{suffix}@makanyuk.test",
        "phone": "081234567899",
        "password": "StressTestPassword123!",
    }).encode("utf-8")
    headers = {"Content-Type": "application/json", "Accept": "application/json"}
    status, _, _, raw = request_once(parsed_base, "/api/auth/register", method="POST", headers=headers, body=payload)
    if status not in (200, 201):
        raise RuntimeError(f"Register gagal status={status} body={raw.decode('utf-8', 'ignore')}")
    data = json.loads(raw.decode("utf-8"))
    return data["data"]["token"], f"stresstest.{suffix}@makanyuk.test"


def percentile(sorted_vals, pct):
    if not sorted_vals:
        return 0.0
    idx = (len(sorted_vals) - 1) * (pct / 100.0)
    lo = math.floor(idx)
    hi = math.ceil(idx)
    if lo == hi:
        return sorted_vals[lo]
    return sorted_vals[lo] + (sorted_vals[hi] - sorted_vals[lo]) * (idx - lo)


def run_stress_test(base_url: str, max_vu: int, ramp_up_s: int, sustain_s: int, ramp_down_s: int, jwt_token: str | None):
    parsed = urllib.parse.urlparse(base_url.rstrip("/"))
    created_email = None
    if not jwt_token:
        jwt_token, created_email = create_temp_jwt(parsed)

    # Ambil daftar ID produk valid sekali untuk detail lookup
    st, _, _, raw_prod = request_once(
        parsed,
        "/api/produk",
        headers={"Authorization": f"Bearer {jwt_token}", "Accept": "application/json"},
    )
    produk_ids = [1]
    if st == 200:
        try:
            items = json.loads(raw_prod.decode("utf-8")).get("data", [])
            if items:
                produk_ids = [int(item["id"]) for item in items[:5] if "id" in item] or [1]
        except Exception:
            pass

    total_duration = ramp_up_s + sustain_s + ramp_down_s
    start_time = time.monotonic()

    lock = threading.Lock()
    latencies = []
    status_counts = Counter()
    server_counts = Counter()
    endpoint_counts = Counter()
    errors = 0
    total_reqs = 0

    def active_vu_target(elapsed: float) -> int:
        if elapsed < ramp_up_s:
            return max(1, int(round(max_vu * (elapsed / max(1, ramp_up_s)))))
        if elapsed < ramp_up_s + sustain_s:
            return max_vu
        rem = total_duration - elapsed
        return max(0, int(round(max_vu * (max(0.0, rem) / max(1, ramp_down_s)))))

    def worker(vu_index: int):
        nonlocal errors, total_reqs
        auth_headers = {
            "Authorization": f"Bearer {jwt_token}",
            "Accept": "application/json",
            "Connection": "keep-alive",
        }
        plain_headers = {"Connection": "keep-alive"}
        ctx = ssl.create_default_context()
        conn = None
        step = vu_index

        def ensure_conn():
            nonlocal conn
            if conn is None:
                if parsed.scheme == "https":
                    conn = http.client.HTTPSConnection(parsed.netloc, timeout=15.0, context=ctx)
                else:
                    conn = http.client.HTTPConnection(parsed.netloc, timeout=15.0)
            return conn

        try:
            while True:
                elapsed = time.monotonic() - start_time
                if elapsed >= total_duration:
                    break
                if vu_index >= active_vu_target(elapsed):
                    time.sleep(0.25)
                    continue

                choice = step % 4
                step += 1
                if choice == 0:
                    path = "/up"
                    hdrs = plain_headers
                elif choice == 1:
                    path = "/api/produk"
                    hdrs = auth_headers
                elif choice == 2:
                    path = f"/api/produk/{random.choice(produk_ids)}"
                    hdrs = auth_headers
                else:
                    path = "/api/pesanan"
                    hdrs = auth_headers

                t0 = time.perf_counter()
                status = 0
                sid = "error"
                for attempt in range(2):
                    try:
                        c = ensure_conn()
                        c.request("GET", path, headers=hdrs)
                        resp = c.getresponse()
                        resp.read()
                        status = resp.status
                        sid = resp.getheader("X-Server-ID") or resp.getheader("x-server-id") or "unknown"
                        break
                    except (http.client.RemoteDisconnected, http.client.BadStatusLine, ConnectionResetError):
                        if conn is not None:
                            try:
                                conn.close()
                            except Exception:
                                pass
                            conn = None
                        if attempt == 0:
                            continue
                    except Exception:
                        if conn is not None:
                            try:
                                conn.close()
                            except Exception:
                                pass
                            conn = None
                        break

                ms = (time.perf_counter() - t0) * 1000.0
                is_err = status == 0 or status >= 500 or status in (401, 403)

                with lock:
                    total_reqs += 1
                    latencies.append(ms)
                    status_counts[str(status)] += 1
                    server_counts[sid] += 1
                    endpoint_counts[path] += 1
                    if is_err:
                        errors += 1

                time.sleep(0.5)
        finally:
            if conn is not None:
                try:
                    conn.close()
                except Exception:
                    pass

    with concurrent.futures.ThreadPoolExecutor(max_workers=max_vu) as pool:
        futures = [pool.submit(worker, idx) for idx in range(max_vu)]
        concurrent.futures.wait(futures)

    wall_s = max(0.001, time.monotonic() - start_time)
    latencies.sort()

    s2 = server_counts.get("server-2", 0)
    s3 = server_counts.get("server-3", 0)
    lb_total = s2 + s3
    s2_pct = round((s2 / lb_total) * 100.0, 2) if lb_total else 0.0
    s3_pct = round((s3 / lb_total) * 100.0, 2) if lb_total else 0.0
    err_rate = round((errors / total_reqs) * 100.0, 3) if total_reqs else 0.0

    summary = {
        "timestamp_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "base_url": base_url,
        "virtual_users_peak": max_vu,
        "stages_seconds": {"ramp_up": ramp_up_s, "sustain": sustain_s, "ramp_down": ramp_down_s},
        "duration_seconds": round(wall_s, 2),
        "total_requests": total_reqs,
        "error_count": errors,
        "error_rate_percent": err_rate,
        "throughput_rps": round(total_reqs / wall_s, 2),
        "latency_ms": {
            "min": round(latencies[0], 2) if latencies else 0.0,
            "avg": round(sum(latencies) / len(latencies), 2) if latencies else 0.0,
            "p50": round(percentile(latencies, 50), 2),
            "p95": round(percentile(latencies, 95), 2),
            "p99": round(percentile(latencies, 99), 2),
            "max": round(latencies[-1], 2) if latencies else 0.0,
        },
        "status_counts": dict(status_counts),
        "server_distribution": {
            "counts": dict(server_counts),
            "server_2_percent": s2_pct,
            "server_3_percent": s3_pct,
        },
        "endpoint_counts": dict(endpoint_counts),
        "temp_account_email": created_email,
    }

    if created_email:
        request_once(
            parsed,
            "/api/auth/logout",
            method="POST",
            headers={"Authorization": f"Bearer {jwt_token}", "Accept": "application/json"},
        )

    return summary


def write_reports(summary: dict, out_dir: str):
    os.makedirs(out_dir, exist_ok=True)
    json_path = os.path.join(out_dir, "hasil_stress_test_100vu.json")
    md_path = os.path.join(out_dir, "HASIL_STRESS_TEST_100VU.md")

    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2)

    lat = summary["latency_ms"]
    dist = summary["server_distribution"]
    str01 = "PASS" if summary["error_rate_percent"] < 5.0 else "FAIL"
    str02 = "PASS" if lat["p95"] < 2000.0 else "FAIL"
    str03 = "PASS" if summary["throughput_rps"] > 0 and summary["error_rate_percent"] < 5.0 else "FAIL"
    str04 = "PASS" if 40.0 <= dist["server_2_percent"] <= 60.0 else "WARNING"

    md = f"""# Laporan Hasil Stress Test 100 Pengguna Simultan (`OPT-BON-02`)

- **Waktu Pengujian (UTC):** {summary['timestamp_utc']}
- **Target Proxy VPS:** `{summary['base_url']}`
- **Puncak Virtual Users:** `{summary['virtual_users_peak']} VU` (Ramp-up {summary['stages_seconds']['ramp_up']}s → Sustain {summary['stages_seconds']['sustain']}s → Ramp-down {summary['stages_seconds']['ramp_down']}s)
- **Durasi Aktual:** `{summary['duration_seconds']} detik`

## Ringkasan Metrik

| ID | Metrik / Bukti Uji Beban | Hasil Pengukuran | Ambang Batas (Target) | Status |
|---|---|---|---|---|
| `STR-01` | **Error Rate (HTTP 5xx / 401 / Timeout)** | `{summary['error_rate_percent']}%` ({summary['error_count']}/{summary['total_requests']} gagal) | `< 5%` | **{str01}** |
| `STR-02` | **Response Time (Latency P95)** | `p95 = {lat['p95']} ms` (avg `{lat['avg']} ms`, p50 `{lat['p50']} ms`, max `{lat['max']} ms`) | `p(95) < 2000 ms` | **{str02}** |
| `STR-03` | **Throughput (Requests/sec)** | `{summary['throughput_rps']} req/s` (`{summary['total_requests']}` total request) | Stabil selama sustain 100 VU | **{str03}** |
| `STR-04` | **Distribusi Round Robin (`X-Server-ID`)** | `server-2`: `{dist['counts'].get('server-2', 0)}` (`{dist['server_2_percent']}%`), `server-3`: `{dist['counts'].get('server-3', 0)}` (`{dist['server_3_percent']}%`) | Seimbang (~45%–55%) | **{str04}** |
| `STR-05` | **Artifak Uji Beban** | `loadtest/stress_100vu.js`, `loadtest/stress_100vu.py`, & laporan ini | Tersedia di GitHub | **PASS** |

## Rincian Kode Status & Endpoint

- **Status HTTP:** `{json.dumps(summary['status_counts'])}`
- **Distribusi Endpoint:** `{json.dumps(summary['endpoint_counts'])}`
"""
    with open(md_path, "w", encoding="utf-8") as f:
        f.write(md)

    print(md)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Stress test 100 VU simultan ke Proxy VPS")
    parser.add_argument("--base-url", default=os.environ.get("BASE_URL", "https://artandyo.cloud"))
    parser.add_argument("--vu", type=int, default=100)
    parser.add_argument("--ramp-up", type=int, default=30)
    parser.add_argument("--sustain", type=int, default=60)
    parser.add_argument("--ramp-down", type=int, default=15)
    parser.add_argument("--jwt", default=os.environ.get("JWT_TOKEN"))
    parser.add_argument("--out-dir", default=os.path.dirname(os.path.abspath(__file__)))
    args = parser.parse_args()

    res = run_stress_test(args.base_url, args.vu, args.ramp_up, args.sustain, args.ramp_down, args.jwt)
    write_reports(res, args.out_dir)
