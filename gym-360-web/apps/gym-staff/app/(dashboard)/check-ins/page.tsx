'use client';

import { useEffect, useState } from 'react';
import { useSession } from 'next-auth/react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { PageHeader, KpiCard, StatusBadge, formatTime } from '@gym360/ui';
import { AlertTriangle, DoorOpen, QrCode, Keyboard, User, Plus, Check } from 'lucide-react';
import { useCheckIns } from '@/lib/hooks/useCheckIns';
import { useMembers } from '@/lib/hooks/useMembers';
import apiClient from '@/lib/api-client';
import type { MemberCheckIn } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import type { CheckInPayload } from '@/lib/check-in';
import { ManualCheckIn } from '@/components/check-ins/ManualCheckIn';
import { NumpadModal } from '@/components/check-ins/NumpadModal';
import { QrScannerModal } from '@/components/check-ins/QrScannerModal';
import { useCheckInText } from '@/lib/check-in-text';

/** The API's own word. */
const MANUAL = 'Manual' as const;

const methodKey = (m?: string) => (m ?? '').toLowerCase();

/** Today's visits, newest first as the server sends them. */
function LiveLog({ checkIns, failed }: { checkIns: MemberCheckIn[]; failed: boolean }) {
  const t = useCheckInText();
  return (
    <div className="rounded-xl border bg-card shadow-sm overflow-hidden">
      <div className="p-4 border-b bg-muted/30">
        <h3 className="text-sm font-semibold flex items-center gap-2">
          <div className="h-2 w-2 rounded-full bg-emerald-500 animate-pulse" />
          {t.log}
        </h3>
      </div>
      <div className="divide-y">
        {checkIns.length === 0 ? (
          <div className="p-10 text-center text-sm text-muted-foreground">
            {failed ? t.notLoaded : t.none}
          </div>
        ) : (
          checkIns.map((checkIn) => (
            <div key={checkIn.id} className="flex items-center justify-between px-6 py-3 hover:bg-muted/50 transition-colors">
              <div className="flex items-center gap-3">
                <div className="h-9 w-9 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">
                  {(checkIn.memberName ?? '').split(' ').map((n) => n[0]).join('').slice(0, 2)}
                </div>
                <p className="text-sm font-medium">{checkIn.memberName}</p>
              </div>
              <div className="flex items-center gap-3">
                <StatusBadge
                  variant={methodKey(checkIn.method) === 'qr' ? 'info' : methodKey(checkIn.method) === 'membernumber' ? 'warning' : 'default'}
                  label={t.ways[methodKey(checkIn.method)] ?? ''}
                />
                <span className="text-sm text-muted-foreground">
                  {formatTime(new Date(checkIn.checkInTime).toTimeString().slice(0, 5))}
                </span>
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  );
}

type Flash = { text: string; ok: boolean };

function FlashMessage({ text, ok }: Flash) {
  const Icon = ok ? Check : AlertTriangle;
  const colors = ok ? 'border-emerald-200 bg-emerald-50 text-emerald-800' : 'border-red-200 bg-red-50 text-red-800';
  return (
    <div role={ok ? 'status' : 'alert'} className={`rounded-lg border px-4 py-2 text-sm font-medium flex items-center gap-2 ${colors}`}>
      <Icon className="h-4 w-4" /> {text}
    </div>
  );
}

/** Records a visit in this gym; answers why the server refused it, or null. */
function useRecordVisit(onDone: (text: string) => void) {
  const t = useCheckInText();
  const user = useSession().data?.user;
  const queryClient = useQueryClient();
  const { mutateAsync, isPending } = useMutation({
    mutationFn: (payload: CheckInPayload) => apiClient.post(`/gyms/${user?.gymId}/check-in`, { ...payload, staffId: user?.id }),
    onSuccess: () => void queryClient.invalidateQueries({ queryKey: ['check-ins', user?.gymId] }),
  });
  const record = async (payload: CheckInPayload, done: string): Promise<string | null> => {
    try {
      await mutateAsync(payload);
      onDone(done);
      return null;
    } catch (err) {
      return apiErrorMessage(err, t.failed);
    }
  };
  return { record, busy: isPending };
}

const SECONDARY = 'inline-flex items-center gap-2 rounded-lg border border-border px-3.5 py-2 text-sm font-medium hover:bg-muted transition-colors';

type Way = 'qr' | 'numpad' | 'manual' | null;

export default function CheckInsPage() {
  const t = useCheckInText();
  const { data: checkIns = [], isLoadingError: isError } = useCheckIns();
  const { data: members = [] } = useMembers();
  const [way, setWay] = useState<Way>(null);
  const [flash, setFlash] = useState<Flash | null>(null);
  const { record, busy } = useRecordVisit((text) => setFlash({ text, ok: true }));

  // API serializes CheckInMethod as "QR" | "MemberNumber" | t.manual.
  const countBy = (method: string) => checkIns.filter((c) => methodKey(c.method) === method).length.toString();
  const close = () => setWay(null);

  useEffect(() => {
    if (!flash) return;
    const timer = setTimeout(() => setFlash(null), flash.ok ? 3500 : 10_000);
    return () => clearTimeout(timer);
  }, [flash]);

  /** Records the visit and closes the window it came from; a refusal stays in that window. */
  const recordAndClose = async (payload: CheckInPayload, done: string) => {
    const refused = await record(payload, done);
    if (!refused) close();
    return refused;
  };
  const showProblem = (text: string) => setFlash({ text, ok: false });

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.description}
        actions={
          <div className="flex items-center gap-2">
            <button onClick={() => setWay('qr')} className={SECONDARY}>
              <QrCode className="h-4 w-4" /> {t.scan}
            </button>
            <button onClick={() => setWay('numpad')} className={SECONDARY}>
              <Keyboard className="h-4 w-4" /> {t.numpad}
            </button>
            <button
              onClick={() => setWay(way === 'manual' ? null : 'manual')}
              className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90"
            >
              <Plus className="h-4 w-4" /> {t.manual}
            </button>
          </div>
        }
      />

      {flash && <FlashMessage {...flash} />}

      <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
        <KpiCard value={checkIns.length.toString()} label={t.total} icon={<DoorOpen className="h-5 w-5" />} variant="success" />
        <KpiCard value={countBy('qr')} label={t.scans} icon={<QrCode className="h-5 w-5" />} variant="info" />
        <KpiCard value={countBy('membernumber')} label={t.numpad} icon={<Keyboard className="h-5 w-5" />} />
        <KpiCard value={countBy('manual')} label={t.manual} icon={<User className="h-5 w-5" />} />
      </div>

      {way === 'manual' && (
        <ManualCheckIn
          members={members}
          busy={busy}
          onProblem={showProblem}
          onCheckIn={async (member) => {
            const refused = await recordAndClose({ method: MANUAL, memberId: member.id }, t.byHand(member.name));
            if (refused) showProblem(refused);
          }}
        />
      )}

      <LiveLog checkIns={checkIns} failed={isError} />

      {way === 'qr' && (
        <QrScannerModal onClose={close} onCode={(code) => recordAndClose({ method: 'QR', qrToken: code }, t.byCode)} />
      )}
      {way === 'numpad' && (
        <NumpadModal busy={busy} onClose={close}
          onCheckIn={(number) => recordAndClose({ method: 'MemberNumber', memberNumber: number }, t.byNumber(number))} />
      )}
    </div>
  );
}
