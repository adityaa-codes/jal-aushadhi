import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/partner_view_model.dart';

/// Displays open `409 Conflict` offline drafts for explicit review (Q20).
class PartnerConflictsScreen extends StatelessWidget {
  final PartnerViewModel viewModel;

  const PartnerConflictsScreen({super.key, required this.viewModel});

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
              'sync conflicts (${conflicts.length})',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: conflicts.isEmpty
                ? Center(
                    child: Text(
                      'no open conflicts.',
                      style: AppTypography.mono(color: colors.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: conflicts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final c = conflicts[index];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          border: Border.all(color: colors.alertAmber),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${c.entityType} updated elsewhere (rev ${c.serverRev})',
                              style: AppTypography.mono(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colors.alertAmber,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'your offline draft:',
                              style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                            ),
                            Text(
                              c.localDraftJson,
                              style: AppTypography.mono(fontSize: 11.5, color: colors.textPrimary),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'server snapshot:',
                              style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                            ),
                            Text(
                              c.serverSnapshotJson,
                              style: AppTypography.mono(fontSize: 11.5, color: colors.textPrimary),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      side: BorderSide(color: colors.border),
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                                    ),
                                    onPressed: () => viewModel.resolveConflict(
                                      conflict: c,
                                      reapplyLocalDraft: false,
                                    ),
                                    child: Text(
                                      'keep server',
                                      style: AppTypography.mono(color: colors.textPrimary),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: colors.slateBlue,
                                      foregroundColor: colors.onPrimary,
                                      minimumSize: const Size(48, 48),
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                                    ),
                                    onPressed: () => viewModel.resolveConflict(
                                      conflict: c,
                                      reapplyLocalDraft: true,
                                    ),
                                    child: Text(
                                      're-apply edit',
                                      style: AppTypography.mono(
                                        fontWeight: FontWeight.w700,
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
