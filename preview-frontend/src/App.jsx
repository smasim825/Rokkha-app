import { useEffect, useState } from 'react';
import { fetchPredictions } from './api';
import { TopBar } from './components/TopBar';
import { BottomNav } from './components/BottomNav';
import { SosModal } from './components/SosModal';
import { HomePage } from './pages/HomePage';
import { MapPage } from './pages/MapPage';
import { SheltersPage } from './pages/SheltersPage';
import { AccountPage } from './pages/AccountPage';

export default function App() {
  const [isBn, setIsBn] = useState(false);
  const [navIndex, setNavIndex] = useState(0);
  const [sosOpen, setSosOpen] = useState(false);
  const [targetDate, setTargetDate] = useState(() =>
    new Date(Date.now() + 6 * 3600 * 1000).toISOString().slice(0, 10),
  );
  const [predictions, setPredictions] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  const loadForecast = async (date = targetDate) => {
    setLoading(true);
    setError(null);
    try {
      const rows = await fetchPredictions(date);
      setPredictions(rows);
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadForecast(targetDate);
  }, [targetDate]);

  const alertCount = predictions.filter(
    (p) => p.alert_level === 'alert' || p.alert_level === 'watch',
  ).length;

  return (
    <div className="min-h-screen flex flex-col items-center justify-center p-4 bg-[#eae6dc]">
      {/* iPhone Preview Frame */}
      <div className="relative w-[412px] h-[852px] max-w-full rounded-[48px] border-[10px] border-[#1f2933] bg-[#F4F0E6] shadow-2xl overflow-hidden flex flex-col">
        {/* Top Dynamic Island */}
        <div className="h-7 bg-[#F4F0E6] flex items-center justify-center shrink-0">
          <div className="w-24 h-4 bg-[#1f2933] rounded-full" />
        </div>

        <TopBar
          isBn={isBn}
          onToggleLang={() => setIsBn((v) => !v)}
          onOpenSettings={() => setNavIndex(3)}
        />

        <main className="flex-1 overflow-y-auto no-scrollbar relative">
          {navIndex === 0 && (
            <HomePage
              isBn={isBn}
              targetDate={targetDate}
              onChangeDate={setTargetDate}
              predictions={predictions}
              loading={loading}
              error={error}
              onRetry={() => loadForecast(targetDate)}
              onGoMap={() => setNavIndex(1)}
              onGoShelters={() => setNavIndex(2)}
            />
          )}
          {navIndex === 1 && <MapPage isBn={isBn} predictions={predictions} />}
          {navIndex === 2 && <SheltersPage isBn={isBn} />}
          {navIndex === 3 && <AccountPage isBn={isBn} />}
        </main>

        <BottomNav
          activeIndex={navIndex}
          onSelect={setNavIndex}
          onSosTap={() => setSosOpen(true)}
          isBn={isBn}
          alertCount={alertCount}
        />

        <SosModal
          open={sosOpen}
          onClose={() => setSosOpen(false)}
          onGoShelters={() => setNavIndex(2)}
          isBn={isBn}
        />
      </div>
    </div>
  );
}
