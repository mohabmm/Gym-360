import type { Count, Name } from '@gym360/ui/lib/said';
import { arabicCount } from '@gym360/ui/lib/utils';
import { words } from '@gym360/ui/lib/words';

/** The staff page: who works at the gym, and what each job opens. */
export const staffWords = words(
  {
    title: 'Staff',
    count: (n: Count, gym: Name) => `${n} staff member${n === 1 ? '' : 's'} at ${gym}`,
    add: 'Add Staff',
    addTitle: 'Add Staff Member',
    added: 'Staff member added',
    addFailed: 'Failed to add staff member. Please try again.',
    needsName: 'First name is required.',
    needsEmail: 'A valid email is required: they sign in with it.',
    loading: 'Loading staff…',
    empty: 'Nobody here yet.',
    name: 'Name',
    firstName: 'First Name',
    lastName: 'Last Name',
    role: 'Role',
    email: 'Email',
    phone: 'Phone',
    status: 'Status',
    password: 'Password',
    manager: 'Manager',
    receptionist: 'Receptionist',
    whoOpens: 'What each role opens',
    ownerOpens: ['Owner', 'Everything, and new passwords for all the staff.'],
    managerOpens: ['Manager', 'Everything the owner opens, and new passwords for reception.'],
    receptionOpens: ['Receptionist', 'Members, coaches\' list, packages and sales, trials, disputed sessions and package requests. Not the gym\'s income, the settings, or this page.'],
  },
  {
    title: 'الموظفين',
    count: (n: Count, gym: Name) => `${arabicCount(n, ['موظف واحد', 'موظفين اتنين', 'موظفين', 'موظف'])} في ${gym}`,
    add: 'إضافة موظف',
    addTitle: 'إضافة موظف',
    added: 'تمت إضافة الموظف',
    addFailed: 'الموظف ما اتضافش. جرّب تاني.',
    needsName: 'اكتب الاسم الأول.',
    needsEmail: 'اكتب بريد إلكتروني صحيح: ده اللي بيتسجل بيه الدخول.',
    loading: 'بنحمّل الموظفين…',
    empty: 'لسه مفيش حد هنا.',
    name: 'الاسم',
    firstName: 'الاسم الأول',
    lastName: 'اسم العيلة',
    role: 'الوظيفة',
    email: 'البريد الإلكتروني',
    phone: 'الموبايل',
    status: 'الحالة',
    password: 'كلمة المرور',
    manager: 'مدير',
    receptionist: 'استقبال',
    whoOpens: 'كل وظيفة بتفتح إيه',
    ownerOpens: ['المالك', 'كل حاجة، ويدّي كلمة مرور جديدة لأي موظف.'],
    managerOpens: ['المدير', 'كل اللي المالك بيفتحه، ويدّي كلمة مرور جديدة للاستقبال.'],
    receptionOpens: ['الاستقبال', 'الأعضاء وقايمة المدربين والباقات والبيع والتجارب والحصص المعترض عليها وطلبات الباقات. من غير دخل الجيم والإعدادات والصفحة دي.'],
  },
);

export type StaffText = typeof staffWords.en;
export const useStaffText = staffWords.use;
