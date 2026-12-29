import { SessionProvider } from 'next-auth/react';
import { AppRouterContext } from 'next/dist/shared/lib/app-router-context.shared-runtime';
import { PathnameContext, PathParamsContext, SearchParamsContext } from 'next/dist/shared/lib/hooks-client-context.shared-runtime';
import { useNextFrom } from '../../../../test-support/page';
import { useSessionFrom } from '../../../../test-support/hooks';

useSessionFrom(SessionProvider);
useNextFrom({ router: AppRouterContext, pathname: PathnameContext, params: PathParamsContext, search: SearchParamsContext });

export * from '../../../../test-support/hooks';
