// k6 staging smoke (roadmap P2.3). NEVER point at production panel/VPN hosts.
// Usage: K6_BASE_URL=https://staging.example k6 run tools/load/k6_staging_smoke.js
import http from 'k6/http';
import { check, sleep } from 'k6';

export const options = {
  vus: 2,
  duration: '15s',
  thresholds: {
    http_req_failed: ['rate<0.05'],
    http_req_duration: ['p(95)<2000'],
  },
};

function assertStagingBase(url) {
  const u = String(url || '');
  if (!u.startsWith('https://')) {
    throw new Error('K6_BASE_URL must be https staging');
  }
  // Hard refuse known production hosts.
  const banned = [
    'k-pax.space',
    'x-plm.com',
    'panel.',
    'pay.platega.io',
  ];
  const lower = u.toLowerCase();
  for (const b of banned) {
    if (lower.includes(b) && !lower.includes('staging') && !lower.includes('ci-drill')) {
      throw new Error(`refusing production-like host: ${b}`);
    }
  }
  if (!lower.includes('staging') && !lower.includes('ci-drill') && !lower.includes('127.0.0.1') && !lower.includes('localhost')) {
    throw new Error('K6_BASE_URL must include staging|ci-drill|localhost');
  }
  return u.replace(/\/$/, '');
}

const BASE = assertStagingBase(__ENV.K6_BASE_URL);

export default function () {
  // Health-only: no auth, no subscription tokens, no customer paths.
  const res = http.get(`${BASE}/health`);
  check(res, {
    'status is 2xx/404/401 (reachable)': (r) => r.status > 0 && r.status < 500,
  });
  sleep(1);
}
