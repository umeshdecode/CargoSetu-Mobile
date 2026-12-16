import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/attendance_models.dart';
import '../services/attendance_service.dart';
import '../services/punch_location.dart';
import '../widgets/attendance_widgets.dart';

/// Selfie and work-site rules, shifts and work sites.
class AttendanceSettingsScreen extends StatefulWidget {
  final AttendanceService? service;
  const AttendanceSettingsScreen({super.key, this.service});

  @override
  State<AttendanceSettingsScreen> createState() => _AttendanceSettingsScreenState();
}

class _AttendanceSettingsScreenState extends State<AttendanceSettingsScreen> {
  late final AttendanceService _api = widget.service ?? AttendanceService();
  AttendanceSetup? _s;
  bool _loading = true;
  String? _error;

  static const _autoCloseChoices = [60, 120, 240, 360, 480];

  @override
  void initState() {
    super.initState();
    OptionController.to.load(OptionLists.attendance);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _api.setup();
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _error = AttendanceService.messageOf(e, fallback: 'Could not load settings'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<AttendanceSetup> Function() call, String done) async {
    try {
      final s = await call();
      if (mounted) setState(() => _s = s);
      AppSnackbar.success(done);
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    }
  }

  Future<void> _editShift([ShiftInfo? shift]) async {
    final s = await showModalBottomSheet<AttendanceSetup>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ShiftSheet(api: _api, shift: shift),
    );
    if (s != null && mounted) setState(() => _s = s);
  }

  Future<void> _editSite([WorkSiteInfo? site]) async {
    final s = await showModalBottomSheet<AttendanceSetup>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SiteSheet(api: _api, site: site),
    );
    if (s != null && mounted) setState(() => _s = s);
  }

  Future<bool> _confirm(String title) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel'.tr)),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('Remove'.tr, style: const TextStyle(color: AppColors.error)),
              ),
            ],
          ),
        ) ==
        true;
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text('Attendance settings'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: _loading && s == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && s == null
              ? AttendanceEmpty(icon: Icons.cloud_off_outlined, text: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
                    AttendanceCard(
                      title: 'Punch rules'.tr,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: s!.selfieRequired,
                            onChanged: s.canEdit
                                ? (v) => _run(() => _api.saveSettings(selfieRequired: v), 'Attendance settings saved'.tr)
                                : null,
                            title: Text('Selfie with every punch'.tr),
                            subtitle: Text('Staff take a front-camera photo when they punch'.tr),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: s.geofenceOn,
                            onChanged: s.canEdit
                                ? (v) => _run(() => _api.saveSettings(geofenceOn: v), 'Attendance settings saved'.tr)
                                : null,
                            title: Text('Flag punches away from work sites'.tr),
                            subtitle: Text('Punches are never blocked, only marked for the manager'.tr),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Close forgotten punch-outs'.tr),
                            subtitle: Text('Hours after the shift ends'.tr),
                            trailing: DropdownButton<int>(
                              value: _autoCloseChoices.contains(s.autoCloseAfterMinutes) ? s.autoCloseAfterMinutes : null,
                              hint: Text(minutesText(s.autoCloseAfterMinutes)),
                              items: [
                                for (final m in _autoCloseChoices)
                                  DropdownMenuItem(value: m, child: Text('@h h'.trParams({'h': '${m ~/ 60}'}))),
                              ],
                              onChanged: s.canEdit
                                  ? (v) => v == null
                                      ? null
                                      : _run(() => _api.saveSettings(autoCloseAfterMinutes: v), 'Attendance settings saved'.tr)
                                  : null,
                            ),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 14),
                    AttendanceCard(
                      title: 'Shifts'.tr,
                      trailing: s.canEdit
                          ? TextButton.icon(onPressed: () => _editShift(), icon: const Icon(Icons.add, size: 18), label: Text('Add'.tr))
                          : null,
                      child: Column(children: [
                        for (final sh in s.shifts)
                          Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const CircleAvatar(
                                backgroundColor: AppColors.primaryBlueLight,
                                child: Icon(Icons.schedule, color: AppColors.primaryBlue),
                              ),
                              title: Row(children: [
                                Flexible(child: Text(sh.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                                if (sh.isDefault) ...[
                                  const SizedBox(width: 6),
                                  FlagChip('Default'.tr, color: AppColors.success, icon: Icons.check_circle_outline),
                                ],
                              ]),
                              subtitle: Text([
                                sh.hours,
                                if (sh.weekOffLabels.isNotEmpty) '${'Off'.tr}: ${sh.weekOffLabels.join(', ')}',
                              ].join('  ·  ')),
                              onTap: s.canEdit ? () => _editShift(sh) : null,
                              trailing: s.canEdit && !sh.isDefault
                                  ? IconButton(
                                      icon: const Icon(Icons.delete_outline, color: AppColors.error),
                                      onPressed: () async {
                                        if (await _confirm('Remove this shift? Its staff move to the default shift.'.tr)) {
                                          _run(() => _api.deleteShift(sh.shiftId!), 'Shift removed'.tr);
                                        }
                                      },
                                    )
                                  : null,
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 14),
                    AttendanceCard(
                      title: 'Work sites'.tr,
                      trailing: s.canEdit
                          ? TextButton.icon(onPressed: () => _editSite(), icon: const Icon(Icons.add, size: 18), label: Text('Add'.tr))
                          : null,
                      child: s.sites.isEmpty
                          ? Text('No work sites yet. Add your office or godown so punches made elsewhere are flagged.'.tr,
                              style: const TextStyle(color: AppColors.textSecondary))
                          : Column(children: [
                              for (final site in s.sites)
                                Material(
                                  type: MaterialType.transparency,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const CircleAvatar(
                                      backgroundColor: AppColors.accentOrangeLight,
                                      child: Icon(Icons.location_on_outlined, color: AppColors.accentOrange),
                                    ),
                                    title: Text(site.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text([
                                      if (site.address != null) site.address!,
                                      'Radius @m m'.trParams({'m': '${site.radiusM}'}),
                                    ].join('  ·  ')),
                                    onTap: s.canEdit ? () => _editSite(site) : () => openMap(site.latitude, site.longitude),
                                    trailing: s.canEdit
                                        ? IconButton(
                                            icon: const Icon(Icons.delete_outline, color: AppColors.error),
                                            onPressed: () async {
                                              if (await _confirm('Remove this work site?'.tr)) {
                                                _run(() => _api.deleteSite(site.siteId!), 'Work site removed'.tr);
                                              }
                                            },
                                          )
                                        : null,
                                  ),
                                ),
                            ]),
                    ),
                  ]),
                ),
    );
  }
}

