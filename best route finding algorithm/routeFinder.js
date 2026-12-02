/**
 * Portable Optimal Route Finder (Top-K Best Routes + Backup + LRU Cache)
 * Extracted & generalized from IAIT_hackathon (server/engine/router.js & src/engine/router.js),
 * extended with branch-and-bound pruning and flood-aware victim/rescuer routing for Rokkha.
 *
 * Zero dependencies — works in Node.js, Next.js, React/Vite, or any browser ES module environment.
 */

const round1 = (x) => Math.round(x * 10) / 10;

export const DEFAULT_CONFIG = {
  maxHops: 6,           // Maximum edges (hops) in a single route
  maxDfsNodes: 200000,  // Safety cap on DFS node visits to prevent runaway search
  topK: 6,              // Store/return up to the best 6 routes between origin and destination(s)
  transferWalkMinutes: 4,
  boardWait: {
    metro: 5,
    bus: 8,
    leguna: 5,
    rickshaw: 2,
    cng: 4,
    walk: 0,
    boat: 5,
    ambulance: 1,
    rescue_truck: 1,
    '4x4': 1,
  },
  weights: {
    minutesWeight: 1,
    fareWeight: 0.4,
    transferWeight: 8,
    riskWeight: 0,      // Set > 0 (e.g. 25) for flood/hazard-aware routing
  },
  modeLimits: {
    walk: { maxDepthM: 0.45 },
    rickshaw: { maxDepthM: 0.45 },
    cng: { maxDepthM: 0.25 },
    bus: { maxDepthM: 0.5 },
    ambulance: { maxDepthM: 0.4 },
    '4x4': { maxDepthM: 0.7 },
    rescue_truck: { maxDepthM: 0.9 },
    boat: { minDepthM: 0.2 },
  },
};

export const ROUTING_PROFILES = {
  victim: {
    allowedModes: ['walk', 'boat', 'rickshaw'],
    config: {
      boardWait: { walk: 0, boat: 5, rickshaw: 2 },
      weights: { minutesWeight: 1, fareWeight: 0, transferWeight: 6, riskWeight: 25 },
    },
  },
  rescuer: {
    allowedModes: ['boat', 'ambulance', 'rescue_truck', '4x4'],
    config: {
      boardWait: { boat: 2, ambulance: 1, rescue_truck: 1, '4x4': 1 },
      weights: { minutesWeight: 1, fareWeight: 0, transferWeight: 4, riskWeight: 10 },
    },
  },
};

const adjCache = new WeakMap();
const graphIdMap = new WeakMap();
let nextGraphId = 1;

function getGraphId(graph) {
  if (!graph || typeof graph !== 'object') return 0;
  let id = graphIdMap.get(graph);
  if (!id) {
    id = nextGraphId++;
    graphIdMap.set(graph, id);
  }
  return id;
}

function getLookupValue(source, key) {
  if (!source || key == null) return undefined;
  if (source instanceof Map) return source.get(key);
  return Object.prototype.hasOwnProperty.call(source, key) ? source[key] : undefined;
}

function stableSerialize(value) {
  if (value === null || typeof value !== 'object') return JSON.stringify(value);
  if (value instanceof Set) {
    return `Set(${JSON.stringify([...value].map((v) => stableSerialize(v)).sort())})`;
  }
  if (value instanceof Map) {
    const entries = [...value.entries()]
      .map(([k, v]) => [String(k), stableSerialize(v)])
      .sort((a, b) => (a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : 0));
    return `Map(${JSON.stringify(entries)})`;
  }
  if (Array.isArray(value)) {
    return `[${value.map((v) => stableSerialize(v)).join(',')}]`;
  }
  const keys = Object.keys(value).sort();
  return `{${keys.map((k) => `${JSON.stringify(k)}:${stableSerialize(value[k])}`).join(',')}}`;
}

/**
 * Build an adjacency list from a list of nodes and edges.
 * @param {Array<{id: string}>} nodes
 * @param {Array<{id: string, from: string, to: string, line?: string, mode?: string, km?: number, minutes: number, fare?: number, bidirectional?: boolean, floodDepthM?: number, risk?: number, isWaterway?: boolean}>} edges
 * @returns {Map<string, Array<{edge: object, to: string}>>}
 */
export function buildAdjacency(nodes, edges) {
  const adj = new Map(nodes.map((n) => [n.id, []]));
  for (const edge of edges) {
    if (!adj.has(edge.from) || !adj.has(edge.to)) continue;
    if (!(typeof edge.minutes === 'number' && Number.isFinite(edge.minutes) && edge.minutes > 0)) continue;
    adj.get(edge.from).push({ edge, to: edge.to });
    if (edge.bidirectional !== false) {
      adj.get(edge.to).push({ edge, to: edge.from });
    }
  }
  return adj;
}

