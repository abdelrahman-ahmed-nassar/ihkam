import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../data/observation_repository.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';

/// Opens a bottom sheet to add/remove [observation] from named Mutashabihat
/// groups or create a new group in one tap (with an automatic default name).
Future<bool> showMutashabihatLinkSheet({
  required BuildContext context,
  required MemorizationObservation observation,
  ObservationRepository? repository,
}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _MutashabihatLinkSheetContent(
      observation: observation,
      repository: repository ?? ObservationRepository.instance,
    ),
  );
  return changed ?? false;
}

String defaultMutashabihatGroupName(MemorizationObservation obs) {
  final note = obs.note?.trim();
  if (note != null && note.isNotEmpty) return note;
  return extractObservationArabicTitle(obs);
}

class _MutashabihatLinkSheetContent extends StatefulWidget {
  final MemorizationObservation observation;
  final ObservationRepository repository;

  const _MutashabihatLinkSheetContent({
    required this.observation,
    required this.repository,
  });

  @override
  State<_MutashabihatLinkSheetContent> createState() =>
      _MutashabihatLinkSheetContentState();
}

class _MutashabihatLinkSheetContentState
    extends State<_MutashabihatLinkSheetContent> {
  final TextEditingController _nameController = TextEditingController();
  List<PersonalMutashabihatGroup> _groups = const [];
  Set<int> _memberGroupIds = const {};
  bool _loading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final obsId = widget.observation.id;
    final groupsFuture = widget.repository.getAllMutashabihatGroups();
    final memberIdsFuture = obsId != null
        ? widget.repository.getGroupIdsForObservation(obsId)
        : Future.value(const <int>{});
    final groups = await groupsFuture;
    final memberIds = await memberIdsFuture;
    if (!mounted) return;
    setState(() {
      _groups = groups;
      _memberGroupIds = memberIds;
      _loading = false;
    });
  }

  Future<void> _createGroup() async {
    final obsId = widget.observation.id;
    if (obsId == null) return;
    final typed = _nameController.text.trim();
    final name = typed.isNotEmpty
        ? typed
        : defaultMutashabihatGroupName(widget.observation);
    _nameController.clear();
    await widget.repository.createMutashabihatGroup(
      name: name,
      initialObservationId: obsId,
    );
    _changed = true;
    await _load();
  }

  Future<void> _toggleGroup(PersonalMutashabihatGroup group) async {
    final obsId = widget.observation.id;
    if (obsId == null) return;
    if (_memberGroupIds.contains(group.id)) {
      await widget.repository.removeObservationFromGroup(group.id, obsId);
    } else {
      await widget.repository.addObservationToGroup(group.id, obsId);
    }
    _changed = true;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final defaultName = defaultMutashabihatGroupName(widget.observation);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.72;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: sheetHeight + bottomInset * 0.5,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  const SheetHandle(),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Text(
                          'مجموعات المتشابهات',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(Icons.close, color: palette.mutedInk),
                          onPressed: () => Navigator.of(context).pop(_changed),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            textDirection: TextDirection.rtl,
                            decoration: InputDecoration(
                              hintText: 'اسم المجموعة (اختياري: $defaultName)',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: palette.mutedInk,
                              ),
                              isDense: true,
                              filled: true,
                              fillColor: palette.cardBg,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    BorderSide(color: palette.borderSubtle),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    BorderSide(color: palette.borderSubtle),
                              ),
                            ),
                            onSubmitted: (_) => _createGroup(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accentGreen,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('جديدة'),
                          onPressed: _createGroup,
                        ),
                      ],
                    ),
                  ),
                  Divider(color: palette.borderSubtle, height: 1),
                  Expanded(
                    child: _loading
                        ? Center(
                            child: CircularProgressIndicator(
                              color: palette.accentGreen,
                            ),
                          )
                        : _groups.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    'لا توجد مجموعات بعد.\nاضغط «جديدة» لإنشاء مجموعة من هذا الموضع فوراً.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: palette.mutedInk,
                                      fontSize: 14,
                                      height: 1.6,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 20),
                                itemCount: _groups.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  final group = _groups[index];
                                  final isMember =
                                      _memberGroupIds.contains(group.id);
                                  final countLabel = convertToArabicNumber(
                                    '${group.observations.length}',
                                  );
                                  return Material(
                                    color: palette.cardBg,
                                    borderRadius: BorderRadius.circular(12),
                                    child: CheckboxListTile(
                                      value: isMember,
                                      activeColor: ObservationType
                                          .mutashabihat.swatchColor,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      title: Text(
                                        group.name,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: palette.ink,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '$countLabel مواضع',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.mutedInk,
                                        ),
                                      ),
                                      onChanged: (_) => _toggleGroup(group),
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
