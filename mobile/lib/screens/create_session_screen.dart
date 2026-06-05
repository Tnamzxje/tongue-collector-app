import 'package:flutter/material.dart';

import '../models/capture_session.dart';
import '../state/app_scope.dart';
import '../widgets/action_button.dart';
import '../widgets/app_card.dart';
import '../widgets/section_header.dart';
import 'consent_screen.dart';

class CreateSessionScreen extends StatefulWidget {
  const CreateSessionScreen({super.key});

  static const routeName = '/sessions/new';

  @override
  State<CreateSessionScreen> createState() => _CreateSessionScreenState();
}

class _CreateSessionScreenState extends State<CreateSessionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _departmentController = TextEditingController();
  String _ageGroup = '20-30';
  String _gender = 'other';

  @override
  void dispose() {
    _departmentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tạo phiên')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionHeader(
                      title: 'Thông tin phiên',
                      subtitle: 'Chỉ nhập dữ liệu ẩn danh cần cho nghiên cứu.',
                    ),
                    const SizedBox(height: 16),
                    const AppCard(
                      child: Column(
                        children: [
                          _AutoInfoRow(
                            icon: Icons.badge_outlined,
                            title: 'Mã bệnh nhân',
                            text: 'Sẽ được tạo tự động sau khi đồng bộ.',
                          ),
                          SizedBox(height: 14),
                          _AutoInfoRow(
                            icon: Icons.smartphone_outlined,
                            title: 'Thiết bị',
                            text:
                                'Thông tin thiết bị sẽ được ghi nhận tự động.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Column(
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: _ageGroup,
                            decoration: const InputDecoration(
                              labelText: 'Nhóm tuổi',
                              prefixIcon: Icon(Icons.calendar_month_outlined),
                            ),
                            items: const [
                              DropdownMenuItem(
                                  value: '0-10', child: Text('0-10')),
                              DropdownMenuItem(
                                  value: '11-19', child: Text('11-19')),
                              DropdownMenuItem(
                                  value: '20-30', child: Text('20-30')),
                              DropdownMenuItem(
                                  value: '31-40', child: Text('31-40')),
                              DropdownMenuItem(
                                  value: '41-50', child: Text('41-50')),
                              DropdownMenuItem(
                                  value: '51-60', child: Text('51-60')),
                              DropdownMenuItem(
                                  value: '60+', child: Text('60+')),
                            ],
                            onChanged: (value) =>
                                setState(() => _ageGroup = value ?? _ageGroup),
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            initialValue: _gender,
                            decoration: const InputDecoration(
                              labelText: 'Giới tính',
                              prefixIcon: Icon(Icons.wc_outlined),
                            ),
                            items: const [
                              DropdownMenuItem(
                                  value: 'male', child: Text('Nam')),
                              DropdownMenuItem(
                                  value: 'female', child: Text('Nữ')),
                              DropdownMenuItem(
                                  value: 'other', child: Text('Khác')),
                            ],
                            onChanged: (value) =>
                                setState(() => _gender = value ?? _gender),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _departmentController,
                            decoration: const InputDecoration(
                              labelText: 'Khoa',
                              hintText: 'Ví dụ: Nội tổng quát',
                              prefixIcon: Icon(Icons.local_hospital_outlined),
                            ),
                            validator: _validateRequired,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const AppCard(
                      backgroundColor: Color(0xFFEFF8F6),
                      child: _AutoInfoRow(
                        icon: Icons.verified_user_outlined,
                        title: 'Bảo mật dữ liệu',
                        text:
                            'Không nhập tên, số điện thoại hoặc mã hồ sơ thật của người tham gia.',
                      ),
                    ),
                    const SizedBox(height: 24),
                    ActionButton(
                      label: 'Tiếp tục',
                      icon: Icons.arrow_forward,
                      onPressed: _continue,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _validateRequired(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return 'Vui lòng nhập khoa.';
    }
    return null;
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    AppScope.of(context).saveSessionDraft(
      SessionDraft(
        patientCode: SessionDraft.pendingPatientCode,
        ageGroup: _ageGroup,
        gender: _gender,
        department: _departmentController.text.trim(),
        deviceName: 'Unknown Android Device',
      ),
    );
    Navigator.of(context).pushNamed(ConsentScreen.routeName);
  }
}

class _AutoInfoRow extends StatelessWidget {
  const _AutoInfoRow({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
