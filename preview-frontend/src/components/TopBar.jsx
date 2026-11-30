import { Globe, Settings } from 'lucide-react';

export function TopBar({ isBn, onToggleLang, onOpenSettings }) {
  return (
    <header className="h-[58px] bg-[#F4F0E6] px-3.5 flex items-center justify-between shrink-0">
      <img
        src="/images/logo.png"
        alt="Rokkha"
        className="h-9 w-auto object-contain"
      />
      <div className="flex items-center gap-2">
        <button
          type="button"
          onClick={onToggleLang}
          className="h-9 px-3 rounded-full bg-white border border-[#E0D8C8] shadow-xs flex items-center gap-1.5 text-xs font-extrabold text-[#173D32] hover:bg-[#EFE7D8] cursor-pointer"
        >
          <Globe className="w-4 h-4 text-[#247A5B]" />
          <span>{isBn ? 'EN / বাং' : 'বাং / EN'}</span>
        </button>
        <button
          type="button"
          onClick={onOpenSettings}
          title="Settings & Account"
          className="w-9 h-9 rounded-full bg-[#EAF3EE] border border-[#247A5B]/20 flex items-center justify-center text-[#1B6249] hover:bg-[#DCEBE5] cursor-pointer"
        >
          <Settings className="w-4 h-4" />
        </button>
      </div>
    </header>
  );
}
