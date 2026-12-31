'use client';

import { useState } from 'react';
import { getSession, signIn } from 'next-auth/react';
import { useRouter } from 'next/navigation';
import Image from 'next/image';
import { Loader2 } from 'lucide-react';
import { firstPage } from '@gym360/ui/lib/new-password';
import { siteAwayWords, whyNoSignIn } from '@gym360/ui/lib/sign-in-here';
import { pageLocale } from '@gym360/ui';
import { useAdminText } from '@/lib/admin-text';

export default function LoginPage() {
  const t = useAdminText();
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [isLoading, setIsLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setIsLoading(true);
    setError('');

    const away = await whyNoSignIn(pageLocale());
    if (away) {
      setIsLoading(false);
      setError(away);
      return;
    }

    const result = await signIn('credentials', { email, password, redirect: false });

    if (result?.error) {
      // next-auth's own word for a wrong password or someone who is no admin; anything else is a reason lib/auth.ts gives.
      setError((await siteAwayWords(result.error, pageLocale())) ?? (result.error === 'CredentialsSignin' ? t.wrong : result.error));
      setIsLoading(false);
      return;
    }

    router.push(firstPage((await getSession())?.user, password));
  };

  return (
    <div className="flex min-h-screen items-center justify-center bg-[#0F172A]">
      <div className="w-full max-w-md space-y-8 px-6">
        <div className="text-center">
          <div className="flex justify-center mb-4">
            <div className="flex h-16 w-16 sm:h-20 sm:w-20 items-center justify-center rounded-2xl bg-white p-3">
              <Image
                src="/logo.svg"
                alt="Gym 360"
                width={64}
                height={64}
                priority
                className="h-full w-full object-contain"
              />
            </div>
          </div>
          <h1 className="text-2xl font-bold text-white font-heading">{t.signInTitle}</h1>
          <p className="mt-2 text-sm text-slate-400">{t.signInHint}</p>
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          {error && (
            <div className="rounded-lg bg-red-500/10 border border-red-500/20 px-4 py-3 text-sm text-red-400">
              {error}
            </div>
          )}
          <div>
            <label className="block text-sm font-medium text-slate-300 mb-1.5">{t.email}</label>
            <input
              type="email"
              dir="ltr"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="admin@gym-360.com"
              required
              className="w-full h-10 rounded-lg border border-slate-600 bg-slate-800/50 px-3 text-sm text-white placeholder:text-slate-500 focus:border-emerald-500 focus:ring-1 focus:ring-emerald-500 outline-none"
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-slate-300 mb-1.5">{t.password}</label>
            <input
              type="password"
              dir="ltr"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder={t.typePassword}
              required
              className="w-full h-10 rounded-lg border border-slate-600 bg-slate-800/50 px-3 text-sm text-white placeholder:text-slate-500 focus:border-emerald-500 focus:ring-1 focus:ring-emerald-500 outline-none"
            />
          </div>
          <button
            type="submit"
            disabled={isLoading}
            className="w-full h-10 rounded-lg bg-emerald-600 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50 flex items-center justify-center gap-2"
          >
            {isLoading ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
            {isLoading ? t.signingIn : t.signIn}
          </button>
        </form>

        <p className="text-center text-xs text-slate-500">
          {t.adminsOnly}
        </p>
      </div>
    </div>
  );
}
