import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../forward_chaining/presentation/providers/fc_providers.dart';
import '../../../fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import '../providers/academic_analysis_providers.dart';
import '../widgets/inference_process_details_card.dart';

/// Internal engineering diagnostics view exposing non-secret Fuzzy Tsukamoto
/// & Forward Chaining configurations, rule bases, and inference traces.
///
/// Restricted exclusively to Admin accounts in development mode and omitted from
/// primary PA navigation.
class TechnicalDiagnosticsScreen extends ConsumerWidget {
  const TechnicalDiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final advisor = ref.watch(currentAdvisorProvider).asData?.value;
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    if (!envConfig.isDevelopment || advisor == null || !advisor.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Diagnostik Internal')),
        body: const ErrorStateView(
          icon: Icons.lock_outline_rounded,
          title: 'Akses Diagnostik Dibatasi',
          message: 'Halaman diagnostik teknis hanya tersedia pada mode pengembangan untuk pengelola terotorisasi.',
        ),
      );
    }

    final fuzzyConfig = TsukamotoConfig.simulationDraft;
    final kb = ref.watch(fcKnowledgeBaseProvider);
    final activeFcRules = kb.rules.where((r) => r.isActive).toList();
    final selectedStudentId = ref.watch(selectedStudentIdProvider);
    final selectedReport = selectedStudentId != null
        ? ref
              .watch(academicAnalysisByStudentIdProvider(selectedStudentId))
              .asData
              ?.value
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostik Teknis (Internal)')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.all(AppConstants.spacingMd),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.cardBorder),
                ),
                child: Text(
                  'Area internal non-sensitif untuk meninjau konfigurasi metode, basis aturan, dan jejak inferensi tanpa mengekspos kredensial atau konfigurasi rahasia.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (selectedReport != null) ...[
                InferenceProcessDetailsCard(report: selectedReport),
                const SizedBox(height: 16),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Konfigurasi Fuzzy Tsukamoto (${fuzzyConfig.configVersion})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• ${fuzzyConfig.gpaSets.variableName}: ${fuzzyConfig.gpaSets.domainLabel}\n'
                        '• ${fuzzyConfig.attendanceSets.variableName}: ${fuzzyConfig.attendanceSets.domainLabel}\n'
                        '• ${fuzzyConfig.selfEfficacySets.variableName}: ${fuzzyConfig.selfEfficacySets.domainLabel}\n'
                        '• Output Thresholds: Rendah <= ${fuzzyConfig.outputThresholds?.lowMaxInclusive.toStringAsFixed(1) ?? '-'}, Sedang <= ${fuzzyConfig.outputThresholds?.mediumMaxInclusive.toStringAsFixed(1) ?? '-'}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const Divider(height: 22),
                      Text(
                        'Daftar ${fuzzyConfig.rules.length} Aturan Fuzzy',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final rule in fuzzyConfig.rules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            'R${rule.ruleNumber}: ${rule.expression}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Basis Pengetahuan Forward Chaining (${kb.version})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '• Aturan aktif: ${activeFcRules.length} aturan (R01–R16).\n'
                        '• R17–R21 (membutuhkan input wawancara/konsultasi terpandu): nonaktif.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const Divider(height: 22),
                      for (final rule in activeFcRules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '${rule.code} — ${rule.name}: JIKA ${rule.conditions.join(' AND ')} MAKA ${rule.conclusions.join(', ')}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
