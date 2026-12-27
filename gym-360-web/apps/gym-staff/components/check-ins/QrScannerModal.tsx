import { useEffect, useRef, useState } from 'react';
import { Modal } from '@gym360/ui';

const REGION_ID = 'check-in-qr-reader';

type OnCode = (code: string) => Promise<string | null>;

/** Starts the camera; answers how to turn it off again. */
async function startCamera(onCode: (code: string) => Promise<unknown>) {
  const { Html5Qrcode } = await import('html5-qrcode');
  const scanner = new Html5Qrcode(REGION_ID);
  const read = (code: string) => {
    scanner.pause(true);
    onCode(code).finally(() => {
      try { scanner.resume(); } catch { /* closed in the meantime */ }
    });
  };
  await scanner.start({ facingMode: 'environment' }, { fps: 10, qrbox: 240 }, read, () => { /* no code in this picture */ });
  return () => scanner.stop().then(() => scanner.clear()).catch(() => undefined);
}

/** The computer's camera, waiting for a member's code. `onCode` records the visit and answers why it was refused, or null. */
export function QrScannerModal({ onClose, onCode }: { onClose: () => void; onCode: OnCode }) {
  const [error, setError] = useState<string | null>(null);
  const latest = useRef(onCode);
  latest.current = onCode;

  useEffect(() => {
    // A camera that never started has nothing to stop: asking it to stop broke the whole page.
    const camera = startCamera(async (code) => setError(await latest.current(code.trim())));
    camera.catch((err: unknown) => setError(err instanceof Error ? err.message : `Camera unavailable. ${err}`));
    return () => {
      camera.then((stop) => stop()).catch(() => undefined);
    };
  }, []);

  return (
    <Modal open onClose={onClose} title="Scan Member QR" size="md">
      <div className="flex flex-col items-center justify-center py-2">
        <div id={REGION_ID} className="w-full max-w-sm rounded-xl overflow-hidden border border-border bg-black" />
        {error && (
          <p className="mt-3 text-sm text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2">{error}</p>
        )}
        <p className="mt-4 text-sm text-muted-foreground text-center">Hold the code in the member&apos;s app in front of the camera.</p>
      </div>
    </Modal>
  );
}
