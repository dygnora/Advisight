import '../../../../core/constants/app_constants.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../students/domain/entities/data_completeness.dart';
import '../../../students/domain/entities/student_academic_profile.dart';

/// Distinct lifecycle outcome of a single independent inference branch.
enum MethodAnalysisStatus {
  success('Berhasil'),
  notReady('Data Belum Siap'),
  noResult('Tidak Ada Temuan'),
  failed('Gagal Diproses');

  const MethodAnalysisStatus(this.label);

  final String label;
}

/// Overall availability status of the combined [AcademicAnalysisReport].
enum OverallAnalysisStatus {
  complete('Kedua Hasil Analisis Tersedia'),
  partial('Sebagian Hasil Analisis Tersedia'),
  unavailable('Belum Ada Hasil Inferensi Valid');

  const OverallAnalysisStatus(this.label);

  final String label;
}

/// Minimal non-sensitive student reference & validated input snapshot attached
/// to an [AcademicAnalysisReport] without exposing credentials or tokens.
class StudentAnalysisReference {
  const StudentAnalysisReference({
    required this.respondentId,
    required this.respondentCode,
    required this.fullName,
    required this.nim,
    required this.studyProgramName,
    required this.concentrationName,
    required this.cohortYear,
    required this.classType,
    this.gpa,
    this.attendanceAverage,
    this.selfEfficacyScore,
    required this.completedSemesters,
    required this.answeredQuestionsCount,
    required this.totalActiveQuestionsCount,
  });

  factory StudentAnalysisReference.fromProfile(StudentAcademicProfile profile) {
    return StudentAnalysisReference(
      respondentId: profile.respondentId,
      respondentCode: profile.respondentCode,
      fullName: profile.fullName,
      nim: profile.nim,
      studyProgramName: profile.studyProgramName,
      concentrationName: profile.concentrationName,
      cohortYear: profile.cohortYear,
      classType: profile.classType,
      gpa: profile.gpa,
      attendanceAverage: profile.attendanceAverage,
      selfEfficacyScore: profile.selfEfficacyScore,
      completedSemesters: profile.completedSemesters,
      answeredQuestionsCount: profile.answeredQuestionsCount,
      totalActiveQuestionsCount: profile.totalActiveQuestionsCount,
    );
  }

  final String respondentId;
  final String respondentCode;
  final String fullName;
  final String nim;
  final String studyProgramName;
  final String concentrationName;
  final int cohortYear;
  final ClassType classType;
  final double? gpa;
  final double? attendanceAverage;

  /// Effective Academic Self-Efficacy mean on Likert scale 1.00–4.00.
  final double? selfEfficacyScore;
  final int completedSemesters;
  final int answeredQuestionsCount;
  final int totalActiveQuestionsCount;
}

/// Execution wrapper capturing status, independent readiness, original engine
/// outcome, and safe error information for one analysis branch.
class MethodExecutionOverview<T> {
  const MethodExecutionOverview({
    required this.status,
    required this.readiness,
    this.outcome,
    this.errorMessage,
  });

  final MethodAnalysisStatus status;
  final MethodReadiness readiness;
  final T? outcome;
  final String? errorMessage;

  bool get isSuccess => status == MethodAnalysisStatus.success;
  bool get isNotReady => status == MethodAnalysisStatus.notReady;
  bool get isNoResult => status == MethodAnalysisStatus.noResult;
  bool get isFailed => status == MethodAnalysisStatus.failed;
}

/// Perspective 1 summary derived strictly from Fuzzy Tsukamoto output.
class FuzzyPerspectiveSummary {
  const FuzzyPerspectiveSummary({
    required this.isAvailable,
    required this.status,
    this.finalScore,
    this.priorityCategory,
    this.subBandLabel,
    this.urgencyFrame,
    required this.headline,
    required this.explanation,
  });

  final bool isAvailable;
  final MethodAnalysisStatus status;
  final double? finalScore;
  final PriorityCategory? priorityCategory;
  final String? subBandLabel;
  final String? urgencyFrame;
  final String headline;
  final String explanation;
}

/// Digest of a single Forward Chaining recommendation for UI reporting.
class FcRecommendationDigest {
  const FcRecommendationDigest({
    required this.code,
    required this.title,
    required this.category,
    required this.whyAppears,
    required this.advisorSteps,
    required this.triggeredByRuleCodes,
  });

  final String code;
  final String title;
  final String category;
  final String whyAppears;
  final List<String> advisorSteps;
  final List<String> triggeredByRuleCodes;
}

/// Perspective 2 summary derived strictly from Forward Chaining output.
class ForwardChainingPerspectiveSummary {
  const ForwardChainingPerspectiveSummary({
    required this.isAvailable,
    required this.status,
    this.conditionBullets = const [],
    this.derivedIndications = const [],
    this.recommendations = const [],
    required this.headline,
    required this.explanation,
  });

  final bool isAvailable;
  final MethodAnalysisStatus status;
  final List<String> conditionBullets;
  final List<String> derivedIndications;
  final List<FcRecommendationDigest> recommendations;
  final String headline;
  final String explanation;
}

/// Structured UI-ready summary separating Fuzzy priority from Forward Chaining
/// indications/recommendations and uniting them at the reporting layer.
class IntegratedReportSummary {
  const IntegratedReportSummary({
    required this.fuzzyPerspective,
    required this.fcPerspective,
    required this.overallConclusion,
    required this.advisorDecisionNote,
  });

  final FuzzyPerspectiveSummary fuzzyPerspective;
  final ForwardChainingPerspectiveSummary fcPerspective;
  final String overallConclusion;
  final String advisorDecisionNote;
}

/// Unified academic analysis report combining independent outputs of Fuzzy
/// Tsukamoto and Forward Chaining for one student without mixing algorithms.
class AcademicAnalysisReport {
  const AcademicAnalysisReport({
    required this.student,
    required this.analyzedAt,
    required this.overallStatus,
    required this.readiness,
    required this.fuzzyExecution,
    required this.fcExecution,
    required this.summary,
  });

  final StudentAnalysisReference student;
  final DateTime analyzedAt;
  final OverallAnalysisStatus overallStatus;

  /// Preserves independent Fuzzy and FC readiness without collapsing them.
  final AcademicReadiness readiness;
  final MethodExecutionOverview<FuzzyAnalysisOutcome> fuzzyExecution;
  final MethodExecutionOverview<FcAnalysisOutcome> fcExecution;
  final IntegratedReportSummary summary;

  FuzzyAnalysisOutcome? get fuzzyOutcome => fuzzyExecution.outcome;
  FcAnalysisOutcome? get fcOutcome => fcExecution.outcome;

  bool get hasFuzzyResult => fuzzyExecution.isSuccess;
  bool get hasFcResult => fcExecution.isSuccess;
}