function getAdjacency(graph) {
  const cached = adjCache.get(graph);
  if (
    cached &&
    cached.nodes === graph.nodes &&
    cached.edges === graph.edges &&
    cached.nodesLen === graph.nodes.length &&
    cached.edgesLen === graph.edges.length
  ) {
    return cached.adj;
  }
  const adj = buildAdjacency(graph.nodes, graph.edges);
  adjCache.set(graph, {
    nodes: graph.nodes,
    edges: graph.edges,
    nodesLen: graph.nodes.length,
    edgesLen: graph.edges.length,
    adj,
  });
  return adj;
}

/**
 * Evaluate whether an edge is usable under current scenario/constraints and compute its effective travel time & flood risk.
 */
function evaluateEdge(edge, from, to, origin, destSet, ctx, config) {
  if (ctx.disabledLines.has(edge.line)) return { ok: false, reason: 'disabled_line' };
  if (ctx.blockedEdges.has(edge.id)) return { ok: false, reason: 'blocked_edge' };
  if (ctx.avoidModes.has(edge.mode)) return { ok: false, reason: 'avoid_mode' };
  if (ctx.allowedModes && !ctx.allowedModes.has(edge.mode)) return { ok: false, reason: 'not_allowed_mode' };

  const isEndpoint = (id) => id === origin || destSet.has(id);
  if (!isEndpoint(to) && (ctx.blockedNodes.has(to) || ctx.avoidNodes.has(to))) {
    return { ok: false, reason: 'blocked_or_avoided_node' };
  }

  const depthOverride = getLookupValue(ctx.edgeFloodDepths, edge.id);
  const depthM = Math.max(0, Number(depthOverride ?? edge.floodDepthM ?? 0) || 0);
  const modeLimit = config.modeLimits?.[edge.mode];

  if (modeLimit?.maxDepthM != null && depthM > modeLimit.maxDepthM) {
    return { ok: false, reason: 'flood_depth_exceeded' };
  }
  if (modeLimit?.minDepthM != null && !edge.isWaterway && depthM < modeLimit.minDepthM) {
    return { ok: false, reason: 'insufficient_water_for_boat' };
  }

  const riskOverride = getLookupValue(ctx.edgeRisks, edge.id);
  const risk = Math.max(0, Number(riskOverride ?? edge.risk ?? 0) || 0);
  if (ctx.maxEdgeRisk != null && risk > ctx.maxEdgeRisk) {
    return { ok: false, reason: 'risk_too_high' };
  }

  let mult = 1;
  if (ctx.rush && edge.mode !== 'metro' && edge.mode !== 'walk' && edge.mode !== 'boat') {
    mult *= ctx.rushMultiplier ?? 1.3;
  }
  if (ctx.rainNodes.has(from) || ctx.rainNodes.has(to)) {
    mult *= ctx.rainMultiplier ?? 1.25;
  }
  if (depthM > 0 && edge.mode !== 'boat' && edge.mode !== 'metro') {
    mult *= 1 + depthM * (ctx.floodSlowdownPerMeter ?? 0.5);
  }

  const delay = ctx.delays.get(edge.id) || ctx.delays.get(edge.line) || null;
  const rate = delay ? Math.max(0, Number(delay.rate) || 0) : 0;
  const extraMinutes = delay ? Math.max(0, Number(delay.extraMinutes) || 0) : 0;

  const runMinutes = round1(edge.minutes * (1 + rate) * mult);
  const minutes = round1(runMinutes + extraMinutes);
  return {
    ok: true,
    minutes,
    runMinutes,
    delayKey: delay ? (delay.edgeId || delay.line) : null,
    extraMinutes,
    depthM,
    risk,
  };
}

/**
 * Merge consecutive edges on the same line into a single leg and compute totals & score.
 */
