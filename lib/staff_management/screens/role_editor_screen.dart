import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dialog.dart';
import 'package:cargo_setu/widgets/app_form.dart';
import 'package:cargo_setu/widgets/app_snackbar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/hr_models.dart';
import '../services/hr_service.dart';

/// Create or edit a role: its name, its permissions and how far each one reaches
/// (own records, team, branch or whole company). Pops true when something changed.
class RoleEditorScreen extends StatefulWidget {
  /// Null creates a new role.
  final int? roleId;

  /// Tests pass a fake; the app uses the real API.
  final HrService? service;

  const RoleEditorScreen({super.key, this.roleId, this.service});

  @override
  State<RoleEditorScreen> createState() => _RoleEditorScreenState();
}

class _RoleEditorScreenState extends State<RoleEditorScreen> {
  late final HrService _hr = widget.service ?? HrService();
  final SessionService _session = Get.find<SessionService>();
  final _name = TextEditingController();
  final _description = TextEditingController();

  PermissionCatalog _catalog = const PermissionCatalog();
  RoleView? _role;

  /// Chosen permission id -> scope.
  final Map<int, String> _chosen = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _nameError;
  String _filter = '';

  bool get _isNew => widget.roleId == null;
  bool get _readOnly =>
      _role?.builtIn == true ||
      !(_isNew ? _session.hasPermission('ROLE', 'CREATE') : _session.hasPermission('ROLE', 'UPDATE'));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = await _hr.catalog();
      RoleView? role;
      if (!_isNew) role = await _hr.role(widget.roleId!);
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _role = role;
        if (role != null) {
          _name.text = role.roleName;
          _description.text = role.description ?? '';
          _chosen
            ..clear()
            ..addEntries(role.permissions.map((p) => MapEntry(p.id, role!.scopeOf(p.id))));
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = HrService.messageOf(e, fallback: 'Could not load this role'.tr));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(CatalogPermission p, bool on) {
    setState(() {
      if (on) {
        final allowed = AccessScopes.upTo(p.maxScope);
        _chosen[p.id] = allowed.last;
      } else {
        _chosen.remove(p.id);
      }
    });
  }

