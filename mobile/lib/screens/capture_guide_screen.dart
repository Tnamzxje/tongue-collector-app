import 'package:flutter/material.dart';

import '../state/app_scope.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/section_header.dart';
import 'camera_screen.dart';

class CaptureGuideScreen extends StatelessWidget {
  const CaptureGuideScreen({super.key});

  static const routeName = '/capture-guide';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final session = state.activeSession;

    return Scaffold(
      appBar: AppBar(title: const Text('Hướng dẫn chụp')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    title: 'Hướng dẫn chụp ảnh lưỡi',
                    subtitle: 'Phiên: ${session?.sessionId ?? '-'}',
                  ),
                  const SizedBox(height: 16),
                  const AppCard(
                    child: Column(
                      children: [
                        _GuideRow(
                          icon: Icons.self_improvement_outlined,
                          text: 'Ngồi thẳng, giữ điện thoại ổn định.',
                        ),
                        _GuideRow(
                          icon: Icons.face_outlined,
                          text: 'Đưa lưỡi tự nhiên, không gồng.',
                        ),
                        _GuideRow(
                          icon: Icons.center_focus_strong,
                          text: 'Đặt lưỡi trong khung hướng dẫn.',
                        ),
                        _GuideRow(
                          icon: Icons.light_mode_outlined,
                          text: 'Đảm bảo đủ sáng, tránh bóng mạnh.',
                        ),
                        _GuideRow(
                          icon: Icons.visibility_outlined,
                          text: 'Không để răng hoặc môi che quá nhiều.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const AppCard(
                    backgroundColor: Color(0xFFEFF8F6),
                    child: Row(
                      children: [
                        Icon(Icons.filter_3_outlined, color: Color(0xFF00796B)),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Ứng dụng sẽ chụp 3 ảnh và chọn ảnh tốt nhất để tải lên.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  ActionButton(
                    label: 'Bắt đầu chụp',
                    icon: Icons.photo_camera_outlined,
                    onPressed: session == null
                        ? null
                        : () async {
                            await state.resetCurrentCaptureImages();
                            if (!context.mounted) {
                              return;
                            }
                            Navigator.of(context)
                                .pushNamed(CameraScreen.routeName);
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

class _GuideRow extends StatelessWidget {
  const _GuideRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
