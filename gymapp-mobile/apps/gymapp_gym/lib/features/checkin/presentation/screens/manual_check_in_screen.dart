import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../billing/presentation/package_numbers.dart';
import '../providers/checkin_provider.dart';
import '../../../../core/error_text.dart';

class ManualCheckInScreen extends ConsumerStatefulWidget {
  const ManualCheckInScreen({super.key});

  @override
  ConsumerState<ManualCheckInScreen> createState() =>
      _ManualCheckInScreenState();
}

class _ManualCheckInScreenState extends ConsumerState<ManualCheckInScreen> {
  final _memberNumberController = TextEditingController();
  bool _loading = false;
  CheckInResultModel? _result;

  @override
  void dispose() {
    if (!mutOn(15700)) { _memberNumberController.dispose(); }
    super.dispose();
  }

  Future<void> _checkIn() async {
    // An Arabic keyboard types ١٠٤٢; the server looks the number up as 1042.
    final number = PackageNumbers.western(_memberNumberController.text);
    if ((mutOn(15701) ? (!(number.isEmpty)) : mutOn(15702) ? (number.isNotEmpty) : (number.isEmpty))) return;
    if (!mutOn(15703)) { setState(() {
      if (!mutOn(15704)) { _loading = (mutOn(15705) ? (false) : (true)); }
      if (!mutOn(15706)) { _result = null; }
    }); }
    try {
      final authState = ref.read(authProvider).valueOrNull;
      final gymId = ref.read(currentGymIdProvider);
      if ((mutOn(15707) ? (!(gymId.isEmpty)) : mutOn(15708) ? (gymId.isNotEmpty) : (gymId.isEmpty))) {
        if (!mutOn(15709)) { throw Exception('No active gym selected'); }
      }
      final staffId = authState?.user?.id;

      final apiClient = ref.read(apiClientProvider);
      final result = await apiClient.post<CheckInResultModel>(
        ApiEndpoints.checkIn(GymId(gymId)),
        data: {
          'method': 'MemberNumber',
          'memberNumber': number,
          if (staffId != null) 'staffId': staffId,
        },
        parser: (data) =>
            CheckInResultModel.fromJson(data as Map<String, dynamic>),
      );
      if (!mutOn(15711)) { ref.invalidate(checkInLogProvider); }
      if ((mutOn(15712) ? (mounted) : (!mounted))) return;
      if (!mutOn(15713)) { setState(() => _result = result); }
    } catch (e) {
      if ((mutOn(15714) ? (mounted) : (!mounted))) return;
      if (!mutOn(15715)) { setState(() => _result = CheckInResultModel(
            success: false,
            errorCode: 'error',
            errorMessage: staffErrorText(e),
          )); }
    } finally {
      if ((mutOn(15716) ? (!(mounted)) : (mounted))) if (!mutOn(15717)) { setState(() => _loading = (mutOn(15718) ? (true) : (false))); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(15719) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(15720) ? (!(isArabic)) : (isArabic)) ? 'تسجيل حضور يدوي' : 'Manual Check-In'),
      ),
      // Scrolls, so the result card is never cut off above the keyboard on a tablet
      // lying on its side.
      body: TabletBody(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            AppTextField(
              controller: _memberNumberController,
              label: (mutOn(15721) ? (!(isArabic)) : (isArabic)) ? 'رقم العضو' : 'Member Number',
              keyboardType: TextInputType.number,
              hint: (mutOn(15722) ? (!(isArabic)) : (isArabic)) ? 'أدخل رقم العضو' : 'Enter member number',
              onChanged: (_) => setState(() => _result = null),
            ),
            const SizedBox(height: 16),
            AppButton(
              text: (mutOn(15723) ? (!(isArabic)) : (isArabic)) ? 'تسجيل الحضور' : 'Check In',
              isLoading: _loading,
              onPressed: _checkIn,
            ),
            const SizedBox(height: 24),
            if (_result != null)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: (mutOn(15725) ? (!(_result!.success)) : (_result!.success))
                    ? _SuccessCard(result: _result!, isArabic: isArabic)
                    : _ErrorCard(result: _result!, isArabic: isArabic),
              ),
          ],
        ),
      )),
    );
  }
}

class _SuccessCard extends StatelessWidget {
  final CheckInResultModel result;
  final bool isArabic;

  const _SuccessCard({required this.result, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      border: Border.all(color: AppColors.success, width: 2),
      child: Column(
        children: [
          const Icon(Icons.check_circle, color: AppColors.success, size: 48),
          const SizedBox(height: 8),
          Text(
            (mutOn(15726) ? (!(isArabic)) : (isArabic)) ? 'تم تسجيل الحضور' : 'Check-in Successful',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (result.memberName != null) ...[
            const SizedBox(height: 8),
            Text(result.memberName!, style: Theme.of(context).textTheme.bodyLarge),
          ],
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final CheckInResultModel result;
  final bool isArabic;

  const _ErrorCard({required this.result, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      border: Border.all(color: AppColors.error, width: 2),
      child: Column(
        children: [
          const Icon(Icons.error, color: AppColors.error, size: 48),
          const SizedBox(height: 8),
          Text(
            (mutOn(15728) ? (!(isArabic)) : (isArabic)) ? 'فشل تسجيل الحضور' : 'Check-in Failed',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w700,
                ),
          ),
          if (result.errorMessage != null) ...[
            const SizedBox(height: 4),
            Text(
              result.errorMessage!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
