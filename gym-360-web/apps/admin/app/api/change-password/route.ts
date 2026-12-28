import { NextResponse, type NextRequest } from 'next/server';
import { getToken } from 'next-auth/jwt';
import { forwardPasswordChange, type ChangeRequest } from '@gym360/ui/lib/change-password-server';

/** Body: { currentPassword, newPassword }. See `forwardPasswordChange`. */
export async function POST(request: NextRequest) {
  const change = (await request.json().catch(() => ({}))) as ChangeRequest;
  const { status, code } = await forwardPasswordChange(await getToken({ req: request }), change);
  return NextResponse.json({ code }, { status });
}
