'use client';

import { useState } from 'react';
import { getSession, signIn } from 'next-auth/react';
import { useRouter } from 'next/navigation';
import Image from 'next/image';
import { Eye, EyeOff, Loader2 } from 'lucide-react';
import { firstPage } from '@gym360/ui/lib/new-password';
import { siteAwayWords, whyNoSignIn } from '@gym360/ui/lib/sign-in-here';
import { LocaleToggle, pageLocale } from '@gym360/ui';
import { signInReason } from '@/lib/sign-in-reason';
import { useLoginText } from '@/lib/login-text';

/** The password, with the eye that shows what is typed. */
function PasswordInput({ value, onChange }: { value: string; onChange: (typed: string) => void }) {
  const t = useLoginText();
  const [shown, setShown] = useState(false);
  return (
    <div className="relative">
      <input
        type={shown ? 'text' : 'password'}
        value={value}
        onChange={(e) => onChange(e.target.value)}
        required
        placeholder={t.passwordHint}
        aria-label={t.password}
        autoComplete="current-password"
        className="w-full h-11 px-4 pe-11 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30 focus:border-primary transition"
      />
      <button
        type="button"
        onClick={() => setShown(!shown)}
        aria-label={shown ? t.hide : t.show}
        className="absolute end-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground"
      >
        {shown ? <EyeOff size={18} /> : <Eye size={18} />}
      </button>
    </div>
  );
}

function SigningIn() {
  const { signingIn } = useLoginText();
  return (
    <>
      <Loader2 size={18} className="animate-spin" />
      {signingIn}
    </>
  );
}

export default function LoginPage() {
  const t = useLoginText();
  const router = useRouter();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);
    setError('');

    const away = await whyNoSignIn(pageLocale());
    if (away) {
      setLoading(false);
      setError(away);
      return;
    }

    const result = await signIn('credentials', { email, password, redirect: false });

    if (result?.error) {
      setLoading(false);
      setError((await siteAwayWords(result.error, pageLocale())) ?? signInReason(result.error, t, pageLocale()));
    } else {
      router.push(firstPage((await getSession())?.user, password));
      router.refresh();
    }
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-background p-4">
      <div className="absolute end-4 top-[calc(1rem+var(--net-line,0px))]"><LocaleToggle onAfterChange={() => router.refresh()} /></div>
      <div className="w-full max-w-md">
        {/* Logo */}
        <div className="flex flex-col items-center mb-8">
          <div className="flex h-16 w-16 sm:h-20 sm:w-20 items-center justify-center rounded-2xl bg-primary/10 mb-4 p-3">
            <Image
              src="/logo.svg"
              alt="Gym 360"
              width={64}
              height={64}
              priority
              className="h-full w-full object-contain"
            />
          </div>
          <h1 className="text-2xl font-heading font-bold">{t.title}</h1>
          <p className="text-sm text-muted-foreground mt-1">{t.subtitle}</p>
        </div>

        {/* Card */}
        <div className="rounded-2xl border border-border bg-card p-8 shadow-sm">
          <form onSubmit={handleSubmit} className="space-y-5">
            <div>
              <label className="block text-sm font-medium mb-1.5">{t.email}</label>
              <input
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                required
                dir="ltr"
                autoComplete="username"
                placeholder="you@firstgym.com"
                className="w-full h-11 px-4 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30 focus:border-primary transition"
              />
            </div>

            <div>
              <label className="block text-sm font-medium mb-1.5">{t.password}</label>
              <PasswordInput value={password} onChange={setPassword} />
            </div>

            {error && (
              <div className="rounded-xl bg-destructive/10 border border-destructive/20 px-4 py-3 text-sm text-destructive">
                {error}
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className="w-full h-11 flex items-center justify-center gap-2 rounded-xl bg-primary text-primary-foreground font-medium text-sm hover:bg-primary/90 transition-colors disabled:opacity-60"
            >
              {loading ? <SigningIn /> : t.signIn}
            </button>
          </form>
        </div>

        <p className="text-center text-xs text-muted-foreground mt-6">{t.onlyStaff}</p>
        <p className="text-center text-xs text-muted-foreground mt-2">{t.forgot}</p>
      </div>
    </div>
  );
}
