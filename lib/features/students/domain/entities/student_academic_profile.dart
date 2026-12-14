import '../../../../core/constants/app_constants.dart';
import 'data_completeness.dart';

/// Pure domain entity representing a student's identity and validated raw
/// academic metrics sourced read-only from AkademikQ.
///
/// Missing numeric values remain `null` and are never silently coerced to `0`.
class StudentAcademicProfile {
  const StudentAcademicProfile({
    required this.respondentId,
    required this.respondentCode,
    required this.fullName,
    required this.nim,
    required this.classType,
    required this.cohortYear,
    required this.studyProgramId,
    required this.studyProgramName,
    required this.concentrationId,
    required this.concentrationName,
    this.assessmentSubmissionId,
    this.instrumentId,
    this.gpa,
    this.assessmentStatus,
    required this.completedSemesters,
    this.attendanceAverage,
    required this.attendanceCompletionStatus,
    this.selfEfficacyScore,
    this.dimensionScores = const {},
    this.answeredQuestionsCount = 0,
    this.totalActiveQuestionsCount = 0,
    required this.readiness,
  });

  final String respondentId;
  final String respondentCode;
  final String fullName;
  final String nim;
  final ClassType classType;
  final int cohortYear;
  final String studyProgramId;
  final String studyProgramName;
  final String concentrationId;
  final String concentrationName;

  final String? assessmentSubmissionId;
  final String? instrumentId;
  final double? gpa;
  final AssessmentStatus? assessmentStatus;

  final int completedSemesters;
  final double? attendanceAverage;
  final AttendanceStatus attendanceCompletionStatus;

  /// Effective Academic Self-Efficacy average on Likert scale 1.00–4.00.
  final double? selfEfficacyScore;
  final Map<String, double> dimensionScores;
  final int answeredQuestionsCount;
  final int totalActiveQuestionsCount;

  final AcademicReadiness readiness;

  bool get isFuzzyReady => readiness.fuzzyReadiness.isReady;
  bool get isFcReady => readiness.fcReadiness.isReady;
}
