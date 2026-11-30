import { Phone, Flame, Home, X } from 'lucide-react';

export function SosModal({ open, onClose, onGoShelters, isBn }) {
  if (!open) return null;
  return (
    <div className="absolute inset-0 z-50 bg-black/40 flex items-end">
      <div className="w-full bg-white rounded-t-[22px] p-5 space-y-3 animate-in slide-in-from-bottom">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-full bg-[#F8E9E5] flex items-center justify-center text-[#B3392D] font-black text-xs">
              SOS
            </div>
            <div>
              <h3 className="font-extrabold text-[#173D32] text-base">
                {isBn ? 'জরুরি এসওএস সাহায্য' : 'Emergency SOS Access'}
              </h3>
              <p className="text-xs text-[#4F5F53]">
                {isBn ? 'তাৎক্ষণিক উদ্ধার ও জরুরি সেবা কল করুন' : 'Direct national rescue & flood emergency lines'}
              </p>
            </div>
          </div>
          <button type="button" onClick={onClose} className="p-1 text-[#4F5F53] cursor-pointer">
            <X className="w-5 h-5" />
          </button>
        </div>

        <a
          href="tel:999"
          className="w-full h-12 rounded-xl bg-[#B3392D] text-white font-bold text-sm flex items-center justify-center gap-2"
        >
          <Phone className="w-4 h-4" />
          {isBn ? '৯৯৯ — জাতীয় জরুরি সেবা' : 'Call 999 — National Emergency'}
        </a>
        <a
          href="tel:102"
          className="w-full h-11 rounded-xl border border-[#E0D8C8] text-[#173D32] font-bold text-sm flex items-center justify-center gap-2"
        >
          <Flame className="w-4 h-4" />
          {isBn ? '১০২ — ফায়ার সার্ভিস ও উদ্ধার' : 'Call 102 — Fire & Rescue'}
        </a>
        <button
          type="button"
          onClick={() => {
            onClose();
            onGoShelters();
          }}
          className="w-full h-11 rounded-xl border border-[#E0D8C8] text-[#173D32] font-bold text-sm flex items-center justify-center gap-2 cursor-pointer"
        >
          <Home className="w-4 h-4" />
          {isBn ? 'নিকটস্থ নিরাপদ আশ্রয়কেন্দ্র খুঁজুন' : 'Find Nearest Safe Shelter'}
        </button>
      </div>
    </div>
  );
}
