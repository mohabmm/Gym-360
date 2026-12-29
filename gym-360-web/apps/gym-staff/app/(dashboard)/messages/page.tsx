'use client';

import { useEffect, useMemo, useState, useRef } from 'react';
import { useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { PageHeader } from '@gym360/ui';
import {
  useConversations,
  useMessages,
  useSendMessage,
  useMarkConversationRead,
  type ChatConversation,
} from '@/lib/hooks/useChat';
import { apiErrorMessage } from '@/lib/api-error';
import { useChatHub } from '@/lib/hooks/useChatHub';
import { ConversationList } from '@/components/messages/ConversationList';
import { MessageThread } from '@/components/messages/MessageThread';
import { useMessageText } from '@/lib/messages-text';

function useSelectedConversation(conversations: ChatConversation[]) {
  const [selectedId, setSelectedId] = useState<string | null>(null);

  // Default-select first conversation
  useEffect(() => {
    if (!selectedId && conversations.length > 0) setSelectedId(conversations[0].id);
  }, [conversations, selectedId]);

  const selected = useMemo<ChatConversation | undefined>(
    () => conversations.find((c) => c.id === selectedId),
    [conversations, selectedId],
  );
  return { selectedId, setSelectedId, selected };
}

/** One draft per conversation: what was typed to one person never ends up in another's box. */
function useDrafts(selectedId: string | null) {
  const [drafts, setDrafts] = useState<Record<string, string>>({});
  return {
    draft: (selectedId && drafts[selectedId]) || '',
    setDraft: (conversationId: string, text: string) => setDrafts((all) => ({ ...all, [conversationId]: text })),
  };
}

/** What is being typed to the open conversation, and sending it. */
function useReply(selectedId: string | null) {
  const t = useMessageText();
  const { draft, setDraft } = useDrafts(selectedId);
  const sendMutation = useSendMessage(selectedId);

  const send = async (e: React.FormEvent) => {
    e.preventDefault();
    const content = draft.trim();
    if (!content || !selectedId) return;
    setDraft(selectedId, '');
    try {
      await sendMutation.mutateAsync(content);
    } catch (err) {
      setDraft(selectedId, content); // restore on failure
      toast.error(apiErrorMessage(err, t.notSent));
    }
  };

  return { draft, setDraft, send, sending: sendMutation.isPending };
}

function useMarkReadWhenOpened(selectedId: string | null) {
  const markRead = useMarkConversationRead();
  useEffect(() => {
    if (selectedId) markRead.mutate(selectedId);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selectedId]);
}

function useMyUserId() {
  const { data: session } = useSession();
  return (session?.user as { id?: string } | undefined)?.id;
}

function NothingSelected() {
  const t = useMessageText();
  return <div className="flex-1 flex items-center justify-center text-sm text-muted-foreground">{t.pick}</div>;
}

function scrollToBottom(el: HTMLDivElement | null) {
  if (el) el.scrollTop = el.scrollHeight;
}

export default function MessagesPage() {
  const t = useMessageText();
  const myUserId = useMyUserId();

  const { data: conversations = [], isLoading: convLoading, isLoadingError: convError } = useConversations();
  const { selectedId, setSelectedId, selected } = useSelectedConversation(conversations);

  // Real-time hub: server pushes message_received / messages_read into React Query cache.
  useChatHub(selectedId);

  const { data: messages = [] } = useMessages(selectedId);
  const { draft, setDraft, send, sending } = useReply(selectedId);
  const scrollRef = useRef<HTMLDivElement>(null);

  useMarkReadWhenOpened(selectedId);

  // Auto-scroll to latest message
  useEffect(() => scrollToBottom(scrollRef.current), [messages.length, selectedId]);

  const otherParticipant = (c: ChatConversation) =>
    c.participants.find((p) => p.userId !== myUserId) ?? c.participants[0];

  return (
    <div className="space-y-4">
      <PageHeader
        title={t.title}
        description={t.description}
      />

      <div className="grid grid-cols-1 md:grid-cols-3 gap-4 h-[70vh]">
        {/* Conversations list */}
        <ConversationList
          conversations={conversations}
          loading={convLoading}
          error={convError}
          selectedId={selectedId}
          onSelect={setSelectedId}
          otherParticipant={otherParticipant}
        />

        {/* Thread */}
        <div className="md:col-span-2 border rounded-xl bg-card overflow-hidden flex flex-col">
          {!selected ? (
            <NothingSelected />
          ) : (
            <MessageThread
              other={otherParticipant(selected)}
              messages={messages}
              myUserId={myUserId}
              scrollRef={scrollRef}
              draft={draft}
              onDraftChange={(text) => setDraft(selected.id, text)}
              onSend={send}
              sending={sending}
            />
          )}
        </div>
      </div>
    </div>
  );
}
