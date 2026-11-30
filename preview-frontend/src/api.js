export const API_BASE = 'https://rokkha-backend.onrender.com/api/v1';

export const PAST_EVENTS = [
  { id: '2024-08-eastern', label: '18 Aug–4 Sep 2024', name: 'Flash flood, Eastern Bangladesh', targetDate: '2024-08-22' },
  { id: '2024-06-monsoon', label: '19 Jun–23 Jul 2024', name: 'Monsoon flood, Sylhet & Nationwide', targetDate: '2024-06-19' },
  { id: '2022-05-northeast', label: '25 May–21 Jun 2022', name: 'Flood, Sylhet & North-East', targetDate: '2022-05-25' },
  { id: '2020-07-monsoon', label: '9 Jul–8 Aug 2020', name: 'Monsoon flood, Nationwide', targetDate: '2020-07-09' },
  { id: '2017-08-monsoon', label: '12–22 Aug 2017', name: 'Monsoon flood, Central & Northern', targetDate: '2017-08-12' },
];

export const VERIFIED_CONTACTS = [
  { id: 'fire-102', name: 'Fire Service and Civil Defence', nameBn: 'ফায়ার সার্ভিস ও সিভিল ডিফেন্স', number: '102', desc: 'Fire and rescue emergencies (Dhaka control room).', emergency: true },
  { id: 'coast-16111', name: 'Bangladesh Coast Guard', nameBn: 'বাংলাদেশ কোস্ট গার্ড', number: '16111', desc: 'Coast, sea and waterway emergencies (24 hours).', emergency: true },
  { id: 'gov-333', name: 'Government Service Line 333', nameBn: 'সরকারি তথ্য ও সেবা ৩৩৩', number: '333', desc: 'Disaster help via DC / UNO and government services.', emergency: false },
  { id: 'dghs-16263', name: 'Shastho Batayon', nameBn: 'স্বাস্থ্য বাতায়ন', number: '16263', desc: '24-hour medical advice from DGHS.', emergency: false },
  { id: 'modmr-1090', name: 'Disaster Early Warning 1090', nameBn: 'দুর্যোগ আগাম বার্তা ১০৯০', number: '1090', desc: 'Toll-free recorded flood & river warnings (press 5).', emergency: false },
];

export async function fetchPredictions(targetDate) {
  const res = await fetch(`${API_BASE}/predictions?target_date=${targetDate}`);
  if (res.status === 404) return [];
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  const data = await res.json();
  return data.predictions || [];
}

export async function fetchNearestAssets(lng, lat, maxDistanceM = 25000, assetType = '') {
  const params = new URLSearchParams({
    lng: String(lng),
    lat: String(lat),
    max_distance_m: String(maxDistanceM),
  });
  if (assetType) params.set('asset_type', assetType);
  const res = await fetch(`${API_BASE}/assets/near?${params.toString()}`);
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  const data = await res.json();
  return (data.results || []).slice(0, 25);
}

export async function checkPointFlood(lng, lat) {
  const res = await fetch(`${API_BASE}/geospatial/flood/check`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ point: { type: 'Point', coordinates: [lng, lat] } }),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}
