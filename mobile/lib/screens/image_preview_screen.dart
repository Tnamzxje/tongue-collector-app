import 'dart:io';

import 'package:flutter/material.dart';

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

    return Scaffold(
      appBar: AppBar(title: const Text('Chọn ảnh')),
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
                    title: 'Chọn ảnh tốt nhất',
                    subtitle:
                        'Ảnh được chọn sẽ được dùng làm ảnh chính của phiên.',
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: images.length < 3
                        ? const Center(
                            child: AppCard(
                              child: Text('Cần đủ 3 ảnh trước khi xem lại.'),
                            ),
                          )
                        : RadioGroup<int>(
                            groupValue: state.selectedImageIndex,
                            onChanged: (value) {
                              if (value != null) {
                                state.selectBestImage(value);
                              }
                            },
                            child: ListView.separated(
                              itemCount: images.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final image = images[index];
                                final isSelected =
                                    state.selectedImageIndex == index;
                                return AppCard(
                                  onTap: () => state.selectBestImage(index),
                                  borderColor: isSelected
                                      ? Theme.of(context).colorScheme.primary
                                      : null,
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: Image.file(
                                          File(image.path),
                                          width: 92,
                                          height: 124,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Ảnh ${index + 1}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            if (isSelected)
                                              const StatusBadge(
                                                label: 'Đang chọn',
                                                color: Color(0xFF2E7D32),
                                                icon:
                                                    Icons.check_circle_outline,
                                              )
                                            else
                                              Text(
                                                'Chạm để chọn ảnh này',
                                                style: TextStyle(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Radio<int>(value: index),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  ActionButton(
                    label: 'Tải lên',
                    icon: Icons.cloud_upload_outlined,
                    onPressed: images.length < 3
                        ? null
                        : () => Navigator.of(context)
                            .pushNamed(UploadStatusScreen.routeName),
                  ),
                  const SizedBox(height: 10),
                  ActionButton(
                    label: 'Chụp lại',
                    icon: Icons.refresh,
                    isSecondary: true,
                    onPressed: () {
                      state.clearCapturedImages();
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
}
