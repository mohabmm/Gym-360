'use client';

import { useState, type ReactNode } from 'react';
import { toast } from 'sonner';
import { ConfirmModal, PageHeader } from '@gym360/ui';
import { PtState } from '@/components/pt/PtTable';
import { StoryCard } from '@/components/stories/StoryCard';
import { apiErrorMessage } from '@/lib/api-error';
import { type StoryAnswer, type SuccessStory, useAnswerStory, usePendingStories, useShownStories } from '@/lib/hooks/useStories';
import { type StoryText, useStoryText } from '@/lib/stories-text';

type Question = { id: string; answer: Exclude<StoryAnswer, 'approve'> };

/** Refusing and taking down hide somebody's story, so each is asked once more. */
const wordsFor = (t: StoryText) => ({
  reject: { title: t.refuseTitle, description: t.refuseBody, confirmLabel: t.refuse, done: t.refused },
  'take-down': { title: t.takeDownTitle, description: t.takeDownBody, confirmLabel: t.takeDown, done: t.takenDown },
  approve: { done: t.approved },
});

const QUIET = 'rounded-lg border px-3 py-1.5 text-sm font-medium hover:bg-muted disabled:opacity-50';
const YES = 'rounded-lg bg-emerald-600 px-3 py-1.5 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50';

function Shelf({ title, empty, stories, buttons }: {
  title: string;
  empty: string;
  stories: SuccessStory[];
  buttons: (story: SuccessStory) => ReactNode;
}) {
  return (
    <section className="space-y-3">
      <h2 className="text-lg font-semibold">{title}</h2>
      {stories.length === 0 && <PtState text={empty} />}
      <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
        {stories.map((story) => <StoryCard key={story.id} story={story}>{buttons(story)}</StoryCard>)}
      </div>
    </section>
  );
}

/** pt.success_stories — the owner or a manager says yes or no to each story, and takes one down later. */
export default function StoriesPage() {
  const t = useStoryText();
  const waiting = usePendingStories();
  const shown = useShownStories();
  const answer = useAnswerStory();
  const [question, setQuestion] = useState<Question | null>(null);
  const words = wordsFor(t);

  const send = (id: string, what: StoryAnswer) =>
    answer.mutate({ id, answer: what }, {
      onSuccess: () => toast.success(words[what].done),
      onError: (e) => toast.error(apiErrorMessage(e, t.failed)),
      onSettled: () => setQuestion(null),
    });

  const isLoading = waiting.isLoading || shown.isLoading;
  const isError = waiting.isLoadingError || shown.isLoadingError;
  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.description} />
      {isLoading && <PtState text="…" />}
      {isError && <PtState text={t.loadError} />}
      {!isLoading && !isError && (
        <>
          <Shelf title={t.waiting} empty={t.noneWaiting} stories={waiting.data ?? []} buttons={({ id }) => (
            <>
              <button type="button" className={YES} disabled={answer.isPending} onClick={() => send(id, 'approve')}>{t.approve}</button>
              <button type="button" className={QUIET} disabled={answer.isPending} onClick={() => setQuestion({ id, answer: 'reject' })}>{t.refuse}</button>
            </>
          )} />
          <Shelf title={t.shown} empty={t.noneShown} stories={shown.data ?? []} buttons={({ id }) => (
            <button type="button" className={QUIET} disabled={answer.isPending} onClick={() => setQuestion({ id, answer: 'take-down' })}>{t.takeDown}</button>
          )} />
        </>
      )}
      <ConfirmModal
        open={question !== null}
        title={words[question?.answer ?? 'reject'].title}
        description={words[question?.answer ?? 'reject'].description}
        confirmLabel={words[question?.answer ?? 'reject'].confirmLabel}
        variant="danger"
        onClose={() => !answer.isPending && setQuestion(null)}
        onConfirm={() => question && send(question.id, question.answer)}
      />
    </div>
  );
}
