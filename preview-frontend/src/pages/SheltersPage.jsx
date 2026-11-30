import { useEffect, useState } from 'react';
import { Phone, MapPin } from 'lucide-react';
import { fetchNearestAssets, VERIFIED_CONTACTS } from '../api';

export function SheltersPage({ isBn }) {
  const [tab, setTab] = useState('shelters');
  const [type, setType] = useState('');
  const [radius, setRadius] = useState(25);
  const [assets, setAssets] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  const load = async (nextType = type, nextRadius = radius) => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetchNearestAssets(90.4125, 23.8103, nextRadius * 1000, nextType);
      setAssets(res);
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  return (
    <div className="bg-[#F4F0E6] min-h-full flex flex-col">
      <div className="bg-white border-b border-[#E0D8C8] grid grid-cols-2">
        <button
          type="button"
          onClick={() => setTab('shelters')}
          className={`py-3 text-xs font-extrabold border-b-2 cursor-pointer ${
            tab === 'shelters' ? 'border-[#263B32] text-[#263B32]' : 'border-transparent text-[#4F5F53]'
          }`}
        >
          {isBn ? 'নিকটস্থ আশ্রয়কেন্দ্র' : 'Nearest Shelters'}
        </button>
        <button
          type="button"
          onClick={() => setTab('contacts')}
          className={`py-3 text-xs font-extrabold border-b-2 cursor-pointer ${
            tab === 'contacts' ? 'border-[#263B32] text-[#263B32]' : 'border-transparent text-[#4F5F53]'
          }`}
        >
          {isBn ? 'জরুরি হেল্পলাইন' : 'Emergency Contacts'}
        </button>
      </div>

      {tab === 'shelters' ? (
        <div className="p-3.5 space-y-3 pb-24">
          <div className="bg-white rounded-2xl border border-[#E0D8C8] p-3 space-y-2.5">
            <div className="flex items-center justify-between text-xs font-bold text-[#173D32]">
              <span>Origin: Dhaka</span>
              <select
                value={radius}
                onChange={(e) => {
                  const r = Number(e.target.value);
                  setRadius(r);
                  load(type, r);
                }}
                className="border border-[#E0D8C8] rounded-lg px-2 py-1 text-xs"
              >
                {[5, 10, 25, 50].map((km) => (
                  <option key={km} value={km}>{km} km</option>
                ))}
              </select>
            </div>
            <div className="flex gap-1.5 overflow-x-auto">
              {[
                ['', 'All'],
                ['flood_shelter', 'Shelter'],
                ['hospital', 'Hospital'],
                ['clinic', 'Clinic'],
                ['school', 'School'],
              ].map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  onClick={() => {
                    setType(id);
                    load(id, radius);
                  }}
                  className={`px-3 py-1.5 rounded-lg text-xs font-bold shrink-0 cursor-pointer ${
                    type === id
                      ? 'bg-[#263B32] text-white'
                      : 'bg-white border border-[#E0D8C8] text-[#263B32]'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
          </div>

          {loading ? (
            <p className="text-center text-xs text-[#4F5F53] py-6">Loading shelters…</p>
          ) : error ? (
            <div className="bg-[#F8E9E5] rounded-2xl p-4 text-center space-y-2">
              <p className="text-xs text-[#A63D32] font-bold">{error}</p>
              <button
                type="button"
                onClick={() => load()}
                className="px-4 py-1.5 rounded-lg bg-[#263B32] text-white text-xs font-bold cursor-pointer"
              >
                Retry
              </button>
            </div>
          ) : (
            assets.map((item) => (
              <div key={item.asset.id} className="bg-white rounded-2xl border border-[#E0D8C8] p-3 flex items-center gap-3">
                <div className="w-9 h-9 rounded-full bg-[#EAF3EE] flex items-center justify-center shrink-0">
                  <MapPin className="w-4 h-4 text-[#263B32]" />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="text-xs font-extrabold text-[#173D32] truncate">{item.asset.name}</div>
                  <div className="text-[11px] text-[#4F5F53]">
                    {item.asset.asset_type.replace('_', ' ')} · {item.distance_kilometers.toFixed(1)} km
                  </div>
                </div>
              </div>
            ))
          )}
        </div>
      ) : (
        <div className="p-3.5 space-y-2.5 pb-24">
          {VERIFIED_CONTACTS.map((c) => (
            <div key={c.id} className="bg-white rounded-2xl border border-[#E0D8C8] p-3.5 space-y-2">
              <div className="font-extrabold text-sm text-[#173D32]">{isBn ? c.nameBn : c.name}</div>
              <p className="text-xs text-[#4F5F53]">{c.desc}</p>
              <a
                href={`tel:${c.number}`}
                className={`w-full h-10 rounded-xl text-white font-bold text-sm flex items-center justify-center gap-2 ${
                  c.emergency ? 'bg-[#B3392D]' : 'bg-[#247A5B]'
                }`}
              >
                <Phone className="w-4 h-4" />
                {c.number}
              </a>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
