import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../clients/presentation/providers/client_providers.dart';

class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() =>
      _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  final _messageController = TextEditingController();
  bool _isSending = false;
  bool _sent = false;

  @override
  void dispose() {
    if (!mutOn(8404)) { _messageController.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    final content = _messageController.text.trim();
    // A second tap before the button is redrawn as busy must not send it to everyone twice.
    if ((mutOn(8405) ? (content.isEmpty && _isSending) : ((mutOn(8406) ? (content.isNotEmpty) : (content.isEmpty)) || _isSending))) return;

    if (!mutOn(8407)) { setState(() => _isSending = (mutOn(8408) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final senderId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(8409) ? (senderId == null && gymId == null) : (senderId == null || gymId == null))) {
        if (!mutOn(8412)) { throw Exception('No authenticated sender or active gym'); }
      }

      final roster = await ref.read(clientRosterProvider.future);
      final recipientIds = roster.map((c) => c.user.id).toList();
      if ((mutOn(8413) ? (!(recipientIds.isEmpty)) : mutOn(8414) ? (recipientIds.isNotEmpty) : (recipientIds.isEmpty))) {
        if (!mutOn(8415)) { _say(ar: 'لسه مفيش عملاء عندك تبعتلهم.', en: 'You have no clients to send this to yet.'); }
        return;
      }

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(8416)) { await apiClient.postVoid(
        ApiEndpoints.broadcast,
        data: {
          'gymId': gymId,
          'senderId': senderId,
          'content': content,
          'recipientIds': recipientIds,
        },
      ); }
      if ((mutOn(8417) ? (!(mounted)) : (mounted))) if (!mutOn(8418)) { setState(() => _sent = (mutOn(8419) ? (false) : (true))); }
    } catch (_) {
      if (!mutOn(8420)) { _say(
        ar: 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.',
        en: 'Could not send the message. Please try again.',
      ); }
    } finally {
      if ((mutOn(8421) ? (!(mounted)) : (mounted))) if (!mutOn(8422)) { setState(() => _isSending = (mutOn(8423) ? (true) : (false))); }
    }
  }

  void _say({required String ar, required String en}) {
    if ((mutOn(8424) ? (mounted) : (!mounted))) return;
    final isArabic = (mutOn(8425) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(8426)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((mutOn(8427) ? (!(isArabic)) : (isArabic)) ? ar : en))); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(8428) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8429) ? (!(isArabic)) : (isArabic)) ? 'رسالة جماعية' : 'Broadcast Message'),
      ),
      body: TabletBody(child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: (mutOn(8430) ? (!(_sent)) : (_sent))
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle,
                        color: AppColors.success, size: 72),
                    const SizedBox(height: 16),
                    Text(
                      (mutOn(8431) ? (!(isArabic)) : (isArabic)) ? 'تم إرسال الرسالة!' : 'Message sent!',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (mutOn(8432) ? (!(isArabic)) : (isArabic))
                          ? 'تم إرسال رسالتك لجميع عملائك'
                          : 'Your message was sent to all your clients',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.grey500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    AppButton.outlined(
                      text: (mutOn(8433) ? (!(isArabic)) : (isArabic)) ? 'إرسال رسالة أخرى' : 'Send another',
                      onPressed: () => setState(() {
                        if (!mutOn(8434)) { _sent = (mutOn(8435) ? (true) : (false)); }
                        if (!mutOn(8436)) { _messageController.clear(); }
                      }),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.info.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              color: AppColors.info, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (mutOn(8437) ? (!(isArabic)) : (isArabic))
                                  ? 'ستُرسل هذه الرسالة لجميع عملائك المسجلين'
                                  : 'This message will be sent to all your registered clients',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // No fixed height: ten lines did not fit in it and ran under the button.
                    AppTextField(
                      label: (mutOn(8438) ? (!(isArabic)) : (isArabic)) ? 'الرسالة' : 'Message',
                      hint: (mutOn(8439) ? (!(isArabic)) : (isArabic))
                          ? 'اكتب رسالتك هنا...'
                          : 'Type your message here...',
                      controller: _messageController,
                      maxLines: 7,
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      text: (mutOn(8440) ? (!(isArabic)) : (isArabic))
                          ? 'إرسال للجميع'
                          : 'Send to All Clients',
                      onPressed: (mutOn(8441) ? (!(_isSending)) : (_isSending)) ? null : _send,
                      isLoading: _isSending,
                    ),
                  ],
                ),
        ),
      )),
    );
  }
}
