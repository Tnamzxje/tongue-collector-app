import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../state/app_scope.dart';
import '../utils/user_messages.dart';
import '../widgets/action_button.dart';
import 'image_preview_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  static const routeName = '/camera';

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  static const _cameraInitTimeout = Duration(seconds: 10);

  CameraController? _controller;
  String? _error;
  var _isInitializing = true;
  var _isCapturing = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final capturedCount = state.capturedImages.length;
    final nextImage = capturedCount >= 3 ? 3 : capturedCount + 1;

    return Scaffold(
      appBar: AppBar(title: const Text('Chụp ảnh lưỡi')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                'Ảnh $nextImage/3',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: Colors.black),
                    child: _buildPreview(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Đã chụp: $capturedCount/3',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ActionButton(
                    label: capturedCount >= 3 ? 'Xem ảnh' : 'Chụp ảnh',
                    icon: capturedCount >= 3
                        ? Icons.image_outlined
                        : Icons.camera_alt,
                    isLoading: _isCapturing,
                    onPressed: _isInitializing
                        ? null
                        : capturedCount >= 3
                            ? () => Navigator.of(context)
                                .pushNamed(ImagePreviewScreen.routeName)
                            : _captureImage,
                  ),
                  const SizedBox(height: 10),
                  ActionButton(
                    label: 'Chụp lại ảnh cuối',
                    icon: Icons.refresh,
                    isSecondary: true,
                    onPressed:
                        capturedCount == 0 ? null : state.retakeLastImage,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    final controller = _controller;
    if (_error != null ||
        controller == null ||
        !controller.value.isInitialized) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Không thể mở camera. Vui lòng cấp quyền camera.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(controller),
        CustomPaint(painter: _TongueFramePainter()),
        const Positioned(
          left: 18,
          right: 18,
          bottom: 18,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(
                'Đặt lưỡi trong khung. Ảnh sẽ được cắt theo vùng này.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras().timeout(
        _cameraInitTimeout,
        onTimeout: () => throw TimeoutException(
          'Camera list timed out.',
          _cameraInitTimeout,
        ),
      );
      if (cameras.isEmpty) {
        throw CameraException('no_camera', 'Không tìm thấy camera.');
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize().timeout(
            _cameraInitTimeout,
            onTimeout: () => throw TimeoutException(
              'Camera init timed out.',
              _cameraInitTimeout,
            ),
          );
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isInitializing = false;
      });
    } on Object catch (error) {
      debugPrint('Camera initialization failed: $error');
      if (!mounted) {
        return;
      }
      setState(() {
        _error = friendlyErrorMessage(error);
        _isInitializing = false;
      });
    }
  }

  Future<void> _captureImage() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }

    setState(() {
      _isCapturing = true;
      _error = null;
    });

    try {
      final image = await controller.takePicture();
      if (!mounted) {
        return;
      }
      await AppScope.of(context).addCapturedImage(image.path);
    } on Object catch (error) {
      debugPrint('Capture failed: $error');
      if (!mounted) {
        return;
      }
      setState(
        () => _error = friendlyErrorMessage(
          error,
          fallback: 'Không thể chụp ảnh. Vui lòng thử lại.',
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }
}

class _TongueFramePainter extends CustomPainter {
  static const _cropAspectRatio = 3 / 4;

  @override
  void paint(Canvas canvas, Size size) {
    final dimColor = Paint()..color = Colors.black.withValues(alpha: 0.28);
    final frameRect = _frameRect(size);
    final frame = RRect.fromRectAndRadius(
      frameRect,
      const Radius.circular(24),
    );
    final clearPaint = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.fill;

    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawRect(Offset.zero & size, dimColor);
    canvas.drawRRect(frame, clearPaint);
    canvas.restore();

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(frame, borderPaint);

    final accentPaint = Paint()
      ..color = const Color(0xFF80CBC4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const corner = 28.0;
    canvas.drawLine(frameRect.topLeft,
        frameRect.topLeft + const Offset(corner, 0), accentPaint);
    canvas.drawLine(frameRect.topLeft,
        frameRect.topLeft + const Offset(0, corner), accentPaint);
    canvas.drawLine(frameRect.topRight,
        frameRect.topRight + const Offset(-corner, 0), accentPaint);
    canvas.drawLine(frameRect.topRight,
        frameRect.topRight + const Offset(0, corner), accentPaint);
    canvas.drawLine(frameRect.bottomLeft,
        frameRect.bottomLeft + const Offset(corner, 0), accentPaint);
    canvas.drawLine(frameRect.bottomLeft,
        frameRect.bottomLeft + const Offset(0, -corner), accentPaint);
    canvas.drawLine(frameRect.bottomRight,
        frameRect.bottomRight + const Offset(-corner, 0), accentPaint);
    canvas.drawLine(frameRect.bottomRight,
        frameRect.bottomRight + const Offset(0, -corner), accentPaint);
  }

  Rect _frameRect(Size size) {
    final maxWidth = size.width * 0.78;
    final maxHeight = size.height * 0.78;
    var frameWidth = maxWidth;
    var frameHeight = frameWidth / _cropAspectRatio;
    if (frameHeight > maxHeight) {
      frameHeight = maxHeight;
      frameWidth = frameHeight * _cropAspectRatio;
    }

    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: frameWidth,
      height: frameHeight,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
