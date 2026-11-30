import { useState } from 'react';
import {
  Map,
  Hospital,
  ChevronRight,
  ChevronLeft,
  Calendar,
  History,
  Phone,
  ShieldCheck,
  AlertCircle,
  LifeBuoy,
  ExternalLink,
} from 'lucide-react';
import { PAST_EVENTS } from '../api';

export function HomePage({
  isBn,
  targetDate,
  onChangeDate,
  predictions,
  loading,
  error,
  onRetry,
  onGoMap,
  onGoShelters,
}) {
  const [showEvents, setShowEvents] = useState(false);

  const onAlert = predictions.filter((p) => p.alert_level === 'alert').length;
  const onWatch = predictions.filter((p) => p.alert_level === 'watch').length;

  const shiftDate = (days) => {
    const d = new Date(`${targetDate}T00:00:00Z`);
    d.setUTCDate(d.getUTCDate() + days);
    onChangeDate(d.toISOString().slice(0, 10));
  };

  const formatDisplayDate = (iso) => {
    const dt = new Date(`${iso}T00:00:00Z`);
    return dt.toLocaleDateString('en-GB', {
      day: 'numeric',
      month: 'short',
      year: 'numeric',
      timeZone: 'UTC',
    });
  };

  const todayIso = new Date(Date.now() + 6 * 3600 * 1000).toISOString().slice(0, 10);
  const isToday = targetDate === todayIso;

  return (
    <div className="bg-[#F4F0E6] pb-6">
      {/* 1. Hero Section */}
      <div className="px-4 pt-3 pb-4 space-y-3.5">
        <div className="relative h-[220px] rounded-[18px] overflow-hidden border border-[#E0D8C8] bg-[#F4F0E6]">
          <img
            src="/images/hero.png"
            alt="Bangladesh 3D Flood Map"
            className="w-full h-full object-cover object-right"
          />
          <div className="absolute inset-0 p-3 flex items-center">
            <div className="w-[48%] space-y-2.5">
              <div className="inline-flex items-center gap-1.5 px-2 py-0.5 rounded-full bg-[#EAF3EE]/95 border border-[#247A5B]/25 text-[#1B6249] text-[8.5px] font-extrabold tracking-wide">
                <span className="w-1.5 h-1.5 rounded-full bg-[#247A5B]" />
                {isBn ? 'বন্যা পূর্বাভাস' : 'AI FLOOD FORECAST'}
              </div>
              <h1 className="text-[13.5px] leading-[1.18] font-extrabold text-[#173D32]">
                {isBn
                  ? "পানি বাড়ার আগেই আগাম প্রস্তুতি — বন্যা থেকে জানমাল সুরক্ষায় 'রক্ষা'।"
                  : 'Intelligent flood foresight to protect lives before waters rise.'}
              </h1>
              <button
                type="button"
                onClick={onGoShelters}
                className="p-[2px] rounded-[13px] border-[1.8px] border-[#247A5B] inline-block cursor-pointer"
              >
                <span className="px-3.5 py-2 rounded-[10px] bg-[#247A5B] text-white font-extrabold text-[12.5px] whitespace-nowrap inline-flex items-center gap-1.5">
                  <LifeBuoy className="w-4 h-4 shrink-0" />
                  {isBn ? 'সাহায্য চান' : 'Request help'}
                </span>
              </button>
            </div>
          </div>
        </div>

        {/* Two Action Pills */}
        <div className="grid grid-cols-2 gap-2.5">
          <button
            type="button"
            onClick={onGoMap}
            className="bg-[#173D32] text-white rounded-[18px] px-2.5 py-3 flex items-center gap-1.5 cursor-pointer"
          >
            <span className="w-7 h-7 rounded-lg bg-white/15 flex items-center justify-center shrink-0">
              <Map className="w-4 h-4" />
            </span>
            <span className="text-[12px] font-bold whitespace-nowrap flex-1 text-left">
              {isBn ? 'লাইভ মানচিত্র' : 'Explore Live Map'}
            </span>
            <ChevronRight className="w-4 h-4 text-white/70 shrink-0" />
          </button>

          <button
            type="button"
            onClick={onGoShelters}
            className="bg-white text-[#173D32] border border-[#E0D8C8] rounded-[18px] px-2.5 py-3 flex items-center gap-1.5 cursor-pointer"
          >
            <span className="w-7 h-7 rounded-lg bg-[#EAF3EE] flex items-center justify-center shrink-0">
              <Hospital className="w-4 h-4 text-[#173D32]" />
            </span>
            <span className="text-[12px] font-bold whitespace-nowrap flex-1 text-left">
              {isBn ? 'আশ্রয় ও সেবা' : 'Shelters & Aid'}
            </span>
            <ChevronRight className="w-4 h-4 text-[#4F5F53] shrink-0" />
          </button>
        </div>

        {/* Today's Nationwide Situation Card */}
        <div className="bg-white rounded-[20px] border border-[#E0D8C8] p-3.5 shadow-xs flex items-start gap-3">
          <div className="w-10 h-10 rounded-full bg-[#EAF3EE] flex items-center justify-center shrink-0">
            <Calendar className="w-5 h-5 text-[#173D32]" />
          </div>
          <div className="flex-1 min-w-0">
            <div className="flex items-center justify-between gap-2">
              <span className="text-[10px] font-extrabold tracking-wider text-[#4F5F53] uppercase">
                {isBn ? 'আজকের সার্বিক পরিস্থিতি' : "TODAY'S NATIONWIDE SITUATION"} · {formatDisplayDate(targetDate).toUpperCase()}
              </span>
              <span className={`w-2 h-2 rounded-full shrink-0 ${error ? 'bg-[#C69A50]' : 'bg-[#247A5B]'}`} />
            </div>
            <div className="mt-1.5 text-[12.5px]">
              {loading ? (
                <span className="text-[#4F5F53]">Loading live forecast…</span>
              ) : error ? (
                <div className="flex items-center justify-between">
                  <span className="text-[#85540F] font-bold">Forecast unavailable.</span>
                  <button type="button" onClick={onRetry} className="text-[#247A5B] font-bold cursor-pointer">
                    Retry
                  </button>
                </div>
              ) : predictions.length === 0 ? (
                <div className="flex items-start gap-1.5 text-[#85540F] font-semibold">
                  <AlertCircle className="w-4 h-4 text-[#E9B949] shrink-0 mt-0.5" />
                  <span>
                    {isBn
                      ? 'এই তারিখের জন্য কোনো পূর্বাভাস নেই। নিচের তারিখ বার থেকে অতীতের বন্যা দেখুন।'
                      : 'No forecast issued for this date. Use the date bar below to inspect past floods.'}
                  </span>
                </div>
              ) : (
                <div className="flex flex-wrap items-center gap-3">
                  <span className="inline-flex items-center gap-1.5 font-bold text-[#173D32]">
                    <span className="w-2.5 h-2.5 rounded-[3px] bg-[#B3392D]" />
                    {onAlert} {isBn ? 'জেলায় সতর্কতা' : 'Alert'}
                  </span>
                  <span className="inline-flex items-center gap-1.5 font-bold text-[#173D32]">
                    <span className="w-2.5 h-2.5 rounded-[3px] bg-[#E9B949]" />
                    {onWatch} {isBn ? 'নজরদারি' : 'Watch'}
                  </span>
                  <button type="button" onClick={onGoMap} className="ml-auto font-extrabold text-[#247A5B] cursor-pointer">
                    {isBn ? 'মানচিত্রে দেখুন →' : 'View on Map →'}
                  </button>
                </div>
              )}
            </div>
          </div>
        </div>

        {/* Date Stepper Bar */}
        <div className="bg-white rounded-[20px] border border-[#E0D8C8] px-2.5 py-2 flex items-center gap-1 shadow-xs">
          <button type="button" onClick={() => shiftDate(-1)} className="p-1.5 text-[#263B32] cursor-pointer">
            <ChevronLeft className="w-4 h-4" />
          </button>
          <div className="flex-1 flex items-center justify-center gap-1.5 text-[13px] font-bold text-[#263B32]">
            <Calendar className="w-3.5 h-3.5" />
            <span>{formatDisplayDate(targetDate)}</span>
            {isToday && (
              <span className="px-2 py-0.5 rounded-xl bg-[#EAF3EE] text-[#173D32] text-[11px] font-bold">
                {isBn ? 'আজ' : 'Today'}
              </span>
            )}
          </div>
          <button type="button" onClick={() => shiftDate(1)} className="p-1.5 text-[#263B32] cursor-pointer">
            <ChevronRight className="w-4 h-4" />
          </button>
          <button
            type="button"
            onClick={() => setShowEvents((v) => !v)}
            className="px-2.5 py-1.5 rounded-[14px] bg-[#EAF3EE] text-[#173D32] text-xs font-bold inline-flex items-center gap-1 cursor-pointer"
          >
            <History className="w-3.5 h-3.5" />
            {isBn ? 'অতীত' : 'Events'}
          </button>
        </div>

        {showEvents && (
          <div className="bg-white rounded-2xl border border-[#E0D8C8] divide-y divide-[#E0D8C8] overflow-hidden">
            {PAST_EVENTS.map((ev) => (
              <button
                key={ev.id}
                type="button"
                onClick={() => {
                  onChangeDate(ev.targetDate);
                  setShowEvents(false);
                }}
                className="w-full px-3.5 py-2.5 text-left hover:bg-[#F4F0E6] flex items-center justify-between cursor-pointer"
              >
                <div>
                  <div className="text-xs font-bold text-[#173D32]">{ev.name}</div>
                  <div className="text-[11px] text-[#4F5F53]">{ev.label}</div>
                </div>
                <ChevronRight className="w-4 h-4 text-[#4F5F53]" />
              </button>
            ))}
          </div>
        )}
      </div>

      {/* 2. Immediate Emergency Access */}
      <div className="bg-[#EFE7D8] border-t border-[#E0D8C8] px-4 py-4">
        <div className="bg-white rounded-[20px] border border-[#E0D8C8] p-4 space-y-3">
          <div className="flex items-center gap-1.5 text-[10.5px] font-extrabold tracking-wider text-[#1B6249] uppercase">
            <ShieldCheck className="w-4 h-4 text-[#247A5B]" />
            {isBn ? 'জরুরি সরকারি হটলাইন ও সেবা' : 'IMMEDIATE EMERGENCY ACCESS'}
          </div>
          <h2 className="text-[17px] font-extrabold text-[#173D32]">
            {isBn ? 'জরুরি বিপদে সাহায্য দরকার?' : 'In Immediate Flood Distress?'}
          </h2>
          <div className="flex flex-wrap gap-2">
            {[
              ['999', isBn ? 'জাতীয় জরুরি সেবা' : 'National Emergency'],
              ['1090', isBn ? 'আগাম বার্তা' : 'Early Warning'],
              ['333', isBn ? 'সরকারি তথ্য' : 'Citizen Info'],
            ].map(([num, label]) => (
              <a
                key={num}
                href={`tel:${num}`}
                className="px-3 py-2 rounded-[20px] bg-[#EAF3EE] border border-[#E0D8C8] inline-flex items-center gap-1.5 text-xs font-extrabold text-[#173D32]"
              >
                <Phone className="w-3.5 h-3.5" />
                <span>{num}</span>
                <span className="font-normal text-[#4F5F53]">({label})</span>
              </a>
            ))}
          </div>
          <div className="pt-2.5 border-t border-[#E0D8C8] flex items-center justify-between text-xs">
            <a
              href="https://www.ffwc.gov.bd/"
              target="_blank"
              rel="noreferrer"
              className="font-bold text-[#263B32] inline-flex items-center gap-1"
            >
              Official: FFWC (ffwc.gov.bd)
              <ExternalLink className="w-3 h-3" />
            </a>
            <button
              type="button"
              onClick={onGoShelters}
              className="font-extrabold text-[#247A5B] cursor-pointer"
            >
              {isBn ? 'সব নম্বর দেখুন' : 'All Helplines →'}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
