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
    if (!mutOn(8594)) { _messageController.dispose(); }
    super.dispose();
  }

  Future<void> _send() async {
    final content = _messageController.text.trim();
    if ((mutOn(8595) ? (!(content.isEmpty)) : mutOn(8596) ? (content.isNotEmpty) : (content.isEmpty))) return;

    if (!mutOn(8597)) { setState(() => _isSending = (mutOn(8598) ? (false) : (true))); }
    try {
      final authState = ref.read(authProvider);
      final senderId = authState.user?.id;
      final gymId = ref.read(activeGymIdProvider);
      if ((mutOn(8599) ? (senderId == null && gymId == null) : (senderId == null || gymId == null))) {
        if (!mutOn(8602)) { throw Exception('No authenticated sender or active gym'); }
      }

      final roster = await ref.read(clientRosterProvider.future);
      final recipientIds = roster.map((c) => c.user.id).toList();
      if ((mutOn(8603) ? (!(recipientIds.isEmpty)) : mutOn(8604) ? (recipientIds.isNotEmpty) : (recipientIds.isEmpty))) {
        if (!mutOn(8605)) { throw Exception('No recipients available'); }
      }

      final apiClient = ref.read(apiClientProvider);
      if (!mutOn(8606)) { await apiClient.postVoid(
        ApiEndpoints.broadcast,
        data: {
          'gymId': gymId,
          'senderId': senderId,
          'content': content,
          'recipientIds': recipientIds,
        },
      ); }
      if (!mutOn(8607)) { setState(() => _sent = (mutOn(8608) ? (false) : (true))); }
    } catch (_) {
      if ((mutOn(8609) ? (!(mounted)) : (mounted))) {
        final isArabic = (mutOn(8610) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
        if (!mutOn(8611)) { ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((mutOn(8612) ? (!(isArabic)) : (isArabic))
                ? 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.'
                : 'Could not send the message. Please try again.'),
          ),
        ); }
      }
    } finally {
      if ((mutOn(8613) ? (!(mounted)) : (mounted))) if (!mutOn(8614)) { setState(() => _isSending = (mutOn(8615) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        (mutOn(8616) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8617) ? (!(isArabic)) : (isArabic)) ? 'رسالة جماعية' : 'Broadcast Message'),
      ),
      body: TabletBody(child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: (mutOn(8618) ? (!(_sent)) : (_sent))
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle,
                        color: AppColors.success, size: 72),
                    const SizedBox(height: 16),
                    Text(
                      (mutOn(8619) ? (!(isArabic)) : (isArabic)) ? 'تم إرسال الرسالة!' : 'Message sent!',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (mutOn(8620) ? (!(isArabic)) : (isArabic))
                          ? 'تم إرسال رسالتك لجميع عملائك'
                          : 'Your message was sent to all your clients',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.grey500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    AppButton.outlined(
                      text: (mutOn(8621) ? (!(isArabic)) : (isArabic)) ? 'إرسال رسالة أخرى' : 'Send another',
                      onPressed: () => setState(() {
                        if (!mutOn(8622)) { _sent = (mutOn(8623) ? (true) : (false)); }
                        if (!mutOn(8624)) { _messageController.clear(); }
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
                              (mutOn(8625) ? (!(isArabic)) : (isArabic))
                                  ? 'ستُرسل هذه الرسالة لجميع عملائك المسجلين'
                                  : 'This message will be sent to all your registered clients',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 220,
                      child: AppTextField(
                        label: (mutOn(8626) ? (!(isArabic)) : (isArabic)) ? 'الرسالة' : 'Message',
                        hint: (mutOn(8627) ? (!(isArabic)) : (isArabic))
                            ? 'اكتب رسالتك هنا...'
                            : 'Type your message here...',
                        controller: _messageController,
                        maxLines: 10,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      text: (mutOn(8628) ? (!(isArabic)) : (isArabic))
                          ? 'إرسال للجميع'
                          : 'Send to All Clients',
                      onPressed: (mutOn(8629) ? (!(_isSending)) : (_isSending)) ? null : _send,
                      isLoading: _isSending,
                    ),
                  ],
                ),
        ),
      )),
    );
  }
}
