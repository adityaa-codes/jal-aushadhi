import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../../../domain/utils/meal_anchor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/partner_view_model.dart';

/// Displays conflicting offline edits using readable field diffs instead of raw JSON or revision numbers.
class PartnerConflictsScreen extends StatelessWidget {
  final PartnerViewModel viewModel;

  const PartnerConflictsScreen({super.key, required this.viewModel});

  List<String> _readableLines(String rawJson) {
    try {
      final decoded = json.decode(rawJson);
      if (decoded is Map<String, dynamic>) {
        final lines = formatReadableDiffLines(decoded);
        if (lines.isNotEmpty) return lines;
      }
    } catch (_) {}
    return const ['saved details'];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final colors = AppColors.of(context);
        final conflicts = viewModel.openConflicts;
        return Scaffold(
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              'edits to review (${conflicts.length})',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: conflicts.isEmpty
                ? Center(
                    child: Text(
                      'everything is in sync',
                      style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: conflicts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final c = conflicts[index];
                      final draftLines = _readableLines(c.localDraftJson);
                      final latestLines = _readableLines(c.serverSnapshotJson);
                      final label = c.entityType.replaceAll('_', ' ').toLowerCase();

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$label changed on another phone',
                              style: AppTypography.headlineSmall.copyWith(
                                fontSize: 14,
                                color: colors.alertAmber,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'your edit',
                                    style: AppTypography.sans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  ...draftLines.map(
                                    (line) => Text(
                                      line,
                                      style: AppTypography.mono(
                                        fontSize: 12,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'latest saved copy',
                                    style: AppTypography.sans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  ...latestLines.map(
                                    (line) => Text(
                                      line,
                                      style: AppTypography.mono(
                                        fontSize: 12,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 40),
                                      side: BorderSide(
                                        color: colors.textPrimary.withValues(alpha: 0.14),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () => viewModel.resolveConflict(
                                      conflict: c,
                                      reapplyLocalDraft: false,
                                    ),
                                    child: Text(
                                      'keep latest',
                                      style: AppTypography.sans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: colors.slateBlue,
                                      foregroundColor: colors.onPrimary,
                                      elevation: 0,
                                      minimumSize: const Size(48, 40),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () => viewModel.resolveConflict(
                                      conflict: c,
                                      reapplyLocalDraft: true,
                                    ),
                                    child: Text(
                                      'use my edit',
                                      style: AppTypography.sans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.onPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
