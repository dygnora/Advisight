import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/student_academic_profile.dart';
import '../../domain/usecases/validate_academic_readiness_usecase.dart';
import '../datasources/self_efficacy_calculator.dart';

/// Maps a Supabase `public.v_respondent_research_data` row and calculated
/// Self-Efficacy metrics into [StudentAcademicProfile].
class StudentAcademicModel {
  const StudentAcademicModel._();

  static double? _parseNullableDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) {
      final val = raw.toDouble();
      return val.isFinite ? val : null;
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      final parsed = double.tryParse(trimmed);
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }

  static int _parseIntOrZero(dynamic raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  static String _parseNimString(dynamic raw) {
    if (raw is String) {
      final trimmed = raw.trim();
      return trimmed.isEmpty ? '-' : trimmed;
    }
    return '-';
  }

  static StudentAcademicProfile fromRow({
    required Map<String, dynamic> row,
    required String studyProgramName,
    required String concentrationName,
    required SelfEfficacyComputation efficacyComputation,
    required ValidateAcademicReadinessUseCase readinessValidator,
  }) {
    final rawAssessmentStatus = row['assessment_status'] as String?;
    final assessmentStatus = rawAssessmentStatus != null
        ? AssessmentStatus.fromDb(rawAssessmentStatus)
        : null;

    final gpa = _parseNullableDouble(row['gpa']);
    final completedSemesters = _parseIntOrZero(row['completed_semesters']);
    final attendanceAverage = _parseNullableDouble(row['attendance_average']);
    final attendanceStatus = AttendanceStatus.fromDb(
      row['attendance_completion_status'] as String? ?? 'NOT_STARTED',
    );

    final readiness = readinessValidator(
      AcademicMetricsInput(
        gpa: gpa,
        assessmentStatus: assessmentStatus,
        completedSemesters: completedSemesters,
        attendanceAverage: attendanceAverage,
        attendanceCompletionStatus: attendanceStatus,
        selfEfficacyScore: efficacyComputation.averageScore,
        answeredQuestionsCount: efficacyComputation.answeredCount,
        totalActiveQuestionsCount: efficacyComputation.totalActiveQuestions,
      ),
    );

    return StudentAcademicProfile(
      respondentId: row['respondent_id'] as String,
      respondentCode: row['respondent_code'] as String? ?? '-',
      fullName: row['full_name'] as String? ?? '-',
      nim: _parseNimString(row['nim']),
      classType: ClassType.fromDb(row['class_type'] as String? ?? 'Reguler'),
      cohortYear: _parseIntOrZero(row['cohort_year']),
      studyProgramId: row['study_program_id'] as String? ?? '',
      studyProgramName: studyProgramName,
      concentrationId: row['concentration_id'] as String? ?? '',
      concentrationName: concentrationName,
      assessmentSubmissionId: row['assessment_submission_id'] as String?,
      instrumentId: row['instrument_id'] as String?,
      gpa: gpa,
      assessmentStatus: assessmentStatus,
      completedSemesters: completedSemesters,
      attendanceAverage: attendanceAverage,
      attendanceCompletionStatus: attendanceStatus,
      selfEfficacyScore: efficacyComputation.averageScore,
      dimensionScores: efficacyComputation.dimensionScores,
      answeredQuestionsCount: efficacyComputation.answeredCount,
      totalActiveQuestionsCount: efficacyComputation.totalActiveQuestions,
      readiness: readiness,
    );
  }
}