class _ShiftSheet extends StatefulWidget {
  final AttendanceService api;
  final ShiftInfo? shift;
  const _ShiftSheet({required this.api, this.shift});

  @override
  State<_ShiftSheet> createState() => _ShiftSheetState();
}

class _ShiftSheetState extends State<_ShiftSheet> {
  late final _name = TextEditingController(text: widget.shift?.name ?? '');
  late final _grace = TextEditingController(text: '${widget.shift?.graceMinutes ?? 15}');
  late final _half = TextEditingController(text: _hours(widget.shift?.halfDayMinutes ?? 240));
  late final _full = TextEditingController(text: _hours(widget.shift?.fullDayMinutes ?? 480));
  TimeOfDay? _start;
  TimeOfDay? _end;
  late Set<String> _offs;
  late bool _default;
  String? _error;
  bool _busy = false;

  static String _hours(int minutes) => minutes % 60 == 0 ? '${minutes ~/ 60}' : (minutes / 60).toStringAsFixed(1);

  @override
  void initState() {
    super.initState();
    _start = timeOfDay(widget.shift?.startTime) ?? const TimeOfDay(hour: 9, minute: 30);
    _end = timeOfDay(widget.shift?.endTime) ?? const TimeOfDay(hour: 18, minute: 30);
    _offs = {...(widget.shift?.weekOffs ?? const ['SUN'])};
    _default = widget.shift?.isDefault ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _grace.dispose();
    _half.dispose();
    _full.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final t = await showTimePicker(context: context, initialTime: (start ? _start : _end)!);
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  Future<void> _save() async {
    final half = double.tryParse(_half.text.trim());
    final full = double.tryParse(_full.text.trim());
    final grace = int.tryParse(_grace.text.trim());
    String? err;
    if (_name.text.trim().isEmpty) {
      err = 'Enter the shift name'.tr;
    } else if (half == null || full == null || half >= full) {
      err = 'Half day hours must be less than full day hours'.tr;
    } else if (grace == null || grace < 0) {
      err = 'Grace time must be between 0 and 180 minutes'.tr;
    }
    setState(() => _error = err);
    if (err != null) return;
    setState(() => _busy = true);
    try {
      final s = await widget.api.saveShift(widget.shift?.shiftId, {
        'name': _name.text.trim(),
        'startTime': hhmm(_start!),
        'endTime': hhmm(_end!),
        'graceMinutes': grace,
        'halfDayMinutes': (half! * 60).round(),
        'fullDayMinutes': (full! * 60).round(),
        'weekOffs': _offs.toList(),
        'isDefault': _default,
      });
      AppSnackbar.success('Shift saved'.tr);
      if (mounted) Navigator.of(context).pop(s);
    } catch (e) {
      AppSnackbar.error(AttendanceService.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = OptionController.to.list(OptionLists.weekDay);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: SafeArea(
          top: false,
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 16, 18, 18), children: [
            Text(widget.shift == null ? 'Add shift'.tr : 'Edit shift'.tr,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 14),
            AppTextField(label: 'Shift name'.tr, controller: _name, required: true, hintText: 'For example: Morning shift'.tr),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: AppTapField(
                    label: 'Starts'.tr, value: _start!.format(context), icon: Icons.login_rounded, onTap: () => _pick(true)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppTapField(
                    label: 'Ends'.tr, value: _end!.format(context), icon: Icons.logout_rounded, onTap: () => _pick(false)),
              ),
            ]),
            if (_end != null && _start != null && (_end!.hour * 60 + _end!.minute) <= (_start!.hour * 60 + _start!.minute))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Night shift: ends the next day'.tr, style: const TextStyle(fontSize: 12, color: AppColors.primaryBlue)),
              ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: AppTextField(label: 'Grace (min)'.tr, controller: _grace, digitsOnly: true, keyboardType: TextInputType.number)),
              const SizedBox(width: 8),
              Expanded(child: AppTextField(label: 'Half day (h)'.tr, controller: _half, decimal: true, keyboardType: TextInputType.number)),
              const SizedBox(width: 8),
              Expanded(child: AppTextField(label: 'Full day (h)'.tr, controller: _full, decimal: true, keyboardType: TextInputType.number)),
            ]),
            const SizedBox(height: 12),
            Text('Week offs'.tr, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final d in days)
                FilterChip(
                  label: Text(d.label),
                  selected: _offs.contains(d.code),
                  onSelected: (v) => setState(() => v ? _offs.add(d.code) : _offs.remove(d.code)),
                ),
            ]),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _default,
                onChanged: widget.shift?.isDefault == true ? null : (v) => setState(() => _default = v),
                title: Text('Default shift'.tr),
                subtitle: Text('Staff without a shift use this one'.tr),
              ),
            ),
            if (_error != null) Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Save'.tr),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SiteSheet extends StatefulWidget {
  final AttendanceService api;
  final WorkSiteInfo? site;
  const _SiteSheet({required this.api, this.site});

  @override
  State<_SiteSheet> createState() => _SiteSheetState();
}

