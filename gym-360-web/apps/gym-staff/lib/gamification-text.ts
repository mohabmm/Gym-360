import { words } from '@gym360/ui/lib/words';

/** The points and rankings page: members, coaches, and what members wrote about them. */
export const gamificationWords = words(
  {
    title: 'Gamification',
    description: 'Leaderboards, rankings, and testimonials',
    tabs: { members: 'Member Leaderboard', coaches: 'Coach Rankings', testimonials: 'Testimonials' },
    saveFailed: 'Could not save that. Try again.',
    rejectTitle: 'Reject Testimonial',
    rejectBody: 'Reject this testimonial? It will be removed from the public feed.',
    reject: 'Reject',
    approve: 'Approve',
    rank: 'Rank',
    member: 'Member',
    attended: 'Sessions attended',
    noMembers: 'No leaderboard entries yet.',
    noCoaches: 'No coach rankings yet.',
    score: 'Score',
    rating: 'Rating',
    sessions: 'Sessions',
    reviews: 'Reviews',
    about: 'about',
    noTestimonials: 'No testimonials yet',
  },
  {
    title: 'النقاط والترتيب',
    description: 'ترتيب الأعضاء والمدربين، وآراء الأعضاء',
    tabs: { members: 'ترتيب الأعضاء', coaches: 'ترتيب المدربين', testimonials: 'آراء الأعضاء' },
    saveFailed: 'ما اتحفظش. جرّب تاني.',
    rejectTitle: 'رفض الرأي',
    rejectBody: 'نرفض الرأي ده؟ مش هيظهر للأعضاء.',
    reject: 'رفض',
    approve: 'موافقة',
    rank: 'الترتيب',
    member: 'العضو',
    attended: 'حصص اتحضرت',
    noMembers: 'لسه مفيش ترتيب.',
    noCoaches: 'لسه مفيش ترتيب للمدربين.',
    score: 'النقاط',
    rating: 'التقييم',
    sessions: 'الحصص',
    reviews: 'التقييمات',
    about: 'عن',
    noTestimonials: 'لسه مفيش آراء.',
  },
);

export type GamificationText = typeof gamificationWords.en;
export const useGamificationText = gamificationWords.use;
