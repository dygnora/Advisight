import 'package:flutter/material.dart';

import '../config/app_environment_config.dart';

/// Environment indicator placeholder (hidden in user-facing UI so development
/// notices never clutter production or academic advising workflows).
class EnvironmentModeBanner extends StatelessWidget {
  const EnvironmentModeBanner({
    super.key,
    required this.environmentConfig,
    required this.isAdvisorScoped,
  });

  final AppEnvironmentConfig environmentConfig;
  final bool isAdvisorScoped;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
