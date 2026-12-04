import 'package:flutter/material.dart';
import '../../models/media_item.dart';
import '../../theme/app_theme.dart';
import '../../widgets/rtl_aware_text_field.dart';
import '../../services/sentence_case_service.dart';

class EditMediaNotesDialog {
  static Future<void> show({
    required BuildContext context,
    required VibePalette palette,
    required MediaItem item,
    required ValueChanged<String> onNotesSaved,
  }) async {
    final controller = TextEditingController(text: item.personalNotes ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.bgElevated,
        title: Row(
          children: [
            Text(item.iconEmoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Edit Notes · ${item.title}',
                style: TextStyle(
                  color: palette.textMain,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: RtlAwareTextField(
            controller: controller,
            minLines: 8,
            maxLines: 16,
            style: TextStyle(color: palette.textMain, fontSize: 13, height: 1.4),
            decoration: InputDecoration(
              hintText: 'Enter personal notes, thoughts, or description...',
              hintStyle: TextStyle(color: palette.textDim.withValues(alpha: 0.45)),
              filled: true,
              fillColor: palette.bgSurface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: palette.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.accentPrimary,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.of(ctx).pop(toSentenceCase(controller.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != null) {
      onNotesSaved(result);
    }
  }
}
