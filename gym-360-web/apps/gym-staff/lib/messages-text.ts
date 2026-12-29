import type { Count } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';

/** The chat with members and coaches. */
export const messageWords = words(
  {
    title: 'Messages',
    description: 'Real-time conversations with members and trainers',
    notSent: 'The message was not sent. Try again.',
    pick: 'Select a conversation',
    conversations: (n: Count) => `Conversations (${n})`,
    loading: 'Loading...',
    loadFailed: 'Failed to load conversations.',
    empty: 'No conversations yet.',
    unknown: 'Unknown',
    nothingYet: '(no messages yet)',
    sayHello: 'No messages yet — say hello.',
    write: 'Type a message...',
    sending: 'Sending...',
    send: 'Send',
  },
  {
    title: 'الرسائل',
    description: 'كلامك مع الأعضاء والمدربين',
    notSent: 'الرسالة ما اتبعتتش. جرّب تاني.',
    pick: 'اختار محادثة',
    conversations: (n: Count) => `المحادثات (${n})`,
    loading: 'لحظة…',
    loadFailed: 'ما قدرناش نحمّل المحادثات.',
    empty: 'لسه مفيش محادثات.',
    unknown: 'من غير اسم',
    nothingYet: '(لسه مفيش رسايل)',
    sayHello: 'لسه مفيش رسايل. ابدأ بالسلام.',
    write: 'اكتب رسالة…',
    sending: 'بتتبعت…',
    send: 'إرسال',
  },
);

export const useMessageText = messageWords.use;