function buildRouteOption(steps, config) {
  const legs = [];
  for (const s of steps) {
    const lineId = s.edge.line || s.edge.id;
    const mode = s.edge.mode || 'default';
    const last = legs[legs.length - 1];

    if (last && last.line === lineId) {
      const dupDelay = s.st.delayKey && last.delayKeys.includes(s.st.delayKey);
      if (s.st.delayKey && !dupDelay) last.delayKeys.push(s.st.delayKey);
      last.to = s.to;
      last.stops.push(s.to);
      last.km = round1(last.km + (s.edge.km || 0));
      last.rideMinutes = round1(last.rideMinutes + (dupDelay ? s.st.runMinutes : s.st.minutes));
      last.fare = round1(last.fare + (s.edge.fare || 0));
      last.risk = round1(last.risk + s.st.risk);
      last.maxDepthM = Math.max(last.maxDepthM, s.st.depthM);
      last.edgeIds.push(s.edge.id);
    } else {
      legs.push({
        line: lineId,
        mode,
        from: s.from,
        to: s.to,
        stops: [s.from, s.to],
        km: s.edge.km || 0,
        rideMinutes: s.st.minutes,
        waitMinutes: config.boardWait[mode] ?? 0,
        fare: s.edge.fare || 0,
        risk: s.st.risk,
        maxDepthM: s.st.depthM,
        delayKeys: s.st.delayKey ? [s.st.delayKey] : [],
        edgeIds: [s.edge.id],
      });
    }
  }

  let transferWalkMinutes = 0;
  for (let i = 1; i < legs.length; i++) {
    if (legs[i].mode !== 'walk' && legs[i - 1].mode !== 'walk') {
      transferWalkMinutes += config.transferWalkMinutes;
    }
  }

  const totalMinutes = Math.round(
    legs.reduce((sum, l) => sum + l.rideMinutes + l.waitMinutes, 0) + transferWalkMinutes
  );
  const totalFare = round1(legs.reduce((sum, l) => sum + l.fare, 0));
  const totalRisk = round1(legs.reduce((sum, l) => sum + l.risk, 0));
  const maxDepthM = legs.reduce((m, l) => Math.max(m, l.maxDepthM), 0);
  const transfers = Math.max(0, legs.filter((l) => l.mode !== 'walk').length - 1);

  const w = config.weights;
  const score = round1(
    totalMinutes * (w.minutesWeight ?? 1) +
    totalFare * (w.fareWeight ?? 0) +
    transfers * (w.transferWeight ?? 0) +
    totalRisk * (w.riskWeight ?? 0)
  );

  const signature = legs.map((l) => `${l.line}:${l.from}>${l.to}`).join('|');

  return {
    signature,
    destination: steps[steps.length - 1].to,
    nodes: [steps[0].from, ...steps.map((s) => s.to)],
    legs,
    totalMinutes,
    totalFare,
    totalRisk,
    maxDepthM,
    transfers,
    transferWalkMinutes,
    score,
  };
}

function compareRoutes(a, b) {
  return (
    a.score - b.score ||
    a.totalMinutes - b.totalMinutes ||
    a.totalRisk - b.totalRisk ||
    a.totalFare - b.totalFare ||
    (a.signature < b.signature ? -1 : a.signature > b.signature ? 1 : 0)
  );
}

/**
 * Pick the best backup route that avoids sharing critical services with the primary route.
 */
export function pickBackupRoute(primary, allSorted) {
  if (!primary) return null;
  const serviceKey = (leg) => (leg.mode === 'walk' ? [] : [`L:${leg.line}`]);
  const primaryKeys = new Set(primary.legs.flatMap(serviceKey));
  const nonWalkLegs = primary.legs.filter((l) => l.mode !== 'walk');
  if (!nonWalkLegs.length) return null;

  const criticalLeg = nonWalkLegs.reduce((a, b) => (b.rideMinutes > a.rideMinutes ? b : a));
  const criticalKeys = new Set(serviceKey(criticalLeg));

  const candidates = allSorted.filter((r) => r.signature !== primary.signature);
  const disjoint = candidates.find((r) => !r.legs.flatMap(serviceKey).some((k) => primaryKeys.has(k)));
  if (disjoint) return { ...disjoint, backupType: 'no_shared_service' };

  const avoidsCritical = candidates.find((r) => !r.legs.flatMap(serviceKey).some((k) => criticalKeys.has(k)));
  return avoidsCritical ? { ...avoidsCritical, backupType: 'avoids_critical_leg' } : null;
}

/**
 * Find the optimal route and store up to `topK` (default 6) best routes between `origin` and `dest`.
 * `dest` may be a single node ID or an Array/Set of destination node IDs (e.g., multiple safe shelters).
 *
 * @param {{ nodes: Array, edges: Array }} graph
 * @param {string} origin
 * @param {string|string[]|Set<string>} dest
 * @param {object} [options] - Constraints, scenario disruptions, and config overrides
 * @returns {{ ok: boolean, status: string, best: object|null, topRoutes: Array, backup: object|null, stats: object }}
 */
