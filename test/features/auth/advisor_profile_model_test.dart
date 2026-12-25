import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/auth/data/models/advisor_profile_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUserRole & AdvisorApprovalStatus Parsing', () {
    test('parses only official three roles and fails closed on legacy/unknown', () {
      expect(AppUserRole.fromDb('admin'), AppUserRole.admin);
      expect(AppUserRole.fromDb('  ADMIN  '), AppUserRole.admin);
      expect(AppUserRole.fromDb('advisor'), AppUserRole.advisor);
      expect(AppUserRole.fromDb('student'), AppUserRole.student);

      // Legacy interviewer and unknown values must never escalate or resolve as valid roles.
      expect(AppUserRole.fromDb('interviewer'), AppUserRole.unsupported);
      expect(AppUserRole.fromDb('INTERVIEWER'), AppUserRole.unsupported);
      expect(AppUserRole.fromDb('superadmin'), AppUserRole.unsupported);
      expect(AppUserRole.fromDb(''), AppUserRole.unsupported);
      expect(AppUserRole.fromDb(null), AppUserRole.unsupported);
    });

    test('parses AdvisorApprovalStatus safely and defaults unknown', () {
      expect(AdvisorApprovalStatus.fromDb('PENDING'), AdvisorApprovalStatus.pending);
      expect(AdvisorApprovalStatus.fromDb('approved'), AdvisorApprovalStatus.approved);
      expect(AdvisorApprovalStatus.fromDb('rejected'), AdvisorApprovalStatus.rejected);
      expect(AdvisorApprovalStatus.fromDb('suspended'), AdvisorApprovalStatus.suspended);
      expect(AdvisorApprovalStatus.fromDb('invalid'), AdvisorApprovalStatus.unknown);
      expect(AdvisorApprovalStatus.fromDb(null), AdvisorApprovalStatus.unknown);
    });
  });

  group('AdvisorProfileModel', () {
    test('maps admin, advisor, student, and legacy unsupported roles accurately', () {
      final adminModel = AdvisorProfileModel.fromJson({
        'id': 'u1',
        'full_name': 'Pengelola Sistem',
        'role': 'admin',
        'created_at': '2026-01-01T00:00:00.000Z',
        'updated_at': '2026-01-01T00:00:00.000Z',
      }, email: 'admin@kampus.ac.id').toEntity();

      final advisorModel = AdvisorProfileModel.fromJson(
        {
          'id': 'u2',
          'full_name': 'Dr. Sari Wijaya',
          'role': 'advisor',
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        },
        email: 'sari@kampus.ac.id',
        isEmailVerified: true,
        approvalStatus: AdvisorApprovalStatus.approved,
        assignedRespondentIds: {'r-1'},
      ).toEntity();

      final studentModel = AdvisorProfileModel.fromJson(
        {
          'id': 'u3',
          'full_name': 'Aulia Putri',
          'role': 'student',
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        },
        email: 'aulia@kampus.ac.id',
        linkedRespondentId: 'r-1',
        isStudentAccountActive: true,
      ).toEntity();

      final legacyModel = AdvisorProfileModel.fromJson({
        'id': 'u4',
        'full_name': 'Akun Lama',
        'role': 'interviewer',
        'created_at': '2026-01-01T00:00:00.000Z',
        'updated_at': '2026-01-01T00:00:00.000Z',
      }).toEntity();

      expect(adminModel.role, AppUserRole.admin);
      expect(adminModel.displayRoleLabel, AppConstants.adminRoleDisplay);
      expect(adminModel.hasAcademicDataAccess, isTrue);

      expect(advisorModel.role, AppUserRole.advisor);
      expect(advisorModel.displayRoleLabel, AppConstants.advisorRoleDisplay);
      expect(advisorModel.isApprovedAdvisor, isTrue);
      expect(advisorModel.hasAcademicDataAccess, isTrue);

      expect(studentModel.role, AppUserRole.student);
      expect(studentModel.displayRoleLabel, AppConstants.studentRoleDisplay);
      expect(studentModel.isActiveLinkedStudent, isTrue);
      expect(studentModel.hasAcademicDataAccess, isTrue);

      expect(legacyModel.role, AppUserRole.unsupported);
      expect(legacyModel.isUnsupportedRole, isTrue);
      expect(legacyModel.hasAcademicDataAccess, isFalse);
      expect(legacyModel.rawRole, 'interviewer');
    });
  });
}
