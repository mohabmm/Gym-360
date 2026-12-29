import type { Name, When } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';

/** What the gym tells everybody: the list and the window that writes one. */
export const announcementWords = words(
  {
    title: 'Announcements',
    description: 'Communicate with your gym community',
    create: 'Create Announcement',
    edit: 'Edit Announcement',
    empty: 'No announcements yet.',
    saveFailed: 'Could not save the announcement. Try again.',
    deleteFailed: 'Could not delete the announcement. Try again.',
    deleteTitle: 'Delete Announcement',
    deleteQuestion: (title: Name) => `Delete "${title}"? This cannot be undone.`,
    published: 'Published',
    draft: 'Draft',
    publish: 'Publish',
    unpublish: 'Unpublish',
    saveAndPublish: 'Save & Publish',
    saveDraft: 'Save as draft',
    expires: (date: When) => `Expires ${date}`,
    heading: 'Title',
    text: 'Text',
    audience: 'Target Audience',
    audiences: { all: 'All', members: 'Members Only', trainers: 'Trainers Only', staff: 'Staff Only' } as Record<string, string>,
  },
  {
    title: 'الإعلانات',
    description: 'قول لكل اللي في الجيم مرة واحدة',
    create: 'إعلان جديد',
    edit: 'تعديل الإعلان',
    empty: 'لسه مفيش إعلانات.',
    saveFailed: 'الإعلان ما اتحفظش. جرّب تاني.',
    deleteFailed: 'الإعلان ما اتمسحش. جرّب تاني.',
    deleteTitle: 'مسح الإعلان',
    deleteQuestion: (title: Name) => `نمسح «${title}»؟ مش هينفع يرجع.`,
    published: 'منشور',
    draft: 'لسه ما اتنشرش',
    publish: 'نشر',
    unpublish: 'شيله من عند الأعضاء',
    saveAndPublish: 'حفظ ونشر',
    saveDraft: 'حفظ من غير نشر',
    expires: (date: When) => `لحد ${date}`,
    heading: 'العنوان',
    text: 'الكلام',
    audience: 'يوصل لمين',
    audiences: { all: 'الكل', members: 'الأعضاء بس', trainers: 'المدربين بس', staff: 'الموظفين بس' } as Record<string, string>,
  },
);

export const useAnnouncementText = announcementWords.use;
