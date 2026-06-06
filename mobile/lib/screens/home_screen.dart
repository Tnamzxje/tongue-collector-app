import 'package:flutter/material.dart';

import '../models/capture_session.dart';
import '../models/local_capture_session.dart';
import '../state/app_scope.dart';
import '../utils/user_messages.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';
import 'create_session_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const routeName = '/home';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final uploadedCount = state.localSessions
        .where((session) => session.status == LocalCaptureStatus.uploaded)
        .length;
    final failedCount = state.localSessions
        .where((session) => session.status == LocalCaptureStatus.uploadFailed)
        .length;
    final pendingCount =
        state.localSessions.length - uploadedCount - failedCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trang chủ'),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () {
              state.logout();
              Navigator.of(context).pushNamedAndRemoveUntil(
                LoginScreen.routeName,
                (_) => false,
              );
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    title: 'Phiên thu thập',
                    subtitle: 'Vai trò: ${state.userRole ?? 'collector'}',
                    trailing: IconButton.filledTonal(
                      tooltip: 'Tải lại',
                      onPressed: state.isLoadingLocalSessions
                          ? null
                          : () => state.loadLocalSessions(),
                      icon: state.isLoadingLocalSessions
                          ? const SizedBox.square(
                              dimension: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _PrivacyReminderCard(),
                  const SizedBox(height: 14),
                  _SyncSummaryRow(
                    uploaded: uploadedCount,
                    pending: pendingCount < 0 ? 0 : pendingCount,
                    failed: failedCount,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Danh sách đồng bộ',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: state.localSessions.isEmpty
                        ? const _EmptySessionsCard()
                        : ListView.separated(
                            itemCount: state.localSessions.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final session = state.localSessions[index];
                              return _LocalSessionTile(
                                session: session,
                                onSync: () async {
                                  try {
                                    await state.syncLocalSession(
                                      session.localId,
                                    );
                                    if (!context.mounted) {
                                      return;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Đã đồng bộ phiên.'),
                                      ),
                                    );
                                  } on Object catch (error) {
                                    debugPrint('Manual sync failed: $error');
                                    if (!context.mounted) {
                                      return;
                                    }
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          friendlyErrorMessage(
                                            error,
                                            fallback:
                                                'Không thể đồng bộ phiên. Vui lòng thử lại.',
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 14),
                  ActionButton(
                    label: 'Tạo phiên mới',
                    icon: Icons.add_circle_outline,
                    onPressed: () => Navigator.of(context).pushNamed(
                      CreateSessionScreen.routeName,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyReminderCard extends StatelessWidget {
  const _PrivacyReminderCard();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return AppCard(
      child: Column(
        children: [
          _ReminderRow(
            icon: Icons.privacy_tip_outlined,
            text: 'Chỉ dùng mã bệnh nhân ẩn danh.',
            color: color,
          ),
          const SizedBox(height: 12),
          _ReminderRow(
            icon: Icons.block,
            text: 'Không nhập tên thật hoặc số điện thoại.',
            color: color,
          ),
        ],
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}

class _SyncSummaryRow extends StatelessWidget {
  const _SyncSummaryRow({
    required this.uploaded,
    required this.pending,
    required this.failed,
  });

  final int uploaded;
  final int pending;
  final int failed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SummaryPill(
            label: 'Đã đồng bộ',
            value: uploaded,
            icon: Icons.cloud_done_outlined,
            color: const Color(0xFF2E7D32),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryPill(
            label: 'Chờ',
            value: pending,
            icon: Icons.schedule,
            color: const Color(0xFFF9A825),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryPill(
            label: 'Lỗi',
            value: failed,
            icon: Icons.error_outline,
            color: const Color(0xFFC62828),
          ),
        ),
      ],
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value.toString(),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _EmptySessionsCard extends StatelessWidget {
  const _EmptySessionsCard();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: AppCard(
        child: Text(
          'Chưa có phiên lưu cục bộ. Hãy tạo phiên mới để bắt đầu thu thập.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _LocalSessionTile extends StatelessWidget {
  const _LocalSessionTile({
    required this.session,
    required this.onSync,
  });

  final LocalCaptureSession session;
  final Future<void> Function() onSync;

  @override
  Widget build(BuildContext context) {
    final canSync = _canSync(session) &&
        session.status != LocalCaptureStatus.uploading &&
        session.status != LocalCaptureStatus.uploaded;
    final color = _statusColor(context, session.status);

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: color.withValues(alpha: 0.12),
                child:
                    Icon(_statusIcon(session.status), color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _patientCodeLabel(session.draft.patientCode),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${session.draft.department} • ${_formatDate(session.captureTime)}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusBadge(
                label: _statusLabel(session.status),
                color: color,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(_savedImageLabel(session)),
          if (session.lastError != null) ...[
            const SizedBox(height: 8),
            Text(
              friendlyErrorMessage(
                session.lastError!,
                fallback:
                    'Phiên đã được lưu offline. Bạn có thể đồng bộ lại sau.',
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (canSync) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => onSync(),
                icon: const Icon(Icons.sync),
                label: const Text('Thử đồng bộ lại'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case LocalCaptureStatus.uploading:
        return 'Đang đồng bộ';
      case LocalCaptureStatus.uploaded:
        return 'Đã đồng bộ';
      case LocalCaptureStatus.uploadFailed:
        return 'Lỗi đồng bộ';
      case LocalCaptureStatus.pendingUpload:
      case LocalCaptureStatus.captured:
      case LocalCaptureStatus.draft:
      default:
        return 'Chờ đồng bộ';
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case LocalCaptureStatus.uploading:
        return Icons.sync;
      case LocalCaptureStatus.uploaded:
        return Icons.cloud_done_outlined;
      case LocalCaptureStatus.uploadFailed:
        return Icons.error_outline;
      default:
        return Icons.cloud_upload_outlined;
    }
  }

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case LocalCaptureStatus.uploaded:
        return const Color(0xFF2E7D32);
      case LocalCaptureStatus.uploadFailed:
        return const Color(0xFFC62828);
      case LocalCaptureStatus.uploading:
        return Theme.of(context).colorScheme.primary;
      default:
        return const Color(0xFFF9A825);
    }
  }

  String _patientCodeLabel(String patientCode) {
    if (patientCode == SessionDraft.pendingPatientCode || patientCode.isEmpty) {
      return 'Mã bệnh nhân chờ tạo';
    }
    return patientCode;
  }

  bool _canSync(LocalCaptureSession session) {
    if (session.images.length == 1 &&
        session.images.first.imageRole == 'selected') {
      return session.images.first.qualityResult?.passed ?? true;
    }
    if (session.images.length < 3 ||
        session.selectedImageIndex < 0 ||
        session.selectedImageIndex >= session.images.length) {
      return false;
    }
    return session.images[session.selectedImageIndex].qualityResult?.passed ??
        true;
  }

  String _savedImageLabel(LocalCaptureSession session) {
    if (session.images.length == 1 &&
        session.images.first.imageRole == 'selected') {
      return 'Ảnh đã lưu: 1 ảnh đã chọn';
    }
    return 'Ảnh đã lưu: ${session.images.length}/3';
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.hour}:$minute ${local.day}/${local.month}/${local.year}';
  }
}
