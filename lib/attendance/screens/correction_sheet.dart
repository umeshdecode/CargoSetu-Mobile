import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';

/// Asks the manager to fix a day: the right punch in / out times and a reason.
/// Answers true when the request was sent.
Future<bool?> showCorrectionSheet(BuildContext context,
    {required AttendanceService api, required DateTime date, AttendanceDayInfo? day}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CorrectionSheet(api: api, date: date, day: day),
  );
}

class _CorrectionSheet extends StatefulWidget {
  final AttendanceService api;
  final DateTime date;
  final AttendanceDayInfo? day;
  const _CorrectionSheet({required this.api, required this.date, this.day});

  @override
  State<_CorrectionSheet> createState() => _CorrectionSheetState();
}

class _CorrectionSheetState extends State<_CorrectionSheet> {
  TimeOfDay? _in;
  TimeOfDay? _out;
  final _reason = TextEditingController();
  String? _reasonError;
  String? _timeError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final d = widget.day;
    if (d?.firstIn != null) _in = TimeOfDay.fromDateTime(d!.firstIn!);
    if (d?.lastOut != null && d?.missedOut != true) _out = TimeOfDay.fromDateTime(d!.lastOut!);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isIn) async {
    final t = await showTimePicker(
      context: context,
      initialTime: (isIn ? _in : _out) ?? (isIn ? const TimeOfDay(hour: 9, minute: 30) : const TimeOfDay(hour: 18, minute: 30)),
    );
    if (t != null) setState(() => isIn ? _in = t : _out = t);
  }

  Future<void> _send() async {
    setState(() {
      _timeError = _in == null && _out == null ? 'Enter the punch in or punch out time'.tr : null;
      _reasonError = _reason.text.trim().isEmpty ? 'Write the reason'.tr : null;
    });
    if (_timeError != null || _reasonError != null) return;
    setState(() => _busy = true);
    try {
      await widget.api.askCorrection(
        date: widget.date,
        inTime: _in == null ? null : hhmm(_in!),
        outTime: _out == null ? null : hhmm(_out!),
        reason: _reason.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ask for correction'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 2),
            Text(DateFormat('EEEE, d MMMM', Get.locale?.languageCode).format(widget.date),
                style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: AppTapField(
                  label: 'Punch in'.tr,
                  value: _in == null ? null : _in!.format(context),
                  icon: Icons.login_rounded,
                  onTap: () => _pick(true),
                  onClear: _in == null ? null : () => setState(() => _in = null),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTapField(
                  label: 'Punch out'.tr,
                  value: _out == null ? null : _out!.format(context),
                  icon: Icons.logout_rounded,
                  onTap: () => _pick(false),
                  onClear: _out == null ? null : () => setState(() => _out = null),
                ),
              ),
            ]),
            if (_timeError != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_timeError!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
              ),
            const SizedBox(height: 10),
            AppTextField(
              label: 'Reason'.tr,
              controller: _reason,
              required: true,
              maxLines: 2,
              hintText: 'For example: phone battery was dead'.tr,
              errorText: _reasonError,
            ),
            const SizedBox(height: 8),
            AppInfoNote('Your manager approves it. The old punches stay in the history.'.tr),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _busy ? null : _send,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Send for approval'.tr),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
