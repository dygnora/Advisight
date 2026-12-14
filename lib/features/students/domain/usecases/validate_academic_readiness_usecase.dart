import '../../../../core/constants/app_constants.dart';
import '../entities/data_completeness.dart';

/// Raw academic metrics bundle passed to [ValidateAcademicReadinessUseCase].
class AcademicMetricsInput {
  const AcademicMetricsInput({
    required this.gpa,
    required this.assessmentStatus,
    required this.completedSemesters,
    required this.attendanceAverage,
    required this.attendanceCompletionStatus,
    required this.selfEfficacyScore,
    required this.answeredQuestionsCount,
    required this.totalActiveQuestionsCount,
  });

  final double? gpa;
  final AssessmentStatus? assessmentStatus;
  final int completedSemesters;
  final double? attendanceAverage;
  final AttendanceStatus attendanceCompletionStatus;
  final double? selfEfficacyScore;
  final int answeredQuestionsCount;
  final int totalActiveQuestionsCount;
}

/// Independent input requirement specification for a single inference method.
class MethodInputSpecification {
  const MethodInputSpecification({
    required this.methodName,
    this.requireLockedOrSubmittedAssessment = true,
    this.requireGpa = true,
    this.minGpa = AppConstants.minGpa,
    this.maxGpa = AppConstants.maxGpa,
    this.requireAttendance = true,
    this.requiredCompletedSemesters = 4,
    this.minAttendance = AppConstants.minAttendanceScore,
    this.maxAttendance = AppConstants.maxAttendanceScore,
    this.requireSelfEfficacy = true,
    this.minSelfEfficacy = AppConstants.minSelfEfficacy,
    this.maxSelfEfficacy = AppConstants.maxSelfEfficacy,
    this.requireFiniteNumbers = true,
  });

  final String methodName;
  final bool requireLockedOrSubmittedAssessment;
  final bool requireGpa;
  final double minGpa;
  final double maxGpa;
  final bool requireAttendance;
  final int requiredCompletedSemesters;
  final double minAttendance;
  final double maxAttendance;
  final bool requireSelfEfficacy;
  final double minSelfEfficacy;
  final double maxSelfEfficacy;
  final bool requireFiniteNumbers;

  static const MethodInputSpecification fuzzyDefault = MethodInputSpecification(
    methodName: 'Fuzzy Tsukamoto',
    requireFiniteNumbers: true,
  );

  static const MethodInputSpecification forwardChainingDefault =
      MethodInputSpecification(
        methodName: 'Forward Chaining',
        requireFiniteNumbers: true,
      );
}

/// Evaluates data readiness for Fuzzy Tsukamoto and Forward Chaining
/// independently, matching AkademikFT and AkademikFC validation semantics
/// without converting null values into zeros.
class ValidateAcademicReadinessUseCase {
  const ValidateAcademicReadinessUseCase({
    this.fuzzySpec = MethodInputSpecification.fuzzyDefault,
    this.fcSpec = MethodInputSpecification.forwardChainingDefault,
  });

  final MethodInputSpecification fuzzySpec;
  final MethodInputSpecification fcSpec;

  AcademicReadiness call(AcademicMetricsInput input) {
    final fuzzy = evaluateForMethod(input, fuzzySpec);
    final fc = evaluateForMethod(input, fcSpec);

    return AcademicReadiness(
      fuzzyReadiness: fuzzy,
      fcReadiness: fc,
      overallStatus: _deriveOverallStatus(fuzzy, fc),
    );
  }

  MethodReadiness evaluateFuzzy(AcademicMetricsInput input) =>
      evaluateForMethod(input, fuzzySpec);

  MethodReadiness evaluateForwardChaining(AcademicMetricsInput input) =>
      evaluateForMethod(input, fcSpec);

