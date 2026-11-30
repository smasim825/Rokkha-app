import { Home, Map, Hospital, User } from 'lucide-react';

const TABS = [
  { id: 0, label: 'Home', labelBn: 'হোম', Icon: Home },
  { id: 1, label: 'Map', labelBn: 'মানচিত্র', Icon: Map },
  { id: 2, label: 'Shelters', labelBn: 'আশ্রয়', Icon: Hospital },
  { id: 3, label: 'Account', labelBn: 'অ্যাকাউন্ট', Icon: User },
];

export function BottomNav({ activeIndex, onSelect, onSosTap, isBn, alertCount }) {
  const slotIndex = activeIndex < 2 ? activeIndex : activeIndex + 1;

  return (
    <div className="relative h-[86px] shrink-0 select-none">
      {/* Curved Cradle Notched Bar */}
      <svg
        viewBox="0 0 390 74"
        preserveAspectRatio="none"
        className="absolute bottom-0 left-0 w-full h-[72px] pointer-events-none"
      >
        <path
          d="M0,24 Q0,0 24,0 L145,0 C162,0 166,38 195,38 C224,38 228,0 245,0 L366,0 Q390,0 390,24 L390,74 L0,74 Z"
          fill="#173D32"
        />
      </svg>

      {/* Sliding Active Pill */}
      <div
        className="absolute bottom-[28px] h-[34px] rounded-[18px] bg-white/15 transition-all duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] pointer-events-none"
        style={{
          width: '58px',
          left: `calc(${slotIndex * 20 + 10}% - 29px)`,
        }}
      />

      {/* Centered SOS Circle */}
      <button
        type="button"
        onClick={onSosTap}
        className="absolute left-1/2 -translate-x-1/2 top-0 w-[56px] h-[56px] rounded-full bg-[#B3392D] text-white font-black text-[15px] tracking-wider shadow-[0_0_14px_rgba(255,255,255,0.45),0_4px_12px_rgba(179,57,45,0.45)] flex items-center justify-center cursor-pointer hover:scale-105 transition-transform"
      >
        SOS
      </button>

      {/* 4 Tab Buttons */}
      <div className="absolute bottom-0 left-0 right-0 h-[68px] grid grid-cols-5 items-center pt-1">
        {TABS.slice(0, 2).map((tab) => (
          <TabButton
            key={tab.id}
            tab={tab}
            active={activeIndex === tab.id}
            isBn={isBn}
            badge={tab.id === 1 && alertCount > 0 ? alertCount : null}
            onClick={() => onSelect(tab.id)}
          />
        ))}
        <div />
        {TABS.slice(2).map((tab) => (
          <TabButton
            key={tab.id}
            tab={tab}
            active={activeIndex === tab.id}
            isBn={isBn}
            onClick={() => onSelect(tab.id)}
          />
        ))}
      </div>
    </div>
  );
}

function TabButton({ tab, active, isBn, badge, onClick }) {
  const Icon = tab.Icon;
  return (
    <button
      type="button"
      onClick={onClick}
      className="flex flex-col items-center justify-center gap-0.5 cursor-pointer"
    >
      <div className="relative">
        <Icon
          className={`w-[24px] h-[24px] ${active ? 'text-white' : 'text-[#DCEBE5]'}`}
          strokeWidth={active ? 2.4 : 1.8}
        />
        {badge && (
          <span className="absolute -top-1.5 -right-2 bg-[#B3392D] text-white text-[9px] font-extrabold px-1 rounded-full">
            {badge}
          </span>
        )}
      </div>
      <span
        className={`text-[10.5px] ${
          active ? 'font-bold text-white' : 'font-medium text-[#DCEBE5]'
        }`}
      >
        {isBn ? tab.labelBn : tab.label}
      </span>
    </button>
  );
}
