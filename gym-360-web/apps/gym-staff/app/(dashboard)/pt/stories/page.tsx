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

/** What the owner says to a story; hiding one is asked once more first. */
function useAnswers() {
  const t = useStoryText();
  const answer = useAnswerStory();
  const [question, setQuestion] = useState<Question | null>(null);
  const send = (id: string, what: StoryAnswer) =>
    answer.mutate({ id, answer: what }, {
      onSuccess: () => toast.success(wordsFor(t)[what].done),
      onError: (e) => toast.error(apiErrorMessage(e, t.failed)),
      onSettled: () => setQuestion(null),
    });
  return { send, question, ask: setQuestion, close: () => !answer.isPending && setQuestion(null), busy: answer.isPending };
}

type Answers = ReturnType<typeof useAnswers>;

function Shelves({ waiting, shown, answers: { send, ask, busy } }: { waiting: SuccessStory[]; shown: SuccessStory[]; answers: Answers }) {
  const t = useStoryText();
  return (
    <>
      <Shelf title={t.waiting} empty={t.noneWaiting} stories={waiting} buttons={({ id }) => (
        <>
          <button type="button" className={YES} disabled={busy} onClick={() => send(id, 'approve')}>{t.approve}</button>
          <button type="button" className={QUIET} disabled={busy} onClick={() => ask({ id, answer: 'reject' })}>{t.refuse}</button>
        </>
      )} />
      <Shelf title={t.shown} empty={t.noneShown} stories={shown} buttons={({ id }) => (
        <button type="button" className={QUIET} disabled={busy} onClick={() => ask({ id, answer: 'take-down' })}>{t.takeDown}</button>
      )} />
    </>
  );
}

function AskAgain({ answers: { question, close, send } }: { answers: Answers }) {
  const { title, description, confirmLabel } = wordsFor(useStoryText())[question?.answer ?? 'reject'];
  return (
    <ConfirmModal
      open={question !== null}
      title={title}
      description={description}
      confirmLabel={confirmLabel}
      variant="danger"
      onClose={close}
      onConfirm={() => question && send(question.id, question.answer)}
    />
  );
}

/** pt.success_stories — the owner or a manager says yes or no to each story, and takes one down later. */
export default function StoriesPage() {
  const t = useStoryText();
  const waiting = usePendingStories();
  const shown = useShownStories();
  const answers = useAnswers();
  const failed = waiting.isLoadingError || shown.isLoadingError;
  const state = failed ? t.loadError : '…';
  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.description} />
      {waiting.data && shown.data ? <Shelves waiting={waiting.data} shown={shown.data} answers={answers} /> : <PtState text={state} />}
      <AskAgain answers={answers} />
    </div>
  );
}
