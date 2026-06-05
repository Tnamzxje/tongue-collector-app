import 'package:flutter/material.dart';

import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import 'upload_status_screen.dart';

class QualityResultScreen extends StatelessWidget {
  const QualityResultScreen({super.key});

  static const routeName = '/quality-result';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chất lượng ảnh')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  AppCard(
                    child: Column(
                      children: [
                        Icon(
                          Icons.fact_check_outlined,
                          size: 72,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Chưa kiểm tra chất lượng',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Kết quả chất lượng sẽ được hiển thị sau khi tải ảnh lên backend.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  ActionButton(
                    label: 'Tải lên',
                    icon: Icons.cloud_upload_outlined,
                    onPressed: () => Navigator.of(context).pushReplacementNamed(
                      UploadStatusScreen.routeName,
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