  void _toggleGroup(CatalogGroup g, bool on) {
    setState(() {
      for (final p in g.permissions.where((p) => p.grantable)) {
        if (on) {
          _chosen.putIfAbsent(p.id, () => AccessScopes.upTo(p.maxScope).last);
        } else {
          _chosen.remove(p.id);
        }
      }
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'Role name is required'.tr);
      return;
    }
    setState(() {
      _nameError = null;
      _saving = true;
    });
    try {
      await _hr.saveRole(
        roleId: widget.roleId,
        roleName: _name.text,
        description: _description.text,
        scopes: Map.of(_chosen),
      );
      AppSnackbar.success(_isNew ? 'Role created'.tr : 'Role saved'.tr);
      closeScreen(true);
    } catch (e) {
      AppSnackbar.error(HrService.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await AppDialog.showConfirm(
      context,
      title: 'Delete role'.tr,
      message: 'Delete the role @name? This cannot be undone.'.trParams({'name': _role?.roleName ?? ''}),
      positiveBtnText: 'Delete'.tr,
      negativeBtnText: 'Cancel'.tr,
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await _hr.deleteRole(widget.roleId!);
      AppSnackbar.success('Role deleted'.tr);
      closeScreen(true);
    } catch (e) {
      AppSnackbar.error(HrService.messageOf(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = !_isNew && _role != null && !_role!.builtIn && _session.hasPermission('ROLE', 'DELETE');
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          _isNew ? 'New role'.tr : (_role?.roleName ?? 'Role'.tr),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
        actions: [
          if (canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
              tooltip: 'Delete role'.tr,
              onPressed: _saving ? null : _delete,
            ),
        ],
      ),
      bottomNavigationBar: _loading || _readOnly
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          'Save role (@count permissions)'.trParams({'count': '${_chosen.length}'}),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: Text('Try again'.tr)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (_role?.builtIn == true) ...[
                  AppInfoNote(
                    'Company admins can do everything. This role cannot be changed.'.tr,
                    icon: Icons.shield_outlined,
                  ),
                  const SizedBox(height: 14),
                ] else if (_readOnly) ...[
                  AppInfoNote('You can only view this role.'.tr),
                  const SizedBox(height: 14),
                ],
                AppFormSection(
                  icon: Icons.key_outlined,
                  title: 'Role'.tr,
                  children: [
                    AppTextField(
                      label: 'Role name'.tr,
                      controller: _name,
                      required: true,
                      enabled: !_readOnly,
                      errorText: _nameError,
                      hintText: 'e.g. Site supervisor'.tr,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Description'.tr,
                      controller: _description,
                      optional: true,
                      enabled: !_readOnly,
                      maxLines: 2,
                    ),
                    if (_role != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        '@count staff have this role'.trParams({'count': '${_role!.staffCount}'}),
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
                if (_role?.builtIn != true) ...[
                  const SizedBox(height: 14),
                  _scopeHelp(),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: AppFormStyle.decoration(hint: 'Search permissions'.tr, icon: Icons.search_rounded),
                    onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 10),
                  for (final g in _catalog.groups) _group(g),
                ],
              ],
            ),
    );
  }

  Widget _scopeHelp() {
    final lines = [
      for (final s in _catalog.scopes) '${s.label}: ${s.description ?? ''}'.trim(),
    ].where((l) => l.isNotEmpty).join('\n');
    return AppInfoNote(
      lines.isEmpty ? 'Tick what this role may do, then choose how far it reaches.'.tr : lines,
      icon: Icons.lightbulb_outline_rounded,
    );
  }

  Widget _group(CatalogGroup g) {
    final perms = g.permissions
        .where(
          (p) => _filter.isEmpty || p.label.toLowerCase().contains(_filter) || p.code.toLowerCase().contains(_filter),
        )
        .toList();
    if (perms.isEmpty) return const SizedBox.shrink();
    final chosen = g.permissions.where((p) => _chosen.containsKey(p.id)).length;
    final grantable = g.permissions.where((p) => p.grantable).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('group-${g.code}'),
            initiallyExpanded: _filter.isNotEmpty || chosen > 0,
            title: Text(g.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            subtitle: Text(
              '@chosen of @total chosen'.trParams({'chosen': '$chosen', 'total': '${g.permissions.length}'}),
              style: TextStyle(fontSize: 12, color: chosen > 0 ? AppColors.primaryBlue : AppColors.textSecondary),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(4, 0, 12, 8),
            children: [
              if (!_readOnly && grantable > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _toggleGroup(g, chosen < grantable),
                    child: Text(chosen < grantable ? 'Select all'.tr : 'Clear'.tr),
                  ),
                ),
              for (final p in perms) _permission(p),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permission(CatalogPermission p) {
    final on = _chosen.containsKey(p.id);
    final enabled = !_readOnly && p.grantable;
    final scopes = AccessScopes.upTo(p.maxScope);
    final scope = _chosen[p.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          value: on,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          onChanged: enabled ? (v) => _toggle(p, v == true) : null,
          title: Text(
            p.label,
            style: TextStyle(fontSize: 13.5, color: enabled ? AppColors.textPrimary : AppColors.textHint),
          ),
          subtitle: !p.grantable && !_readOnly
              ? Text(
                  'You do not have this permission, so you cannot give it.'.tr,
                  style: const TextStyle(fontSize: 11.5),
                )
              : null,
        ),
        if (on && scopes.length > 1)
          Padding(
            padding: const EdgeInsets.only(left: 48, bottom: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in scopes)
                  ChoiceChip(
                    label: Text(_catalog.scopeLabel(s), style: const TextStyle(fontSize: 12)),
                    selected: scope == s,
                    visualDensity: VisualDensity.compact,
                    onSelected: enabled ? (_) => setState(() => _chosen[p.id] = s) : null,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