class _SiteSheetState extends State<_SiteSheet> {
  late final _name = TextEditingController(text: widget.site?.name ?? '');
  late final _address = TextEditingController(text: widget.site?.address ?? '');
  late final _radius = TextEditingController(text: '${widget.site?.radiusM ?? 200}');
  double? _lat;
  double? _lng;
  bool _locating = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lat = widget.site?.latitude;
    _lng = widget.site?.longitude;
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _here() async {
    setState(() => _locating = true);
    try {
      final p = await PunchLocation.current();
      setState(() {
        _lat = p.latitude;
        _lng = p.longitude;
        if (_address.text.trim().isEmpty && p.address != null) _address.text = p.address!;
      });
    } on PunchLocationException catch (e) {
      AppSnackbar.error(e.message);
    } catch (e) {
      AppSnackbar.error('Could not get your location'.tr);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    String? err;
    if (_name.text.trim().isEmpty) {
      err = 'Enter the site name'.tr;
    } else if (_lat == null || _lng == null) {
      err = 'Pick the site location'.tr;
    }
    setState(() => _error = err);
    if (err != null) return;
    setState(() => _busy = true);
    try {
      final s = await widget.api.saveSite(widget.site?.siteId, {
        'name': _name.text.trim(),
        'address': _address.text.trim(),
        'latitude': _lat,
        'longitude': _lng,
        'radiusM': int.tryParse(_radius.text.trim()) ?? 200,
      });
      AppSnackbar.success('Work site saved'.tr);
      if (mounted) Navigator.of(context).pop(s);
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
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.site == null ? 'Add work site'.tr : 'Edit work site'.tr,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 14),
            AppTextField(label: 'Site name'.tr, controller: _name, required: true, hintText: 'For example: Main godown'.tr),
            const SizedBox(height: 10),
            AppTextField(label: 'Address'.tr, controller: _address, optional: true, maxLines: 2),
            const SizedBox(height: 10),
            AppTextField(
              label: 'Radius (metres)'.tr,
              controller: _radius,
              digitsOnly: true,
              keyboardType: TextInputType.number,
              helperText: 'Punches farther than this are flagged'.tr,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _locating ? null : _here,
              icon: _locating
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
              label: Text(_lat == null ? 'Use my current location'.tr : 'Location set. Update to where I am now'.tr),
            ),
            if (_lat != null)
              TextButton.icon(
                onPressed: () => openMap(_lat!, _lng!),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: Text('${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'),
              ),
            if (_error != null) Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Save'.tr),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
