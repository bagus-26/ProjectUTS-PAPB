import http from 'k6/http';
import { check, sleep } from 'k6';
import { Counter } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL || 'https://artandyo.cloud';
const JWT_TOKEN = __ENV.JWT_TOKEN || '';

const server2Hits = new Counter('server_2_hits');
const server3Hits = new Counter('server_3_hits');

export const options = {
  stages: [
    { duration: '30s', target: 100 }, // Ramp-up 0 -> 100 VU
    { duration: '60s', target: 100 }, // Sustain 100 VU simultan
    { duration: '15s', target: 0 },   // Ramp-down 100 -> 0 VU
  ],
  thresholds: {
    http_req_failed: ['rate<0.05'],      // STR-01: Error rate < 5%
    http_req_duration: ['p(95)<2000'],   // STR-02: P95 < 2000 ms
  },
};

export default function () {
  const headers = JWT_TOKEN ? { Authorization: `Bearer ${JWT_TOKEN}` } : {};

  // 1. Health & Load Balancer Round Robin check
  const upRes = http.get(`${BASE_URL}/up`);
  check(upRes, { 'GET /up status 200': (r) => r.status === 200 });
  catatanServer(upRes);

  if (JWT_TOKEN) {
    // 2. Katalog Produk (terautentikasi JWT)
    const prodRes = http.get(`${BASE_URL}/api/produk`, { headers });
    check(prodRes, { 'GET /api/produk status 200': (r) => r.status === 200 });
    catatanServer(prodRes);

    // 3. Detail Produk ID 1
    const detailRes = http.get(`${BASE_URL}/api/produk/1`, { headers });
    check(detailRes, {
      'GET /api/produk/1 status 200/404': (r) => r.status === 200 || r.status === 404,
    });
    catatanServer(detailRes);

    // 4. Riwayat Pesanan Pelanggan
    const orderRes = http.get(`${BASE_URL}/api/pesanan`, { headers });
    check(orderRes, { 'GET /api/pesanan status 200': (r) => r.status === 200 });
    catatanServer(orderRes);
  }

  sleep(0.5);
}

function catatanServer(res) {
  const sid = (res.headers['X-Server-Id'] || res.headers['X-Server-ID'] || '').toLowerCase();
  if (sid === 'server-2') server2Hits.add(1);
  if (sid === 'server-3') server3Hits.add(1);
}
