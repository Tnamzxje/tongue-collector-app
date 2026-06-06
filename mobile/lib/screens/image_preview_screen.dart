import 'dart:io';

import 'package:flutter/material.dart';

import '../models/captured_image.dart';
import '../models/image_quality_result.dart';
import '../state/app_scope.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/section_header.dart';
import '../widgets/status_badge.dart';
import 'camera_screen.dart';
import 'upload_status_screen.dart';

class ImagePreviewScreen extends StatelessWidget {
  const ImagePreviewScreen({super.key});

  static const routeName = '/image-preview';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final images = state.capturedImages;
    final hasPassingImage = images.any(_isPassingImage);
    final selectedImagePasses = images.length >= 3 &&
        state.selectedImageIndex >= 0 &&
        state.selectedImageIndex < images.length &&
        _isPassingImage(images[state.selectedImageIndex]);

    return Scaffold(
      appBar: AppBar(title: const Text('Chọn ảnh tốt nhất')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    title: 'Chọn 1 ảnh đạt chất lượng',
                    subtitle:
                        'Chỉ ảnh đạt chất lượng mới được chọn và tải lên.',
                  ),
                  const SizedBox(height: 14),
                  if (images.length >= 3 && !hasPassingImage) ...[
                    const AppCard(
                      backgroundColor: Color(0xFFFFF4D8),
                      child: Text(
                        'Cả 3 ảnh đều chưa đạt chất lượng. Vui lòng chụp lại.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Expanded(
                    child: images.length < 3
                        ? const Center(
                            child: AppCard(
                              child: Text(
                                'Cần đủ 3 ảnh trước khi xem lại.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: images.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, index) {
                              final image = images[index];
                              final quality = image.qualityResult;
                              final canSelect = quality?.passed == true;
                              final isSelected =
                                  state.selectedImageIndex == index &&
                                      canSelect;
                              return _PreviewImageCard(
                                index: index,
                                image: image,
                                quality: quality,
                                isSelected: isSelected,
                                canSelect: canSelect,
                                onSelect: () =>
                                    _selectImage(context, index, canSelect),
                                onOpenLarge: () =>
                                    _openFullScreenPreview(context, index),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 12),
                  ActionButton(
                    label: selectedImagePasses
                        ? 'Tải ảnh đã chọn lên'
                        : 'Không thể tải lên',
                    icon: selectedImagePasses
                        ? Icons.cloud_upload_outlined
                        : Icons.block,
                    onPressed: selectedImagePasses
                        ? () => Navigator.of(context)
                            .pushNamed(UploadStatusScreen.routeName)
                        : null,
                  ),
                  const SizedBox(height: 10),
                  ActionButton(
                    label: hasPassingImage ? 'Chụp lại' : 'Chụp lại 3 ảnh',
                    icon: Icons.refresh,
                    isSecondary: true,
                    onPressed: () async {
                      await state.resetCurrentCaptureImages();
                      if (!context.mounted) {
                        return;
                      }
                      Navigator.of(context)
                          .pushReplacementNamed(CameraScreen.routeName);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static bool _isPassingImage(CapturedImage image) {
    return image.qualityResult?.passed == true;
  }

  void _selectImage(BuildContext context, int index, bool canSelect) {
    if (!canSelect) {
      _showFailedImageMessage(context);
      return;
    }
    AppScope.of(context).selectBestImage(index);
  }

  void _openFullScreenPreview(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenImagePreview(index: index),
      ),
    );
  }
}

class _PreviewImageCard extends StatelessWidget {
  const _PreviewImageCard({
    required this.index,
    required this.image,
    required this.quality,
    required this.isSelected,
    required this.canSelect,
    required this.onSelect,
    required this.onOpenLarge,
  });

  final int index;
  final CapturedImage image;
  final ImageQualityResult? quality;
  final bool isSelected;
  final bool canSelect;
  final VoidCallback onSelect;
  final VoidCallback onOpenLarge;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final statusColor =
        canSelect ? const Color(0xFF2E7D32) : const Color(0xFFC62828);

    return AppCard(
      onTap: onSelect,
      borderColor: isSelected
          ? primary
          : canSelect
              ? const Color(0xFFB7DDD7)
              : const Color(0xFFF0C6C6),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ảnh ${index + 1}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              StatusBadge(
                label: canSelect ? 'Đạt' : 'Không đạt',
                color: statusColor,
                icon: canSelect
                    ? Icons.check_circle_outline
                    : Icons.warning_amber_outlined,
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                const StatusBadge(
                  label: 'Đang chọn',
                  color: Color(0xFF00796B),
                  icon: Icons.radio_button_checked,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onSelect,
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Image.file(
                  File(image.path),
                  key: ValueKey(_imageFileKey(image)),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _QualityMetrics(quality: quality),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenLarge,
                  icon: const Icon(Icons.zoom_out_map),
                  label: const Text('Xem ảnh lớn'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: canSelect && !isSelected ? onSelect : null,
                  icon: Icon(
                    isSelected
                        ? Icons.check_circle
                        : canSelect
                            ? Icons.radio_button_unchecked
                            : Icons.block,
                  ),
                  label: Text(
                    isSelected
                        ? 'Đã chọn'
                        : canSelect
                            ? 'Chọn ảnh này'
                            : 'Không đạt',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _imageFileKey(CapturedImage image) {
  return '${image.path}-${image.clientUploadId ?? ""}-${image.createdAtMillis}';
}

class _QualityMetrics extends StatelessWidget {
  const _QualityMetrics({required this.quality});

  final ImageQualityResult? quality;

  @override
  Widget build(BuildContext context) {
    final result = quality;
    if (result == null) {
      return const Text('Chưa có kết quả chất lượng.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _MetricChip(
              label: 'Độ sáng',
              value: result.brightnessScore,
            ),
            _MetricChip(
              label: 'Độ nét',
              value: result.blurScore,
            ),
            StatusBadge(
              label: '${result.width} x ${result.height}',
              color: result.resolutionPassed
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFFC62828),
              icon: Icons.photo_size_select_large_outlined,
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final message in result.messages)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('• $message'),
          ),
      ],
    );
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

class _FullScreenImagePreview extends StatelessWidget {
  const _FullScreenImagePreview({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final image = state.capturedImages[index];
    final isPassing = image.qualityResult?.passed == true;
    final isSelected = state.selectedImageIndex == index && isPassing;

    return Scaffold(
      appBar: AppBar(title: Text('Ảnh ${index + 1}')),
      backgroundColor: Colors.black,
      body: SafeArea(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: Center(
            child: Image.file(
              File(image.path),
              key: ValueKey(_imageFileKey(image)),
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Quay lại'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: isPassing
                      ? () {
                          state.selectBestImage(index);
                          Navigator.of(context).pop();
                        }
                      : null,
                  icon: Icon(
                    isSelected
                        ? Icons.check_circle
                        : isPassing
                            ? Icons.check
                            : Icons.block,
                  ),
                  label: Text(
                    isSelected
                        ? 'Đã chọn'
                        : isPassing
                            ? 'Chọn ảnh này'
                            : 'Không đạt',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showFailedImageMessage(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'Ảnh này không đạt chất lượng. Vui lòng chọn ảnh khác hoặc chụp lại.',
      ),
    ),
  );
}
