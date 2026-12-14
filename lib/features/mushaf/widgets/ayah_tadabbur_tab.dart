import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/tadabbur_repository.dart';

/// Tab content for viewing, editing, and deleting a per-ayah Tadabbur
/// reflection note.
class AyahTadabburTab extends StatefulWidget {
  final int surah;
  final int verse;
  final TadabburRepository? repository;

  const AyahTadabburTab({
    super.key,
    required this.surah,
    required this.verse,
    this.repository,
  });

  @override
  State<AyahTadabburTab> createState() => _AyahTadabburTabState();
}

class _AyahTadabburTabState extends State<AyahTadabburTab> {
  late final TadabburRepository _repository;
  final TextEditingController _controller = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _hasSavedNote = false;
  bool _savedFeedback = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? TadabburRepository.instance;
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final existing = await _repository.getForAyah(widget.surah, widget.verse);
    if (!mounted) return;
    if (existing != null) {
      _controller.text = existing.note;
    }
    setState(() {
      _hasSavedNote = existing != null;
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _savedFeedback = false;
    });

    final saved = await _repository.saveForAyah(
      surah: widget.surah,
      verse: widget.verse,
      note: _controller.text,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _hasSavedNote = saved != null;
      _savedFeedback = true;
    });
  }

  Future<void> _delete() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _savedFeedback = false;
    });

    await _repository.deleteForAyah(widget.surah, widget.verse);
    if (!mounted) return;
    _controller.clear();
    setState(() {
      _saving = false;
      _hasSavedNote = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.accentGreen),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            minLines: 4,
            maxLines: 8,
            textDirection: TextDirection.rtl,
            onChanged: (_) {
              if (_savedFeedback) {
                setState(() => _savedFeedback = false);
              }
            },
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.ink,
              height: 1.6,
            ),
            decoration: InputDecoration(
              hintText: 'اكتب تدبراتك وخواطرك حول هذه الآية...',
              hintStyle:
                  const TextStyle(fontSize: 14, color: AppColors.mutedInk),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.borderSubtle),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.accentGreen),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accentGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  child: const Text('حفظ التدبر'),
                ),
              ),
              if (_hasSavedNote) ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.danger,
                  ),
                  tooltip: 'حذف التدبر',
                  onPressed: _saving ? null : _delete,
                ),
              ],
            ],
          ),
          if (_savedFeedback) ...[
            const SizedBox(height: 8),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 16,
                  color: AppColors.accentGreen,
                ),
                SizedBox(width: 4),
                Text(
                  'تم الحفظ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accentGreen,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
