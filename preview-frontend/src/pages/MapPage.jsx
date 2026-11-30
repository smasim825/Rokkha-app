import { useEffect, useState } from 'react';
import { Search, Shield, Plus, Minus, Home, Crosshair } from 'lucide-react';
import { checkPointFlood } from '../api';

export function MapPage({ isBn, predictions }) {
  const [districts, setDistricts] = useState([]);
  const [search, setSearch] = useState('');
  const [selected, setSelected] = useState(null);
  const [pointResult, setPointResult] = useState(null);
  const [zoom, setZoom] = useState(1);

  useEffect(() => {
    fetch('/geo/districts.json')
      .then((r) => r.json())
      .then((fc) => {
        const list = (fc.features || []).map((f) => ({
          pcode: f.properties?.pcode || '',
          name: f.properties?.name || '',
          division: f.properties?.parent_name || 'Bangladesh',
          coords: f.geometry?.coordinates,
          type: f.geometry?.type,
        }));
        setDistricts(list);
      })
      .catch(() => {});
  }, []);

  const predMap = new Map(predictions.map((p) => [p.pcode, p]));

  const filtered = districts.filter(
    (d) =>
      !search ||
      d.name.toLowerCase().includes(search.toLowerCase()) ||
      d.division.toLowerCase().includes(search.toLowerCase()),
  );

  const inspectDistrict = async (d) => {
    setSelected(d);
    try {
      const res = await checkPointFlood(90.4125, 23.8103);
      setPointResult(res);
    } catch {
      setPointResult(null);
    }
  };

  return (
    <div className="relative h-full bg-[#F4F0E6] flex flex-col">
      {/* Top Search Bar */}
      <div className="p-3">
        <div className="h-11 bg-white rounded-[14px] border border-[#E0D8C8] px-3 flex items-center gap-2 shadow-xs">
          <Search className="w-4 h-4 text-[#4F5F53]" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={isBn ? 'জেলা বা স্থান খুঁজুন...' : 'Search a place or district'}
            className="flex-1 text-xs bg-transparent outline-none text-[#173D32]"
          />
        </div>
      </div>

      {/* District Risk Grid Preview */}
      <div className="flex-1 overflow-y-auto px-3 pb-24">
        <div
          className="grid grid-cols-2 gap-2 transition-transform origin-top"
          style={{ transform: `scale(${zoom})` }}
        >
          {filtered.map((d) => {
            const p = predMap.get(d.pcode);
            const lvl = p?.alert_level;
            const badgeColor =
              lvl === 'alert'
                ? 'bg-[#B3392D] text-white'
                : lvl === 'watch'
                ? 'bg-[#E9B949] text-[#173D32]'
                : lvl === 'none'
                ? 'bg-[#CFD9CC] text-[#173D32]'
                : 'bg-[#C9C5BA] text-[#173D32]';
            return (
              <button
                key={d.pcode}
                type="button"
                onClick={() => inspectDistrict(d)}
                className="bg-white rounded-xl border border-[#E0D8C8] p-2.5 text-left hover:border-[#247A5B] cursor-pointer"
              >
                <div className="text-xs font-extrabold text-[#173D32] truncate">{d.name}</div>
                <div className="text-[10px] text-[#4F5F53]">{d.division}</div>
                <span className={`mt-1.5 inline-block px-2 py-0.5 rounded text-[10px] font-bold ${badgeColor}`}>
                  {lvl === 'alert' ? 'Alert' : lvl === 'watch' ? 'Watch' : lvl === 'none' ? 'Low' : 'No data'}
                </span>
              </button>
            );
          })}
        </div>
      </div>

      {/* Circular Left Controls */}
      <div className="absolute left-3.5 bottom-6 flex flex-col gap-2">
        <button
          type="button"
          onClick={() => inspectDistrict({ name: 'GPS Location', pcode: 'GPS', division: 'Bangladesh' })}
          className="w-10 h-10 rounded-full bg-white shadow border border-[#E0D8C8] flex items-center justify-center text-[#173D32] cursor-pointer"
        >
          <Crosshair className="w-4 h-4" />
        </button>
        <button
          type="button"
          onClick={() => setZoom((z) => Math.min(1.15, +(z + 0.05).toFixed(2)))}
          className="w-10 h-10 rounded-full bg-white shadow border border-[#E0D8C8] flex items-center justify-center text-[#173D32] cursor-pointer"
        >
          <Plus className="w-4 h-4" />
        </button>
        <button
          type="button"
          onClick={() => setZoom((z) => Math.max(0.85, +(z - 0.05).toFixed(2)))}
          className="w-10 h-10 rounded-full bg-white shadow border border-[#E0D8C8] flex items-center justify-center text-[#173D32] cursor-pointer"
        >
          <Minus className="w-4 h-4" />
        </button>
        <button
          type="button"
          onClick={() => setZoom(1)}
          className="w-10 h-10 rounded-full bg-white shadow border border-[#E0D8C8] flex items-center justify-center text-[#173D32] cursor-pointer"
        >
          <Home className="w-4 h-4" />
        </button>
      </div>

      {/* Check my area pill */}
      <button
        type="button"
        onClick={() => inspectDistrict({ name: 'Dhaka (GPS Check)', pcode: 'BD3026', division: 'Dhaka' })}
        className="absolute right-3.5 bottom-6 h-10 px-4 rounded-full bg-[#247A5B] text-white text-xs font-bold shadow flex items-center gap-1.5 cursor-pointer"
      >
        <Shield className="w-4 h-4" />
        {isBn ? 'এলাকা যাচাই' : 'Check my area'}
      </button>

      {selected && (
        <div className="absolute inset-x-3 bottom-20 bg-white rounded-2xl border border-[#E0D8C8] p-3.5 shadow-lg">
          <div className="flex items-center justify-between">
            <div>
              <div className="font-extrabold text-sm text-[#173D32]">{selected.name}</div>
              <div className="text-[11px] text-[#4F5F53]">{selected.division}</div>
            </div>
            <button type="button" onClick={() => setSelected(null)} className="text-xs font-bold text-[#4F5F53] cursor-pointer">
              Close
            </button>
          </div>
          {pointResult?.cell && (
            <p className="mt-2 text-xs text-[#344B45]">
              90m cell: observed {pointResult.cell.times_observed}× · flooded {pointResult.cell.times_flooded}×
            </p>
          )}
        </div>
      )}
    </div>
  );
}
