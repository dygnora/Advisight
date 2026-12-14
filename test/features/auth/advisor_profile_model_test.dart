import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/auth/data/models/advisor_profile_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdvisorProfileModel', () {
    test(
      'maps admin and interviewer backend roles to Dosen PA display label',
      () {
        final adminModel = AdvisorProfileModel.fromJson({
          'id': 'u1',
          'full_name': 'Dr. Sari Wijaya',
          'role': 'admin',
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        }, email: 'sari@kampus.ac.id').toEntity();

        final interviewerModel = AdvisorProfileModel.fromJson({
          'id': 'u2',
          'full_name': 'Dr. Hendra Kusuma',
          'role': 'interviewer',
          'created_at': '2026-01-01T00:00:00.000Z',
          'updated_at': '2026-01-01T00:00:00.000Z',
        }).toEntity();

        expect(adminModel.backendRole, AdvisorBackendRole.admin);
        expect(adminModel.displayRoleLabel, AppConstants.advisorRoleDisplay);
        expect(
          adminModel.displayRoleLabel.toLowerCase(),
          isNot(contains('admin')),
        );

        expect(interviewerModel.backendRole, AdvisorBackendRole.interviewer);
        expect(
          interviewerModel.displayRoleLabel,
          AppConstants.advisorRoleDisplay,
        );
        expect(
          interviewerModel.displayRoleLabel.toLowerCase(),
          isNot(contains('interviewer')),
        );
      },
    );
  });
}
