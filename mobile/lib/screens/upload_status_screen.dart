import 'package:flutter/material.dart';

import '../models/image_upload_result.dart';
import '../state/app_scope.dart';
import '../state/app_state.dart';
import '../utils/user_messages.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/status_badge.dart';
import 'home_screen.dart';

class UploadStatusScreen extends StatefulWidget {
  const UploadStatusScreen({super.key});

  static const routeName = '/upload-status';

  @override
  State<UploadStatusScreen> createState() => _UploadStatusScreenState();
}

class _UploadStatusScreenState extends State<UploadStatusScreen> {
  var _started = false;
  var _completed = 0;
  var _total = 4;
  var _isUploadRequestInFlight = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _upload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final status = state.uploadState;
    final isUploading = status == UploadState.uploading;
    final isUploaded = status == UploadState.uploaded;
    final isFailed = status == UploadState.failed;

    return Scaffold(
      appBar: AppBar(title: const Text('Trạng thái đồng bộ')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _OverallStatusCard(
                    isUploaded: isUploaded,
                    isFailed: isFailed,
                    completed: _completed,
                    total: _total,
                    error: _error,
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: _QualityResultList(results: state.uploadResults),
                  ),
                  const SizedBox(height: 14),
                  if (isFailed)
                    ActionButton(
                      label: 'Thử đồng bộ lại',
                      icon: Icons.refresh,
                      isLoading: _isUploadRequestInFlight,
                      onPressed: _isUploadRequestInFlight ? null : _upload,
                    )
                  else
                    ActionButton(
                      label: 'Về trang chủ',
                      icon: Icons.home_outlined,
                      onPressed: isUploading
                          ? null
                          : () => Navigator.of(context).pushNamedAndRemoveUntil(
                                HomeScreen.routeName,
                                (_) => false,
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

  Future<void> _upload() async {
    if (_isUploadRequestInFlight) {
      return;
    }

    setState(() {
      _isUploadRequestInFlight = true;
      _completed = 0;
      _total = AppScope.of(context).capturedImages.length + 1;
      _error = null;
    });

    try {
      await AppScope.of(context).uploadCapturedImages(
        onProgress: (completed, total) {
          if (!mounted) {
            return;
          }
          setState(() {
            _completed = completed;
            _total = total;
          });
        },
      );
    } on Object catch (error) {
      debugPrint('Upload failed: $error');
      if (!mounted) {
        return;
      }
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback: 'Phiên đã được lưu offline. Bạn có thể đồng bộ lại sau.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploadRequestInFlight = false);
      }
    }
  }
}

class _OverallStatusCard extends StatelessWidget {
  const _OverallStatusCard({
    required this.isUploaded,
    required this.isFailed,
    required this.completed,
    required this.total,
    required this.error,
  });

  final bool isUploaded;
  final bool isFailed;
  final int completed;
  final int total;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final statusColor = isFailed
        ? const Color(0xFFC62828)
        : isUploaded
            ? const Color(0xFF2E7D32)
            : colors.primary;
    final icon = isUploaded
        ? Icons.cloud_done_outlined
        : isFailed
            ? Icons.error_outline
            : Icons.cloud_upload_outlined;
    final title = isUploaded
        ? 'Đã tải lên'
        : isFailed
            ? 'Có lỗi khi tải lên'
            : 'Đang tải lên';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: statusColor.withValues(alpha: 0.12),
                child: Icon(icon, color: statusColor, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: total == 0 ? null : completed / total),
          const SizedBox(height: 8),
          Text(
            '$completed/$total mục đã xử lý',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QualityResultList extends StatelessWidget {
  const _QualityResultList({required this.results});

  final List<ImageUploadResult> results;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) {
      return const Center(
        child: AppCard(
          child: Text(
            'Chưa có kết quả chất lượng. Kết quả sẽ xuất hiện sau khi ảnh được tải lên.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) =>
          _QualityResultTile(result: results[index]),
    );
  }
}

class _QualityResultTile extends StatelessWidget {
  const _QualityResultTile({required this.result});

  final ImageUploadResult result;

  @override
  Widget build(BuildContext context) {
    final report = result.qualityReport;
    final passed = report.qualityStatus == 'passed';
    final statusColor =
        passed ? const Color(0xFF2E7D32) : const Color(0xFFC62828);

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _roleLabel(result.imageRole),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              StatusBadge(
                label: passed ? 'Đạt' : 'Không đạt',
                color: statusColor,
                icon: passed
                    ? Icons.check_circle_outline
                    : Icons.warning_amber_outlined,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _MetricChip(label: 'Độ nét', value: report.blurScore),
              _MetricChip(label: 'Độ sáng', value: report.brightnessScore),
              StatusBadge(
                label: '${report.width} x ${report.height}',
                color: report.resolutionPassed
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFFC62828),
                icon: Icons.photo_size_select_large_outlined,
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final message in report.messages)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• ${_qualityMessage(message)}'),
            ),
        ],
      ),
    );
  }

  String _roleLabel(String imageRole) {
    if (imageRole == 'selected') {
      return 'Ảnh đã chọn';
    }
    if (imageRole.startsWith('image_')) {
      return 'Ảnh ${imageRole.substring(6)}';
    }
    return imageRole;
  }

  String _qualityMessage(String message) {
    switch (message) {
      case 'Image quality is acceptable':
        return 'Chất lượng ảnh đạt yêu cầu.';
      case 'Image is too blurry':
        return 'Ảnh quá mờ.';
      case 'Image is slightly blurry but acceptable':
        return 'Ảnh hơi mờ nhưng vẫn chấp nhận được.';
      case 'Image is too dark':
        return 'Ảnh quá tối.';
      case 'Image is slightly dark but acceptable':
        return 'Ảnh hơi tối nhưng vẫn chấp nhận được.';
      case 'Image is too bright':
        return 'Ảnh quá sáng.';
      case 'Image is slightly bright but acceptable':
        return 'Ảnh hơi sáng nhưng vẫn chấp nhận được.';
      case 'Image resolution is too low':
        return 'Độ phân giải ảnh quá thấp.';
      case 'Image resolution is low but acceptable':
        return 'Độ phân giải thấp nhưng vẫn chấp nhận được.';
      case 'Image resolution is moderate but acceptable':
        return 'Độ phân giải trung bình, vẫn chấp nhận được.';
      default:
        return message;
    }
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: '$label: ${value.toStringAsFixed(1)}',
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
