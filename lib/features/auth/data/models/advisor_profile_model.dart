import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/advisor_profile.dart';

/// Data transfer model for `public.profiles`.
class AdvisorProfileModel {
  const AdvisorProfileModel({
    required this.id,
    required this.fullName,
    required this.backendRole,
    required this.createdAt,
    required this.updatedAt,
    this.email,
  });

  final String id;
  final String fullName;
  final AdvisorBackendRole backendRole;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? email;

  factory AdvisorProfileModel.fromJson(
    Map<String, dynamic> json, {
    String? email,
  }) {
    return AdvisorProfileModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      backendRole: AdvisorBackendRole.fromDb(json['role'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      email: email,
    );
  }

  AdvisorProfile toEntity() {
    return AdvisorProfile(
      id: id,
      fullName: fullName,
      backendRole: backendRole,
      createdAt: createdAt,
      updatedAt: updatedAt,
      email: email,
    );
  }
}
