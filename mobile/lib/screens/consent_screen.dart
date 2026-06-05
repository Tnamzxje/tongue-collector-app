import 'package:flutter/material.dart';

import '../models/capture_session.dart';
import '../state/app_scope.dart';
import '../utils/user_messages.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/section_header.dart';
import 'capture_guide_screen.dart';

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  static const routeName = '/consent';

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  var _hasConsent = false;
  var _isLoading = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final draft = state.sessionDraft;

    return Scaffold(
      appBar: AppBar(title: const Text('Đồng ý thu thập')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    title: 'Xác nhận phiên',
                    subtitle:
                        'Kiểm tra thông tin ẩn danh trước khi bắt đầu chụp.',
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(
                      children: [
                        _InfoRow(
                          label: 'Mã bệnh nhân',
                          value: _patientCodeLabel(draft?.patientCode),
                        ),
                        _InfoRow(label: 'Nhóm tuổi', value: draft?.ageGroup),
                        _InfoRow(label: 'Khoa', value: draft?.department),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _hasConsent,
                      onChanged: (value) =>
                          setState(() => _hasConsent = value ?? false),
                      title: const Text(
                        'Người tham gia đồng ý sử dụng ảnh lưỡi cho mục đích nghiên cứu.',
                      ),
                      subtitle: const Text(
                        'Dữ liệu được ẩn danh và không lưu tên hoặc số điện thoại.',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const Spacer(),
                  ActionButton(
                    label: 'Tạo phiên',
                    icon: Icons.check_circle_outline,
                    isLoading: _isLoading,
                    onPressed:
                        _hasConsent && draft != null ? _createSession : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createSession() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await AppScope.of(context).createSession(consentStatus: true);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacementNamed(CaptureGuideScreen.routeName);
    } on Object catch (error) {
      debugPrint('Create session failed: $error');
      if (!mounted) {
        return;
      }
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback:
              'Không thể tạo phiên. Phiên sẽ được lưu offline nếu có dữ liệu chụp.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _patientCodeLabel(String? patientCode) {
    if (patientCode == null ||
        patientCode.isEmpty ||
        patientCode == SessionDraft.pendingPatientCode) {
      return 'Sẽ được tạo tự động';
    }
    return patientCode;
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value ?? '-',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
