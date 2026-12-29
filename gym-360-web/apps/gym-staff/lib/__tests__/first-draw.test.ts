import { createElement } from 'react';
import { renderToString } from 'react-dom/server';
import { test, expect } from '@playwright/test';
import { Providers } from '../../app/providers';
import { wordsOn } from '../../../../test-support/page';
import { siteText } from '../site-text';
import './support';

// WA-6: the server wrote "Loading…" on every Arabic page and the browser expected the Arabic word, so React threw the page away and began again.
for (const locale of ['ar', 'en'] as const) {
  test(`what the server draws first is in the page's own language (${locale})`, () => {
    // As on the server: there is no page yet to read the language from.
    expect(typeof document).toBe('undefined');
    const drawn = wordsOn(renderToString(createElement(Providers as never, { locale } as never)));
    // The message box's own name for screen readers is not ours to translate.
    expect(drawn.filter((words) => !words.startsWith('Notifications'))).toEqual([siteText(locale).loading]);
  });
}
