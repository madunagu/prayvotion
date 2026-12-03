// k6 load test skeleton for API, search and media delivery (Phase 12).
// Run on staging with a valid token: k6 run -e API=https://staging -e TOKEN=... load-test.k6.js
// No external credentials are invented; nothing runs without a real backend.
import http from 'k6/http';
import { check } from 'k6';

export const options = {
  stages: [
    { duration: '1m', target: 20 },
    { duration: '3m', target: 50 },
    { duration: '1m', target: 0 },
  ],
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<500'],
  },
};

const API = __ENV.API || 'http://127.0.0.1:8000/api/v1';
const TOKEN = __ENV.TOKEN || '';
const headers = TOKEN ? { Authorization: `Bearer ${TOKEN}` } : {};

export default function () {
  check(http.get(`${API}/health`), { 'health 200': (r) => r.status === 200 });
  check(http.get(`${API}/search?q=worship`, { headers }), { 'search 200': (r) => r.status === 200 });
  // Feed + a published media + playback descriptor require a seeded staging DB + token.
  check(http.get(`${API}/home`, { headers }), { 'home 200': (r) => r.status === 200 });
}
