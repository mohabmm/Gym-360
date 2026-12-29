import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/my_client_page.dart';

/// The coach's picture; a tap changes it. Clients see it on the coach's page.
class MyPhoto extends ConsumerStatefulWidget {
  const MyPhoto({super.key});

  @override
  ConsumerState<MyPhoto> createState() => _MyPhotoState();
}

class _MyPhotoState extends ConsumerState<MyPhoto> {
  bool _sending = false;

  Future<void> _change() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final messenger = ScaffoldMessenger.of(context);
    final app = ProviderScope.containerOf(context, listen: false);
    try {
      final photo = await app.read(profilePhotoPickerProvider)();
      if (photo == null || !mounted) return;
      setState(() => _sending = true);
      await saveMyPhoto(app, photo);
      messenger.showSnackBar(SnackBar(
        content: Text(isArabic ? 'صورتك اتحفظت، وعملاءك هيشوفوها' : 'Your photo is saved. Your clients can see it'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(failureText(e,
            isArabic: isArabic, ar: 'ماقدرناش نحفظ الصورة. جرّب تاني.', en: 'Could not save the photo. Try again.')),
      ));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final user = ref.watch(authProvider).user;
    return Column(
      children: [
        AvatarWidget(
          imageUrl: user?.photoUrl,
          name: user == null ? '' : '${user.firstName} ${user.lastName}',
          size: 96,
          onTap: _sending ? null : _change,
        ),
        TextButton.icon(
          onPressed: _sending ? null : _change,
          icon: _sending
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.photo_camera_outlined, size: 18),
          label: Text(user?.photoUrl == null
              ? (isArabic ? 'حط صورتك' : 'Add your photo')
              : (isArabic ? 'غيّر الصورة' : 'Change photo')),
        ),
      ],
    );
  }
}
