import assert from 'node:assert/strict';
import {
  findBestRoutes,
  findFloodEscapeRoutes,
  findRescueRoutes,
  createRouteCache,
} from './routeFinder.js';

// Sample Rokkha flood-response graph:
// Victim is at 'V1' (low-lying village), Rescuer boat/truck base is at 'R1',
// Safe shelters are 'S1' (Primary School) and 'S2' (Upazila Hospital).
const floodGraph = {
  nodes: [
    { id: 'R1', name: 'Rescue Base' },
    { id: 'V1', name: 'Victim Village' },
    { id: 'J1', name: 'East Embankment' },
    { id: 'J2', name: 'Submerged Bazaar' },
    { id: 'J3', name: 'Canal Ghat' },
    { id: 'S1', name: 'High School Shelter' },
    { id: 'S2', name: 'Upazila Hospital' },
  ],
  edges: [
    // Victim -> S1 via Submerged Bazaar (too deep to walk: 0.9m, high risk)
    { id: 'f1', from: 'V1', to: 'J2', line: 'Road-Low', mode: 'walk', minutes: 8, floodDepthM: 0.9, risk: 0.9 },
    { id: 'f2', from: 'J2', to: 'S1', line: 'Road-Low', mode: 'walk', minutes: 7, floodDepthM: 0.8, risk: 0.8 },

    // Victim -> S1 via East Embankment (dry walk + rickshaw, safe)
    { id: 'f3', from: 'V1', to: 'J1', line: 'Embankment-Walk', mode: 'walk', minutes: 12, floodDepthM: 0.1, risk: 0.1 },
    { id: 'f4', from: 'J1', to: 'S1', line: 'Embankment-Rickshaw', mode: 'rickshaw', minutes: 10, floodDepthM: 0.15, risk: 0.15 },

    // Victim -> S2 via Canal Ghat (boat waterway, safe backup)
    { id: 'f5', from: 'V1', to: 'J3', line: 'Ghat-Path', mode: 'walk', minutes: 6, floodDepthM: 0.2, risk: 0.2 },
    { id: 'f6', from: 'J3', to: 'S2', line: 'Surma-Boat', mode: 'boat', minutes: 14, isWaterway: true, floodDepthM: 1.8, risk: 0.2 },

    // Rescuer -> Victim via waterway boat (fast, unaffected by road depth)
    { id: 'r1', from: 'R1', to: 'J3', line: 'Rescue-Boat-1', mode: 'boat', minutes: 9, isWaterway: true, floodDepthM: 2.0, risk: 0.15 },
    { id: 'r2', from: 'J3', to: 'V1', line: 'Rescue-Boat-1', mode: 'boat', minutes: 7, isWaterway: true, floodDepthM: 1.2, risk: 0.2 },

    // Rescuer -> Victim via 4x4/truck road (partially flooded 0.6m)
    { id: 'r3', from: 'R1', to: 'J1', line: 'Highway-N2', mode: 'rescue_truck', minutes: 11, floodDepthM: 0.6, risk: 0.35 },
    { id: 'r4', from: 'J1', to: 'V1', line: 'Village-Link', mode: 'rescue_truck', minutes: 10, floodDepthM: 0.5, risk: 0.3 },
  ],
};

// 1. Victim escape routing to multiple shelters (S1, S2)
const victimRes = findFloodEscapeRoutes(floodGraph, 'V1', ['S1', 'S2']);
assert.equal(victimRes.ok, true);
assert.ok(!victimRes.best.nodes.includes('J2'), 'Must avoid deep flooded walk path J2');
assert.ok(victimRes.backup !== null, 'Should find a backup escape route to another shelter');
console.log('Victim best escape:', victimRes.best.nodes.join(' -> '), `(${victimRes.best.totalMinutes} min, risk=${victimRes.best.totalRisk})`);
console.log('Victim backup escape:', victimRes.backup.nodes.join(' -> '), `(${victimRes.backup.totalMinutes} min, ${victimRes.backup.backupType})`);

// 2. Rescuer dispatch + evacuation routing (R1 -> V1 -> [S1, S2])
const rescueRes = findRescueRoutes(floodGraph, 'R1', 'V1', ['S1', 'S2']);
assert.equal(rescueRes.ok, true);
assert.ok(rescueRes.outbound.best !== null);
assert.ok(rescueRes.evacuation.best !== null);
console.log(
  'Rescuer outbound:',
  rescueRes.outbound.best.nodes.join(' -> '),
  `(${rescueRes.outbound.best.totalMinutes} min)`
);
console.log(
  'Rescuer evacuation:',
  rescueRes.evacuation.best.nodes.join(' -> '),
  `(${rescueRes.evacuation.best.totalMinutes} min)`
);
console.log('Combined rescue mission time:', rescueRes.combinedMinutes, 'min');

// 3. Cache key isolation across graphs and Set options
const cache = createRouteCache(20);
const altGraph = {
  nodes: [{ id: 'A' }, { id: 'B' }],
  edges: [{ id: 'e1', from: 'A', to: 'B', mode: 'walk', minutes: 5 }],
};
const otherGraph = {
  nodes: [{ id: 'A' }, { id: 'B' }],
  edges: [{ id: 'e1', from: 'A', to: 'B', mode: 'walk', minutes: 25 }],
};
const c1 = cache.find(altGraph, 'A', 'B', { blockedNodes: new Set(['X']) });
const c2 = cache.find(otherGraph, 'A', 'B', { blockedNodes: new Set(['X']) });
assert.equal(c1.best.totalMinutes, 5);
assert.equal(c2.best.totalMinutes, 25);

// 4. Unnamed edges with same mode must NOT merge into 1 leg
const multiBusGraph = {
  nodes: [{ id: 'A' }, { id: 'B' }, { id: 'C' }],
  edges: [
    { id: 'b1', from: 'A', to: 'B', mode: 'bus', minutes: 10 },
    { id: 'b2', from: 'B', to: 'C', mode: 'bus', minutes: 10 },
  ],
};
const multiBusRes = findBestRoutes(multiBusGraph, 'A', 'C');
assert.equal(multiBusRes.best.legs.length, 2);
assert.equal(multiBusRes.best.transfers, 1);

console.log('All Rokkha flood-routing and engine fix assertions passed.');