export function findBestRoutes(graph, origin, dest, options = {}) {
  const config = {
    ...DEFAULT_CONFIG,
    ...(options.config || {}),
    boardWait: { ...DEFAULT_CONFIG.boardWait, ...(options.config?.boardWait || {}) },
    weights: { ...DEFAULT_CONFIG.weights, ...(options.config?.weights || {}) },
    modeLimits: { ...DEFAULT_CONFIG.modeLimits, ...(options.config?.modeLimits || {}) },
  };

  const destList = dest instanceof Set ? [...dest] : Array.isArray(dest) ? dest : [dest];
  const destSet = new Set(destList);

  const nodeIds = new Set(graph.nodes.map((n) => n.id));
  if (!nodeIds.has(origin) || destSet.size === 0 || [...destSet].some((d) => !nodeIds.has(d))) {
    return { ok: false, status: 'INVALID_INPUT', best: null, topRoutes: [], backup: null, stats: {} };
  }
  if (destSet.has(origin)) {
    return { ok: false, status: 'SAME_NODE', best: null, topRoutes: [], backup: null, stats: {} };
  }

  const delaysMap = new Map();
  for (const d of options.delays || []) {
    if (d.edgeId) delaysMap.set(d.edgeId, d);
    else if (d.line) delaysMap.set(d.line, d);
  }

  const ctx = {
    disabledLines: new Set(options.disabledLines || []),
    blockedEdges: new Set(options.blockedEdges || []),
    blockedNodes: new Set(options.blockedNodes || []),
    avoidNodes: new Set(options.avoidNodes || []),
    avoidModes: new Set(options.avoidModes || []),
    allowedModes: options.allowedModes ? new Set(options.allowedModes) : null,
    rainNodes: new Set(options.rainNodes || []),
    rush: Boolean(options.rush),
    rushMultiplier: options.rushMultiplier,
    rainMultiplier: options.rainMultiplier,
    floodSlowdownPerMeter: options.floodSlowdownPerMeter,
    edgeFloodDepths: options.edgeFloodDepths || null,
    edgeRisks: options.edgeRisks || null,
    maxEdgeRisk: options.maxEdgeRisk ?? null,
    delays: delaysMap,
  };

  const adj = getAdjacency(graph);
  const maxHops = options.maxHops ?? config.maxHops;
  const maxDfsNodes = options.maxDfsNodes ?? config.maxDfsNodes;
  const topK = options.topK ?? config.topK;

  const stats = { dfsNodes: 0, pathsFound: 0, pruned: 0, complete: true };
  const bySignature = new Map();
  let topKScores = [];
  const steps = [];
  const visited = new Set([origin]);
  const w = config.weights;

  const recordCandidate = (route) => {
    const existing = bySignature.get(route.signature);
    if (existing && compareRoutes(existing, route) <= 0) return;
    bySignature.set(route.signature, route);
    topKScores = [...bySignature.values()].sort(compareRoutes).slice(0, topK).map((r) => r.score);
  };

  // Depth-Limited DFS with branch-and-bound pruning over simple paths
  (function dfs(u, curRawMin, curFare, curRisk, nonWalkCount, lastLine, lastMode, lastDelayKeys, transferWalk) {
    if (++stats.dfsNodes > maxDfsNodes) {
      stats.complete = false;
      return;
    }

    const curTransfers = Math.max(0, nonWalkCount - 1);
    const curTotalMin = Math.round(curRawMin + transferWalk);

    if (options.maxTransfers != null && curTransfers > options.maxTransfers) {
      stats.pruned++;
      return;
    }
    if (options.maxTravelTime != null && curTotalMin > options.maxTravelTime) {
      stats.pruned++;
      return;
    }
    if (options.maxBudget != null && curFare > options.maxBudget) {
      stats.pruned++;
      return;
    }

    const lowerScore =
      curTotalMin * (w.minutesWeight ?? 1) +
      curFare * (w.fareWeight ?? 0) +
      curTransfers * (w.transferWeight ?? 0) +
      curRisk * (w.riskWeight ?? 0);

    if (topK > 0 && topKScores.length >= topK && lowerScore > topKScores[topK - 1] + 0.5) {
      stats.pruned++;
      return;
    }

    if (destSet.has(u)) {
      stats.pathsFound++;
      const route = buildRouteOption(steps, config);
      recordCandidate(route);
      return;
    }
    if (steps.length >= maxHops) return;

    for (const { edge, to } of adj.get(u) || []) {
      if (!stats.complete) return;
      if (visited.has(to)) continue;
      const st = evaluateEdge(edge, u, to, origin, destSet, ctx, config);
      if (!st.ok) continue;

      const lineId = edge.line || edge.id;
      const mode = edge.mode || 'default';
      const sameLine = lastLine === lineId;

      let addedMin = 0;
      let nextDelayKeys = lastDelayKeys;
      let nextNonWalkCount = nonWalkCount;
      let nextTransferWalk = transferWalk;

      if (sameLine) {
        const dupDelay = st.delayKey && lastDelayKeys.includes(st.delayKey);
        if (st.delayKey && !dupDelay) {
          nextDelayKeys = [...lastDelayKeys, st.delayKey];
        }
        addedMin = dupDelay ? st.runMinutes : st.minutes;
      } else {
        addedMin = st.minutes + (config.boardWait[mode] ?? 0);
        nextDelayKeys = st.delayKey ? [st.delayKey] : [];
        if (mode !== 'walk') {
          nextNonWalkCount = nonWalkCount + 1;
        }
        if (lastMode !== null && mode !== 'walk' && lastMode !== 'walk') {
          nextTransferWalk = transferWalk + config.transferWalkMinutes;
        }
      }

      steps.push({ edge, from: u, to, st });
      visited.add(to);
      dfs(
        to,
        curRawMin + addedMin,
        curFare + (edge.fare || 0),
        curRisk + st.risk,
        nextNonWalkCount,
        lineId,
        mode,
        nextDelayKeys,
        nextTransferWalk
      );
      visited.delete(to);
      steps.pop();
    }
  })(origin, 0, 0, 0, 0, null, null, [], 0);

  const validRoutes = [...bySignature.values()].sort(compareRoutes);

  if (!validRoutes.length) {
    return {
      ok: false,
      status: stats.complete ? 'NO_ROUTE' : 'SEARCH_INCOMPLETE',
      best: null,
      topRoutes: [],
      backup: null,
      stats,
    };
  }

  const topRoutes = validRoutes.slice(0, topK);
  const best = topRoutes[0];
  const backup = pickBackupRoute(best, validRoutes);

  return {
    ok: true,
    status: stats.complete ? 'OK' : 'SEARCH_INCOMPLETE',
    best,
    topRoutes,
    backup,
    totalCandidates: validRoutes.length,
    stats,
  };
}

