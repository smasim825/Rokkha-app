# Optimal Route Finder (`routeFinder.js`) — Guide & Algorithm Reference

## 1. What Was Found in `IAIT_hackathon`

In [IAIT_hackathon](https://github.com/smasim825/IAIT_hackathon), the route-finding logic lives in two places:
- `server/engine/router.js` (with `server/engine/config.js` and `server/engine/cache.js`)
- `src/engine/router.js` (client-side engine)

Here is how the **"6"** limit and route storage work in the original codebase:
- **Max 6 Hops (`maxEdges: 6` / `maxHops: 6`)**: The search explores simple paths of at most **6 edges** between origin and destination.
- **Multiple Best Routes Returned & Cached**:
  - `src/engine/router.js` returns **3 primary routes** (`cheapest`, `fastest`, `balanced`) plus **3 backup routes** (6 routes total).
  - `server/engine/router.js` returns up to 4–5 labelled routes (`Cheapest`, `Fastest`, `Fewest transfers`, `Balanced`, `Preferred mode`) plus up to 3 `others` and 1 `backup`.
  - `server/engine/cache.js` stores computed results in an **LRU cache** (up to 300 entries) keyed by `(origin, dest, constraints, scenario)`.

In this portable folder, `routeFinder.js` extracts and generalizes that exact engine so it **finds the optimal route and stores/returns up to the top 6 (`topK: 6`) best routes** between any two nodes, with zero external dependencies.

---

## 2. How to Use This in Any Other App

### Step 1: Copy `routeFinder.js` into your project
Drop `routeFinder.js` into your Node.js backend, Express API, React/Vite frontend, or any ES module project.

### Step 2: Prepare your graph (`nodes` and `edges`)
```js
const graph = {
  nodes: [
    { id: 'A', name: 'Start' },
    { id: 'B', name: 'Middle' },
    { id: 'C', name: 'End' },
  ],
  edges: [
    {
      id: 'e1',
      from: 'A',
      to: 'B',
      line: 'Line-1',      // Optional: consecutive edges on the same line merge into 1 leg
      mode: 'bus',         // Optional: 'metro' | 'bus' | 'leguna' | 'rickshaw' | 'cng' | 'walk'
      km: 3.2,             // Optional
      minutes: 10,         // Required (> 0)
      fare: 15,            // Optional (defaults to 0)
      bidirectional: true, // Optional (defaults to true)
    },
    // ...more edges
  ],
};
```

### Step 3: Call `findBestRoutes` (or `createRouteCache`)
```js
import { findBestRoutes, createRouteCache } from './routeFinder.js';

// Direct call: returns { ok, best, topRoutes (up to 6), backup, stats }
const result = findBestRoutes(graph, 'A', 'C', {
  maxBudget: 100,
  maxTransfers: 2,
  disabledLines: ['Line-2'],
  blockedNodes: ['X'],
  rush: false,
});

console.log('Best route:', result.best);
console.log('Top 6 routes:', result.topRoutes);
console.log('Backup route:', result.backup);

// Optional: use LRU cache so repeated queries between the same 2 nodes are instant
const cache = createRouteCache(300);
const cachedResult = cache.find(graph, 'A', 'C');
```

### Step 4: Customize scoring weights or `topK`
Pass `config` inside `options`:
```js
findBestRoutes(graph, 'A', 'C', {
  config: {
    maxHops: 6,
    topK: 6,
    weights: { minutesWeight: 1, fareWeight: 0.4, transferWeight: 8 },
  },
});
```

---

## 3. How the Algorithm Works

1. **Adjacency List Construction (`buildAdjacency`)**
   Converts `nodes` and `edges` into a `Map<nodeId, Array<{ edge, to }>>`, skipping invalid edges (`minutes <= 0` or missing endpoints).

2. **Depth-Limited DFS over Simple Paths**
   Starts at `origin` and recursively explores neighbors up to `maxHops` (default `6`) edges deep:
   - Maintains a `visited` `Set` so no node is visited twice in the same path (prevents cycles).
   - Evaluates each edge on the fly (`evaluateEdge`): prunes disabled lines, blocked edges, blocked/avoided intermediate nodes, and mode filters, while applying rush-hour, rain, and delay multipliers.
   - Enforces a safety cap (`maxDfsNodes = 200,000`) so dense graphs never hang.

3. **Leg Merging & Cost Aggregation (`buildRouteOption`)**
   - Consecutive edges with the same `line` are merged into **one continuous leg**.
   - Boarding wait time (`boardWait[mode]`) and per-line delays are counted **once per leg**, not once per edge.
   - Transfer walk time (`transferWalkMinutes`) and `transfers` count are added only when switching between non-walk legs.

4. **Deduplication & Constraint Filtering**
   Each candidate is given a `signature` (`line:from>to|...`) to remove duplicates, then filtered against hard constraints (`maxTransfers`, `maxTravelTime`, `maxBudget`).

5. **Multi-Objective Scoring & Top-6 Selection**
   Each valid route is scored using a weighted linear combination:
   $$\text{score} = w_{\text{time}} \cdot T + w_{\text{fare}} \cdot F + w_{\text{transfer}} \cdot X$$
   Routes are sorted by `score` (tie-breaking by `totalMinutes`, `totalFare`, `signature`), and the best `topK` (`6`) routes are stored in `topRoutes`, with `topRoutes[0]` as `best`.

6. **Backup Route & LRU Cache**
   `pickBackupRoute` finds the highest-scoring alternative that shares **no transit lines** with `best` (or, if none exists, avoids `best`'s longest/most exposed leg). `createRouteCache` caches results in an LRU `Map`.

---

## 4. Time & Space Complexity

Let:
- $V$ = number of nodes
- $E$ = number of edges
- $b$ = average branching factor (outgoing edges per node)
- $d$ = `maxHops` (default $6$)
- $N_{\max}$ = `maxDfsNodes` safety cap ($200{,}000$)
- $P$ = number of valid paths found ($P \le N_{\max}$)

| Phase | Time Complexity | Space Complexity |
| :--- | :--- | :--- |
| **Build Adjacency List** | $O(V + E)$ | $O(V + E)$ |
| **Depth-Limited DFS** | $O(\min(b^d, N_{\max}))$ | $O(d)$ recursion stack + `visited` set |
| **Build & Filter Routes** | $O(P \cdot d)$ | $O(P \cdot d)$ |
| **Sort & Slice Top-6** | $O(P \log P)$ | $O(P)$ |
| **Pick Backup Route** | $O(P \cdot d)$ | $O(d)$ |
| **LRU Cache Hit** | $O(1)$ | $O(M \cdot K \cdot d)$ for $M$ cached queries ($K = 6$) |

### Why Depth-Limited DFS instead of Dijkstra?
- Standard Dijkstra runs in $O((V + E) \log V)$ for a **single** shortest path with purely additive edge weights.
- Transit routing has **non-additive rules**: boarding wait times apply once per line (not per edge), transfers depend on consecutive leg modes, and users need **multiple distinct alternatives (Top-6 + disjoint backup)**.
- Because $d = 6$ is small and transit networks are sparse ($b \approx 2\text{–}4$), $\min(b^d, N_{\max})$ explores only a few hundred to a few thousand states in practice (sub-millisecond), while `maxDfsNodes` guarantees a strict worst-case upper bound.