  MethodReadiness evaluateForMethod(
    AcademicMetricsInput input,
    MethodInputSpecification spec,
  ) {
    final issues = <String>[];
    var missingGpa = false;
    var missingAttendance = false;
    var missingAssessment = false;

    if (spec.requireLockedOrSubmittedAssessment) {
      if (input.assessmentStatus == null) {
        missingAssessment = true;
        issues.add('Asesmen self-efficacy & IPK belum diisi.');
      } else if (!input.assessmentStatus!.isSubmittedOrLocked) {
        missingAssessment = true;
        issues.add(
          'Status asesmen masih ${input.assessmentStatus!.dbValue} (harus SUBMITTED/LOCKED).',
        );
      }
    }

    if (spec.requireGpa) {
      final gpa = input.gpa;
      final isNumberValid =
          gpa != null &&
          (spec.requireFiniteNumbers ? gpa.isFinite : !gpa.isNaN) &&
          gpa >= spec.minGpa &&
          gpa <= spec.maxGpa;
      if (!isNumberValid) {
        missingGpa = true;
        issues.add(
          'IPK belum tersedia atau di luar rentang '
          '${spec.minGpa.toStringAsFixed(2)}–${spec.maxGpa.toStringAsFixed(2)}.',
        );
      }
    }

    if (spec.requireAttendance) {
      if (input.attendanceCompletionStatus != AttendanceStatus.complete ||
          input.completedSemesters < spec.requiredCompletedSemesters) {
        missingAttendance = true;
        issues.add(
          'Kehadiran belum genap ${spec.requiredCompletedSemesters} semester '
          '(${input.completedSemesters}/${spec.requiredCompletedSemesters} semester lengkap).',
        );
      } else {
        final att = input.attendanceAverage;
        final isAttValid =
            att != null &&
            (spec.requireFiniteNumbers ? att.isFinite : !att.isNaN) &&
            att >= spec.minAttendance &&
            att <= spec.maxAttendance;
        if (!isAttValid) {
          missingAttendance = true;
          issues.add('Rata-rata kehadiran belum tersedia atau tidak valid.');
        }
      }
    }

    if (spec.requireSelfEfficacy) {
      if (input.totalActiveQuestionsCount == 0) {
        missingAssessment = true;
        issues.add('Butir pertanyaan instrumen tidak ditemukan.');
      } else if (input.answeredQuestionsCount <
          input.totalActiveQuestionsCount) {
        missingAssessment = true;
        issues.add(
          'Jawaban kuesioner belum lengkap '
          '(${input.answeredQuestionsCount}/${input.totalActiveQuestionsCount} item).',
        );
      } else {
        final eff = input.selfEfficacyScore;
        final isEffValid =
            eff != null &&
            (spec.requireFiniteNumbers ? eff.isFinite : !eff.isNaN) &&
            eff >= spec.minSelfEfficacy &&
            eff <= spec.maxSelfEfficacy;
        if (!isEffValid) {
          missingAssessment = true;
          issues.add(
            'Skor Academic Self-Efficacy tidak valid (harus '
            '${spec.minSelfEfficacy.toStringAsFixed(2)}–${spec.maxSelfEfficacy.toStringAsFixed(2)}).',
          );
        }
      }
    }

    final status = _classifyStatus(
      issuesEmpty: issues.isEmpty,
      missingGpa: missingGpa,
      missingAttendance: missingAttendance,
      missingAssessment: missingAssessment,
    );

    final summaryMessage = issues.isEmpty
        ? 'Data memenuhi persyaratan untuk analisis ${spec.methodName}.'
        : 'Analisis ${spec.methodName} belum dapat dijalankan: ${issues.join(' ')}';

    return MethodReadiness(
      methodName: spec.methodName,
      isReady: issues.isEmpty,
      issues: List.unmodifiable(issues),
      completenessStatus: status,
      summaryMessage: summaryMessage,
    );
  }

  DataCompletenessStatus _classifyStatus({
    required bool issuesEmpty,
    required bool missingGpa,
    required bool missingAttendance,
    required bool missingAssessment,
  }) {
    if (issuesEmpty) return DataCompletenessStatus.complete;
    final missingCount =
        (missingGpa ? 1 : 0) +
        (missingAttendance ? 1 : 0) +
        (missingAssessment ? 1 : 0);
    if (missingCount > 1) return DataCompletenessStatus.incompleteMultiple;
    if (missingAttendance) return DataCompletenessStatus.waitingAttendance;
    if (missingAssessment) return DataCompletenessStatus.incompleteAssessment;
    if (missingGpa) return DataCompletenessStatus.missingGpa;
    return DataCompletenessStatus.incompleteMultiple;
  }

  DataCompletenessStatus _deriveOverallStatus(
    MethodReadiness fuzzy,
    MethodReadiness fc,
  ) {
    if (fuzzy.isReady && fc.isReady) return DataCompletenessStatus.complete;
    if (!fuzzy.isReady && !fc.isReady) {
      if (fuzzy.completenessStatus == fc.completenessStatus) {
        return fuzzy.completenessStatus;
      }
      return DataCompletenessStatus.incompleteMultiple;
    }
    return fuzzy.isReady ? fc.completenessStatus : fuzzy.completenessStatus;
  }
}
