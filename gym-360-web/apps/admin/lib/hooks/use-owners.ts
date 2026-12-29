import { useApiMutation, useInvalidateQueries, IDENTITY } from '@gym360/ui';

export interface CreateGymOwnerPayload {
  email: string;
  password: string;
  firstName: string;
  lastName: string;
  phone?: string;
  companyName: string;
  billingEmail: string;
  planTier?: 'Free' | 'Starter' | 'Pro' | 'Business';
  dashboardMode?: 'Unified' | 'PerGym' | 'Both';
}

export interface CreateGymOwnerResponse {
  userId: string;
  ownerId: string;
}

/** The owner's first gym opens by itself, a little after the owner: by then it is on the server's list. */
const FIRST_GYM_IS_OPEN = 20_000;

export function useCreateGymOwner() {
  const { invalidate } = useInvalidateQueries();
  return useApiMutation<CreateGymOwnerResponse, CreateGymOwnerPayload>(
    IDENTITY.ADMIN_OWNERS,
    'post',
    {
      onSuccess: () => {
        invalidate(['admin-users']);
        invalidate(['gyms']);
        setTimeout(() => invalidate(['gyms']), FIRST_GYM_IS_OPEN);
      },
    },
  );
}
