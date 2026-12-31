'use client';

import { useSyncExternalStore } from 'react';
import { pageNet } from '../lib/net-page';

/** Whether Gym 360 can be reached now, and if not, why. */
export const useNetStatus = () => useSyncExternalStore(pageNet.subscribe, pageNet.now, () => 'online' as const);
