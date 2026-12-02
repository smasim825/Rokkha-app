import assert from 'node:assert/strict';
import { findBestRoutes, createRouteCache } from './routeFinder.js';

// Sample transit graph with 6 nodes and multiple lines/modes
const graph = {
  nodes: [
    { id: 'A', name: 'Origin Hub' },
    { id: 'B', name: 'Midtown' },
    { id: 'C', name: 'Station Central' },
    { id: 'D', name: 'Market Square' },
    { id: 'E', name: 'Tech Park' },
    { id: 'F', name: 'Destination Hub' },
  ],
  edges: [
    { id: 'e1', from: 'A', to: 'B', line: 'MRT-6', mode: 'metro', km: 3, minutes: 6, fare: 20 },
    { id: 'e2', from: 'B', to: 'F', line: 'MRT-6', mode: 'metro', km: 4, minutes: 8, fare: 20 },
    { id: 'e3', from: 'A', to: 'C', line: 'Bus-1', mode: 'bus', km: 3, minutes: 12, fare: 10 },
    { id: 'e4', from: 'C', to: 'F', line: 'Bus-1', mode: 'bus', km: 4, minutes: 15, fare: 10 },
    { id: 'e5', from: 'A', to: 'D', line: 'Leguna-2', mode: 'leguna', km: 2.5, minutes: 10, fare: 15 },
    { id: 'e6', from: 'D', to: 'F', line: 'Bus-2', mode: 'bus', km: 3.5, minutes: 14, fare: 12 },
    { id: 'e7', from: 'B', to: 'C', line: 'Walk-1', mode: 'walk', km: 0.4, minutes: 5, fare: 0 },
    { id: 'e8', from: 'C', to: 'E', line: 'Bus-3', mode: 'bus', km: 2, minutes: 9, fare: 10 },
    { id: 'e9', from: 'E', to: 'F', line: 'Rickshaw', mode: 'rickshaw', km: 1.5, minutes: 7, fare: 30 },
    { id: 'e10', from: 'A', to: 'E', line: 'CNG-Direct', mode: 'cng', km: 5, minutes: 16, fare: 120 },
  ],
};

// 1. Find optimal route and top 6 routes from A to F
const res = findBestRoutes(graph, 'A', 'F');
assert.equal(res.ok, true);
assert.ok(res.best !== null);
assert.ok(res.topRoutes.length >= 1 && res.topRoutes.length <= 6);

console.log(`Found ${res.totalCandidates} valid routes; returning top ${res.topRoutes.length}:`);
res.topRoutes.forEach((r, idx) => {
  console.log(
    `  #${idx + 1} [score=${r.score}] ${r.nodes.join(' -> ')} | ${r.totalMinutes} min | ৳${r.totalFare} | ${r.transfers} transfer(s)`
  );
});
if (res.backup) {
  console.log(`Backup route (${res.backup.backupType}): ${res.backup.nodes.join(' -> ')} (${res.backup.totalMinutes} min)`);
}

// 2. Test disruption: disable MRT-6
const disrupted = findBestRoutes(graph, 'A', 'F', { disabledLines: ['MRT-6'] });
assert.equal(disrupted.ok, true);
assert.ok(!disrupted.best.legs.some((l) => l.line === 'MRT-6'));
console.log(`With MRT-6 disabled, best route is: ${disrupted.best.nodes.join(' -> ')} (${disrupted.best.totalMinutes} min)`);

// 3. Test LRU cache
const cache = createRouteCache(50);
const first = cache.find(graph, 'A', 'F');
const second = cache.find(graph, 'A', 'F');
assert.equal(first.cached, undefined);
assert.equal(second.cached, true);
console.log('Cache check passed (second call served from LRU cache).');