/**
 * Flood escape helper for victims: routes from `origin` to the best reachable safe destination(s).
 */
export function findFloodEscapeRoutes(graph, origin, safeDestinations, options = {}) {
  const profile = ROUTING_PROFILES.victim;
  return findBestRoutes(graph, origin, safeDestinations, {
    ...profile,
    ...options,
    config: {
      ...profile.config,
      ...(options.config || {}),
      boardWait: { ...profile.config.boardWait, ...(options.config?.boardWait || {}) },
      weights: { ...profile.config.weights, ...(options.config?.weights || {}) },
    },
  });
}

/**
 * Rescue dispatch helper for Rokkha: routes rescuer -> victim, and optionally victim -> safe shelter(s).
 */
export function findRescueRoutes(graph, rescuerOrigin, victimNode, safeDestinations = null, options = {}) {
  const profile = ROUTING_PROFILES.rescuer;
  const mergedOptions = {
    ...profile,
    ...options,
    config: {
      ...profile.config,
      ...(options.config || {}),
      boardWait: { ...profile.config.boardWait, ...(options.config?.boardWait || {}) },
      weights: { ...profile.config.weights, ...(options.config?.weights || {}) },
    },
  };

  const outbound = findBestRoutes(graph, rescuerOrigin, victimNode, mergedOptions);
  const evacuation = safeDestinations
    ? findBestRoutes(graph, victimNode, safeDestinations, mergedOptions)
    : null;

  const ok = outbound.ok && (!evacuation || evacuation.ok);
  const combinedMinutes =
    outbound.best && evacuation?.best
      ? outbound.best.totalMinutes + evacuation.best.totalMinutes
      : outbound.best?.totalMinutes ?? null;

  return {
    ok,
    outbound,
    evacuation,
    combinedMinutes,
  };
}

/**
 * Optional LRU cache wrapper (stores computed Top-K routes per (graph, origin, dest, options)).
 */
export function createRouteCache(maxEntries = 300) {
  const cache = new Map();
  return {
    clear() { cache.clear(); },
    size() { return cache.size; },
    find(graph, origin, dest, options = {}) {
      const key = `${getGraphId(graph)}:${stableSerialize([origin, dest, options])}`;
      if (cache.has(key)) {
        const hit = cache.get(key);
        cache.delete(key);
        cache.set(key, hit);
        return { ...hit, cached: true };
      }
      const res = findBestRoutes(graph, origin, dest, options);
      cache.set(key, res);
      if (cache.size > maxEntries) cache.delete(cache.keys().next().value);
      return res;
    },
  };
}
