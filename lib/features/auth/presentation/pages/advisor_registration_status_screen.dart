import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/validators/app_validators.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/advisor_profile.dart';
import '../providers/auth_providers.dart';

/// Displays explicit onboarding/status gates for non-approved Dosen PA accounts
/// (`unverified email`, `PENDING`, `REJECTED` with controlled resubmit,
/// `SUSPENDED`, or `UNKNOWN`), preventing any access to student records.
class AdvisorRegistrationStatusScreen extends ConsumerStatefulWidget {
  const AdvisorRegistrationStatusScreen({super.key, required this.profile});

  final AdvisorProfile profile;

  @override
  ConsumerState<AdvisorRegistrationStatusScreen> createState() =>
      _AdvisorRegistrationStatusScreenState();
}

class _AdvisorRegistrationStatusScreenState
    extends ConsumerState<AdvisorRegistrationStatusScreen> {
  final _resubmitFormKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.fullName);
    _noteController = TextEditingController(
      text: widget.profile.identityNote ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitResubmit() async {
    if (!(_resubmitFormKey.currentState?.validate() ?? false)) return;
    await ref
        .read(advisorStatusControllerProvider.notifier)
        .resubmitRegistration(
          fullName: _nameController.text,
          identityNote: _noteController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final statusState = ref.watch(advisorStatusControllerProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;
    final profile = widget.profile;

    final isUnverified = !profile.isEmailVerified;
    final status = profile.approvalStatus ?? AdvisorApprovalStatus.unknown;

    final ({
      IconData icon,
      String badge,
      String title,
      String description,
      Color accent,
    })
    meta;

    if (isUnverified) {
      meta = (
        icon: Icons.mark_email_unread_outlined,
        badge: 'Email Belum Terverifikasi',
        title: 'Verifikasi Email Anda Terlebih Dahulu',
        description:
            'Buka tautan verifikasi yang dikirim ke ${profile.email ?? "email Anda"}, lalu tekan Periksa Status Terbaru.',
        accent: colors.brandSecondary,
      );
    } else if (status == AdvisorApprovalStatus.pending) {
      meta = (
        icon: Icons.hourglass_top_rounded,
        badge: 'Menunggu Persetujuan Admin',
        title: 'Akun Dosen PA Sedang Ditinjau',
        description:
            'Akun Anda belum memperoleh akses data mahasiswa. Silakan tunggu hingga Admin memverifikasi identitas dan menyetujui akun Anda.',
        accent: colors.brandSecondary,
      );
    } else if (status == AdvisorApprovalStatus.rejected) {
      meta = (
        icon: Icons.cancel_outlined,
        badge: 'Registrasi Ditolak',
        title: 'Pengajuan Registrasi Dosen PA Ditolak',
        description:
            'Pengajuan akun Anda belum disetujui. Periksa catatan penolakan di bawah dan ajukan ulang bila diperlukan.',
        accent: scheme.error,
      );
    } else if (status == AdvisorApprovalStatus.suspended) {
      meta = (
        icon: Icons.pause_circle_outline_rounded,
        badge: 'Akun Dinonaktifkan',
        title: 'Akses Dosen PA Dinonaktifkan Sementara',
        description:
            'Akun Dosen PA Anda sedang berstatus SUSPENDED. Hubungi Admin sistem untuk informasi aktivasi kembali.',
        accent: scheme.error,
      );
    } else {
      meta = (
        icon: Icons.gpp_maybe_outlined,
        badge: 'Status Belum Terverifikasi',
        title: 'Status Persetujuan Dosen PA Tidak Tersedia',
        description:
            'Sistem menerapkan blokir fail-closed karena status persetujuan akun Dosen PA belum dapat diverifikasi di backend.',
        accent: scheme.error,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Status Akun Dosen PA'),
        actions: [
          IconButton(
            tooltip: 'Keluar dari Akun',
            onPressed: () => ref.read(signOutAdvisorUseCaseProvider).call(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppConstants.spacingMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: colors.cardBorder),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Icon(meta.icon, size: 52, color: meta.accent),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: StatusBadge(
                          label: meta.badge,
                          color: meta.accent,
                          backgroundColor: colors.surfaceSubtle,
                          borderColor: colors.cardBorder,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        meta.title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        meta.description,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 16),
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
                              'Nama: ${profile.fullName}',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (profile.email != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Email: ${profile.email}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                            if (profile.rejectionReason != null &&
                                profile.rejectionReason!.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Catatan Admin: ${profile.rejectionReason}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (statusState.feedbackMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          statusState.feedbackMessage!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.brandSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (statusState.errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          statusState.errorMessage!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.error,
                          ),
                        ),
                      ],
                      if (!isUnverified &&
                          status == AdvisorApprovalStatus.rejected) ...[
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          'Pengajuan Ulang Registrasi',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Perbarui nama atau catatan identitas Anda lalu kirim ulang untuk ditinjau Admin.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Form(
                          key: _resubmitFormKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _nameController,
                                validator: AppValidators.fullName,
                                decoration: const InputDecoration(
                                  labelText: 'Nama Lengkap',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _noteController,
                                decoration: const InputDecoration(
                                  labelText: 'Catatan Identitas / NIDN / Prodi',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: statusState.isBusy
                                    ? null
                                    : _submitResubmit,
                                icon: const Icon(Icons.send_rounded),
                                label: const Text('Ajukan Ulang Registrasi'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      if (isUnverified && profile.email != null) ...[
                        OutlinedButton.icon(
                          onPressed: statusState.isBusy
                              ? null
                              : () => ref
                                  .read(
                                    advisorStatusControllerProvider.notifier,
                                  )
                                  .resendVerificationEmail(profile.email!),
                          icon: const Icon(Icons.mark_email_read_outlined),
                          label: const Text('Kirim Ulang Email Verifikasi'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      FilledButton.tonalIcon(
                        onPressed: statusState.isBusy
                            ? null
                            : () => ref
                                .read(advisorStatusControllerProvider.notifier)
                                .refreshStatus(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Periksa Status Terbaru'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: statusState.isBusy
                            ? null
                            : () =>
                                  ref.read(signOutAdvisorUseCaseProvider).call(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: scheme.error,
                          side: BorderSide(
                            color: scheme.error.withValues(alpha: 0.45),
                          ),
                        ),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Keluar dari Akun'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
