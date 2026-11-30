import { useState } from 'react';

export function AccountPage({ isBn }) {
  const [mode, setMode] = useState('login');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');

  return (
    <div className="p-4 bg-[#F4F0E6] min-h-full">
      <div className="bg-white rounded-2xl border border-[#E0D8C8] p-4 space-y-3">
        <div className="grid grid-cols-2 gap-1 bg-[#F4F0E6] p-1 rounded-xl">
          <button
            type="button"
            onClick={() => setMode('login')}
            className={`py-2 rounded-lg text-xs font-bold cursor-pointer ${
              mode === 'login' ? 'bg-[#263B32] text-white' : 'text-[#263B32]'
            }`}
          >
            {isBn ? 'সাইন ইন' : 'Sign In'}
          </button>
          <button
            type="button"
            onClick={() => setMode('register')}
            className={`py-2 rounded-lg text-xs font-bold cursor-pointer ${
              mode === 'register' ? 'bg-[#263B32] text-white' : 'text-[#263B32]'
            }`}
          >
            {isBn ? 'নিবন্ধন' : 'Register'}
          </button>
        </div>

        <input
          type="email"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          placeholder={isBn ? 'ইমেইল' : 'Email'}
          className="w-full h-11 px-3 rounded-xl border border-[#E0D8C8] text-xs outline-none"
        />
        <input
          type="password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          placeholder={isBn ? 'পাসওয়ার্ড' : 'Password'}
          className="w-full h-11 px-3 rounded-xl border border-[#E0D8C8] text-xs outline-none"
        />
        <button
          type="button"
          className="w-full h-11 rounded-xl bg-[#263B32] text-white text-xs font-extrabold cursor-pointer"
        >
          {mode === 'login' ? (isBn ? 'সাইন ইন করুন' : 'Sign In') : (isBn ? 'অ্যাকাউন্ট তৈরি করুন' : 'Create Account')}
        </button>
      </div>
    </div>
  );
}
