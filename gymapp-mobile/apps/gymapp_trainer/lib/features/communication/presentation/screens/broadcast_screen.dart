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
    if (!mutOn(8337)) { _messageController.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    final content = _messageController.text.trim();
    // A second tap before the button is redrawn as busy must not send it to everyone twice.
    if ((mutOn(8338) ? (content.isEmpty && _isSending) : ((mutOn(8339) ? (content.isNotEmpty) : (content.isEmpty)) || _isSending))) return;

    if (!mutOn(8340)) { setState(() => _isSending = (mutOn(8341) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final senderId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(8342) ? (senderId == null && gymId == null) : (senderId == null || gymId == null))) {
        if (!mutOn(8345)) { throw Exception('No authenticated sender or active gym'); }
      }

      final roster = await ref.read(clientRosterProvider.future);
      final recipientIds = roster.map((c) => c.user.id).toList();
      if ((mutOn(8346) ? (!(recipientIds.isEmpty)) : mutOn(8347) ? (recipientIds.isNotEmpty) : (recipientIds.isEmpty))) {
        if (!mutOn(8348)) { _say(ar: 'لسه مفيش عملاء عندك تبعتلهم.', en: 'You have no clients to send this to yet.'); }
        return;
      }

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(8349)) { await apiClient.postVoid(
        ApiEndpoints.broadcast,
        data: {
          'gymId': gymId,
          'senderId': senderId,
          'content': content,
          'recipientIds': recipientIds,
        },
      ); }
      if ((mutOn(8350) ? (!(mounted)) : (mounted))) if (!mutOn(8351)) { setState(() => _sent = (mutOn(8352) ? (false) : (true))); }
    } catch (_) {
      if (!mutOn(8353)) { _say(
        ar: 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.',
        en: 'Could not send the message. Please try again.',
      ); }
    } finally {
      if ((mutOn(8354) ? (!(mounted)) : (mounted))) if (!mutOn(8355)) { setState(() => _isSending = (mutOn(8356) ? (true) : (false))); }
    }
  }

  void _say({required String ar, required String en}) {
    if ((mutOn(8357) ? (mounted) : (!mounted))) return;
    final isArabic = (mutOn(8358) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    if (!mutOn(8359)) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((mutOn(8360) ? (!(isArabic)) : (isArabic)) ? ar : en))); }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(8361) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8362) ? (!(isArabic)) : (isArabic)) ? 'رسالة جماعية' : 'Broadcast Message'),
      ),
      body: TabletBody(child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: (mutOn(8363) ? (!(_sent)) : (_sent))
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle,
                        color: AppColors.success, size: 72),
                    const SizedBox(height: 16),
                    Text(
                      (mutOn(8364) ? (!(isArabic)) : (isArabic)) ? 'تم إرسال الرسالة!' : 'Message sent!',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (mutOn(8365) ? (!(isArabic)) : (isArabic))
                          ? 'تم إرسال رسالتك لجميع عملائك'
                          : 'Your message was sent to all your clients',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.grey500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    AppButton.outlined(
                      text: (mutOn(8366) ? (!(isArabic)) : (isArabic)) ? 'إرسال رسالة أخرى' : 'Send another',
                      onPressed: () => setState(() {
                        if (!mutOn(8367)) { _sent = (mutOn(8368) ? (true) : (false)); }
                        if (!mutOn(8369)) { _messageController.clear(); }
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
                              (mutOn(8370) ? (!(isArabic)) : (isArabic))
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
                      label: (mutOn(8371) ? (!(isArabic)) : (isArabic)) ? 'الرسالة' : 'Message',
                      hint: (mutOn(8372) ? (!(isArabic)) : (isArabic))
                          ? 'اكتب رسالتك هنا...'
                          : 'Type your message here...',
                      controller: _messageController,
                      maxLines: 7,
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      text: (mutOn(8373) ? (!(isArabic)) : (isArabic))
                          ? 'إرسال للجميع'
                          : 'Send to All Clients',
                      onPressed: (mutOn(8374) ? (!(_isSending)) : (_isSending)) ? null : _send,
                      isLoading: _isSending,
                    ),
                  ],
                ),
        ),
      )),
    );
  }
}
