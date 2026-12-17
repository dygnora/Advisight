import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../forward_chaining/presentation/providers/fc_providers.dart';
import '../../../fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../providers/academic_analysis_providers.dart';
import '../widgets/diagnostic_rule_formatters.dart';
import '../widgets/fuzzy_membership_curve_chart.dart';
import '../widgets/inference_process_details_card.dart';

/// Internal engineering diagnostics view exposing non-secret Fuzzy Tsukamoto
/// & Forward Chaining configurations, colored membership curves, plain-text
/// rule bases, and structured traces.
///
/// Restricted exclusively to Admin accounts in development mode and omitted from
/// primary PA navigation.
class TechnicalDiagnosticsScreen extends ConsumerWidget {
  const TechnicalDiagnosticsScreen({
    super.key,
    this.availableProfiles = const [],
  });

  final List<StudentAcademicProfile> availableProfiles;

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
    final cachedProfiles = availableProfiles;

    final selectedAnalysisAsync = selectedStudentId != null
        ? ref.watch(academicAnalysisByStudentIdProvider(selectedStudentId))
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Panduan Membaca Diagnostik Internal',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Area internal non-sensitif untuk memeriksa alur perhitungan Fuzzy Tsukamoto (1. Fuzzifikasi → 2. Inferensi → 3. Defuzzifikasi), grafik kurva keanggotaan, dan aturan IF–AND–THEN Forward Chaining tanpa mengekspos kredensial rahasia.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (cachedProfiles.isNotEmpty) ...[
                _StudentSelectorCard(
                  profiles: cachedProfiles,
                  selectedStudentId: selectedStudentId,
                  onSelect: (id) =>
                      ref.read(selectedStudentIdProvider.notifier).select(id),
                ),
                const SizedBox(height: 12),
              ],
              if (selectedAnalysisAsync != null) ...[
                selectedAnalysisAsync.when(
                  loading: () => const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: LoadingStateView(
                        message: 'Memuat jejak perhitungan mahasiswa...',
                      ),
                    ),
                  ),
                  error: (err, _) => Card(
                    child: ErrorStateView(
                      title: 'Jejak Perhitungan Gagal Dimuat',
                      message: err.toString(),
                      onRetry: () => ref.invalidate(
                        academicAnalysisByStudentIdProvider(selectedStudentId!),
                      ),
                    ),
                  ),
                  data: (report) => report == null
                      ? Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Data laporan analisis untuk mahasiswa terpilih tidak tersedia.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      : InferenceProcessDetailsCard(
                          report: report,
                          knowledgeBase: kb,
                          initiallyExpanded: true,
                        ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: colors.brandSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            cachedProfiles.isNotEmpty
                                ? 'Pilih mahasiswa di atas untuk melihat tahapan perhitungan 1. Fuzzifikasi, 2. Inferensi, 3. Defuzzifikasi, serta iterasi Forward Chaining.'
                                : 'Belum ada mahasiswa yang dibuka pada sesi ini. Buka salah satu mahasiswa melalui tab Mahasiswa → Detail → Lihat Analisis, lalu kembali ke halaman ini untuk meninjau jejak perhitungannya.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tahapan: 1. Fuzzifikasi Input  →  2. Inferensi (Min & z)  →  3. Defuzzifikasi (Weighted Average)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colors.cardBorder),
                        ),
                        child: Text(
                          '• ${fuzzyConfig.gpaSets.variableName}: ${fuzzyConfig.gpaSets.domainLabel} (Rendah / Sedang / Tinggi)\n'
                          '• ${fuzzyConfig.attendanceSets.variableName}: ${fuzzyConfig.attendanceSets.domainLabel} (Rendah / Sedang / Tinggi)\n'
                          '• ${fuzzyConfig.selfEfficacySets.variableName}: ${fuzzyConfig.selfEfficacySets.domainLabel} (Rendah / Sedang / Tinggi)\n'
                          '• Ambang Output Z*: Aman ≤ ${fuzzyConfig.outputThresholds?.lowMaxInclusive.toStringAsFixed(1) ?? '-'}, '
                          'Perlu Diperhatikan ≤ ${fuzzyConfig.outputThresholds?.mediumMaxInclusive.toStringAsFixed(1) ?? '-'}, '
                          'Prioritas Tinggi > ${fuzzyConfig.outputThresholds?.mediumMaxInclusive.toStringAsFixed(1) ?? '-'}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Kurva Fungsi Keanggotaan & Konsekuen',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FuzzyVariableCurveChart(
                        sets: fuzzyConfig.gpaSets,
                        minDomain: 0.0,
                        maxDomain: 4.0,
                      ),
                      const SizedBox(height: 10),
                      FuzzyVariableCurveChart(
                        sets: fuzzyConfig.attendanceSets,
                        minDomain: 0.0,
                        maxDomain: 100.0,
                      ),
                      const SizedBox(height: 10),
                      FuzzyVariableCurveChart(
                        sets: fuzzyConfig.selfEfficacySets,
                        minDomain: 1.0,
                        maxDomain: 4.0,
                      ),
                      const SizedBox(height: 10),
                      FuzzyConsequentCurveChart(
                        lowConsequent: fuzzyConfig.lowPriorityConsequent,
                        highConsequent: fuzzyConfig.highPriorityConsequent,
                      ),
                      const Divider(height: 24),
                      Text(
                        'Daftar ${fuzzyConfig.rules.length} Aturan Fuzzy',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final rule in fuzzyConfig.rules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ColoredIfThenRuleCard(
                            ruleCode: 'R${rule.ruleNumber}',
                            conditions: [
                              DiagnosticRuleClause(
                                label: 'IPK ${rule.gpaLevel.label}',
                                tone: DiagnosticClauseTone.initialFact,
                              ),
                              DiagnosticRuleClause(
                                label:
                                    'Kehadiran ${rule.attendanceLevel.label}',
                                tone: DiagnosticClauseTone.initialFact,
                              ),
                              DiagnosticRuleClause(
                                label:
                                    'Self-Efficacy ${rule.selfEfficacyLevel.label}',
                                tone: DiagnosticClauseTone.initialFact,
                              ),
                            ],
                            conclusions: [
                              DiagnosticRuleClause(
                                label: rule.consequent.label,
                                tone:
                                    rule.consequent ==
                                        OutputConsequent.highPriority
                                    ? DiagnosticClauseTone.fuzzyHigh
                                    : DiagnosticClauseTone.fuzzyLow,
                              ),
                            ],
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
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Aturan aktif: ${activeFcRules.length} aturan (R01–R16).',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          style: theme.textTheme.labelSmall,
                          children: [
                            const TextSpan(
                              text: 'Keterangan warna: ',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text: 'Fakta Awal',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: clauseTextColor(
                                  context,
                                  DiagnosticClauseTone.initialFact,
                                ),
                              ),
                            ),
                            const TextSpan(text: '  •  '),
                            TextSpan(
                              text: 'Fakta Turunan (Indikasi)',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: clauseTextColor(
                                  context,
                                  DiagnosticClauseTone.derivedIndication,
                                ),
                              ),
                            ),
                            const TextSpan(text: '  •  '),
                            TextSpan(
                              text: 'Tujuan / Rekomendasi PA',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: clauseTextColor(
                                  context,
                                  DiagnosticClauseTone.goalAction,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 22),
                      for (final rule in activeFcRules)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ColoredIfThenRuleCard(
                            ruleCode: rule.code,
                            ruleTitle: rule.name,
                            conditions: rule.conditions
                                .map(
                                  (code) => DiagnosticRuleClause(
                                    label: formatFcFactLabel(code, kb),
                                    tone: toneForFcFact(code, kb),
                                  ),
                                )
                                .toList(growable: false),
                            conclusions: rule.conclusions
                                .map(
                                  (code) => DiagnosticRuleClause(
                                    label: formatFcFactLabel(code, kb),
                                    tone: toneForFcFact(code, kb),
                                  ),
                                )
                                .toList(growable: false),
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

class _StudentSelectorCard extends StatelessWidget {
  const _StudentSelectorCard({
    required this.profiles,
    required this.selectedStudentId,
    required this.onSelect,
  });

  final List<StudentAcademicProfile> profiles;
  final String? selectedStudentId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final validSelected =
        profiles.any((p) => p.respondentId == selectedStudentId)
        ? selectedStudentId
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pilih Mahasiswa untuk Tinjauan Jejak Inferensi',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: validSelected,
              isExpanded: true,
              decoration: const InputDecoration(
                hintText: 'Pilih mahasiswa dari daftar terdata...',
                prefixIcon: Icon(Icons.person_search_outlined),
              ),
              items: [
                for (final student in profiles)
                  DropdownMenuItem<String>(
                    value: student.respondentId,
                    child: Text(
                      '${student.fullName} (${student.nim})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) onSelect(value);
              },
            ),
          ],
        ),
      ),
    );
  }
}
