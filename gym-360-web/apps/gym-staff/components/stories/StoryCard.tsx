'use client';

import type { ReactNode } from 'react';
import { type SuccessStory, useStoryPicture } from '@/lib/hooks/useStories';
import { type StoryText, useStoryText } from '@/lib/stories-text';

function Picture({ url, side }: { url: string; side: 'before' | 'after' }) {
  const t = useStoryText();
  const { src, isError } = useStoryPicture(url);
  return (
    <figure className="min-w-0 flex-1">
      <div className="flex aspect-[3/4] items-center justify-center overflow-hidden rounded-lg bg-muted text-center text-xs text-muted-foreground">
        {/* eslint-disable-next-line @next/next/no-img-element -- a local address of a picture already here */}
        {src ? <img src={src} alt={t[side]} className="h-full w-full object-cover" /> : isError && t.noPicture}
      </div>
      <figcaption className="mt-1 text-center text-xs text-muted-foreground">{t[side]}</figcaption>
    </figure>
  );
}

/** What changed between the two pictures, in one line. */
export function storyLine({ weeks, weightChangeKg, goal }: SuccessStory, t: StoryText) {
  const change = weightChangeKg ? (weightChangeKg < 0 ? t.lost : t.gained)(Math.abs(weightChangeKg)) : null;
  return [goal && t.goals[goal], t.weeks(weeks), change].filter(Boolean).join(' · ');
}

/** One story: both pictures, whose it is, and what can be answered to it. */
export function StoryCard({ story, children }: { story: SuccessStory; children: ReactNode }) {
  const t = useStoryText();
  return (
    <article className="rounded-xl border bg-card p-4 shadow-sm">
      <div className="flex gap-3">
        <Picture url={story.beforePhotoUrl} side="before" />
        <Picture url={story.afterPhotoUrl} side="after" />
      </div>
      <h3 className="mt-3 text-sm font-semibold" dir="auto">{story.displayName ?? t.hiddenName}</h3>
      <p className="text-xs text-muted-foreground">{storyLine(story, t)}</p>
      <div className="mt-4 flex flex-wrap gap-2">{children}</div>
    </article>
  );
}
