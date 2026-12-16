import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/staff_controller.dart';
import '../models/hr_models.dart';
import '../services/hr_service.dart';
import 'role_editor_screen.dart';

/// Company roles: what each role may do, and how many staff hold it.
/// New roles start blank or from a ready-made template.
class RolesScreen extends StatefulWidget {
  const RolesScreen({super.key});

  @override
  State<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends State<RolesScreen> {
  final HrService _hr = HrService();
  final SessionService _session = Get.find<SessionService>();
  List<RoleView> _roles = const [];
  bool _loading = true;
  String? _error;

  bool get _canCreate => _session.hasPermission('ROLE', 'CREATE');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final roles = await _hr.roles();
      roles.sort((a, b) {
        if (a.builtIn != b.builtIn) return a.builtIn ? -1 : 1;
        return a.roleName.toLowerCase().compareTo(b.roleName.toLowerCase());
      });
      if (mounted) setState(() => _roles = roles);
    } catch (e) {
      if (mounted) setState(() => _error = HrService.messageOf(e, fallback: 'Could not load roles'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changed() {
    _load();
    if (Get.isRegistered<StaffController>()) Get.find<StaffController>().loadLookups();
  }

  Future<void> _open(RoleView role) async {
    final changed = await Get.to(() => RoleEditorScreen(roleId: role.roleId));
    if (changed == true) _changed();
  }

  Future<void> _newRole() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _TemplateSheet(hr: _hr),
    );
    if (choice == null) return;
    if (choice == _TemplateSheet.blank) {
      final changed = await Get.to(() => const RoleEditorScreen());
      if (changed == true) _changed();
      return;
    }
    try {
      final role = await _hr.applyTemplate(choice);
      AppSnackbar.success('Role added. Check its permissions and save.'.tr);
      _changed();
      if (role.roleId != null) await _open(role);
    } catch (e) {
      AppSnackbar.error(HrService.messageOf(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text('Roles and permissions'.tr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
      ),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: _newRole,
              backgroundColor: AppColors.primaryBlue,
              icon: const Icon(Icons.add_moderator_outlined, color: Colors.white),
              label: Text(
                'New role'.tr,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading && _roles.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _roles.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Center(child: Text(_error!, textAlign: TextAlign.center)),
                  const SizedBox(height: 12),
                  Center(
                    child: OutlinedButton(onPressed: _load, child: Text('Try again'.tr)),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  Text(
                    'A role decides what staff can see and do. A staff member can have more than one role.'.tr,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  for (final r in _roles) _card(r),
                ],
              ),
      ),
    );
  }

  Widget _card(RoleView r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: CircleAvatar(
            backgroundColor: (r.builtIn ? const Color(0xFF7C3AED) : AppColors.primaryBlue).withValues(alpha: 0.1),
            child: Icon(
              r.builtIn ? Icons.shield_outlined : Icons.key_outlined,
              color: r.builtIn ? const Color(0xFF7C3AED) : AppColors.primaryBlue,
              size: 20,
            ),
          ),
          title: Text(r.roleName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          subtitle: Text(
            [
              if (r.builtIn)
                'All permissions'.tr
              else
                '@count permissions'.trParams({'count': '${r.permissions.length}'}),
              '@count staff'.trParams({'count': '${r.staffCount}'}),
            ].join('  ·  '),
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _open(r),
        ),
      ),
    );
  }
}

/// "Start blank" or one of the ready-made templates. Pops the template code, or [blank].
class _TemplateSheet extends StatefulWidget {
  static const blank = '__BLANK__';
  final HrService hr;
  const _TemplateSheet({required this.hr});

  @override
  State<_TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends State<_TemplateSheet> {
  List<RoleTemplate>? _templates;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.hr
        .templates()
        .then((t) {
          if (mounted) setState(() => _templates = t);
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = HrService.messageOf(e));
        });
  }

  @override
  Widget build(BuildContext context) {
    final templates = _templates;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Text('New role'.tr, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Start from a ready-made role and change it, or start blank.'.tr,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note_rounded, color: AppColors.primaryBlue),
              title: Text('Start blank'.tr, style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () => Navigator.of(context).pop(_TemplateSheet.blank),
            ),
            const Divider(height: 1),
            Flexible(
              child: templates == null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(child: _error != null ? Text(_error!) : const CircularProgressIndicator()),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final t in templates)
                          ListTile(
                            leading: const Icon(Icons.auto_awesome_outlined, color: Color(0xFF7C3AED)),
                            title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              [
                                if (t.description != null) t.description!,
                                '@count permissions'.trParams({'count': '${t.permissionCount}'}),
                              ].join('\n'),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            isThreeLine: t.description != null,
                            trailing: t.inUse
                                ? Text('Added'.tr, style: const TextStyle(fontSize: 12, color: Color(0xFF16A34A)))
                                : null,
                            onTap: () => Navigator.of(context).pop(t.code),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
