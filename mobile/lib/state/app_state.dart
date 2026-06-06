import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/auth_session.dart';
import '../models/captured_image.dart';
import '../models/capture_session.dart';
import '../models/image_quality_result.dart';
import '../models/image_upload_result.dart';
import '../models/local_capture_session.dart';
import '../models/login_result.dart';
import '../services/api_client.dart';
import '../services/auth_session_store.dart';
import '../services/device_info_service.dart';
import '../services/image_file_store.dart';
import '../services/mobile_quality_service.dart';
import '../services/offline_upload_store.dart';

enum UploadState {
  idle,
  uploading,
  uploaded,
  failed,
}

class AppState extends ChangeNotifier {
  AppState({
    ApiClient apiClient = const ApiClient(),
    AuthSessionStore authStore = const AuthSessionStore(),
    DeviceInfoService deviceInfoService = const DeviceInfoService(),
    ImageFileStore imageFileStore = const ImageFileStore(),
    MobileQualityService mobileQualityService = const MobileQualityService(),
    OfflineUploadStore offlineStore = const OfflineUploadStore(),
  })  : _apiClient = apiClient,
        _authStore = authStore,
        _deviceInfoService = deviceInfoService,
        _imageFileStore = imageFileStore,
        _mobileQualityService = mobileQualityService,
        _offlineStore = offlineStore {
    unawaited(initialize());
  }

  final ApiClient _apiClient;
  final AuthSessionStore _authStore;
  final DeviceInfoService _deviceInfoService;
  final ImageFileStore _imageFileStore;
  final MobileQualityService _mobileQualityService;
  final OfflineUploadStore _offlineStore;

  String? _accessToken;
  bool isInitializing = true;
  String? userId;
  String? userRole;
  SessionDraft? sessionDraft;
  CaptureSession? activeSession;
  LocalCaptureSession? activeLocalSession;
  final List<CapturedImage> capturedImages = [];
  final List<ImageUploadResult> uploadResults = [];
  final List<LocalCaptureSession> localSessions = [];
  int selectedImageIndex = 0;
  UploadState uploadState = UploadState.idle;
  bool isLoadingLocalSessions = false;
  String? lastError;
  final Set<String> _syncingLocalIds = <String>{};

  bool get isLoggedIn => _accessToken != null;
  String? get accessToken => _accessToken;

  Future<void> initialize() async {
    debugPrint('App startup: restoring local session.');
    try {
      final savedSession = await _authStore.loadSession();
      if (savedSession != null) {
        _accessToken = savedSession.accessToken;
        userId = savedSession.userId;
        userRole = savedSession.role;
        debugPrint('App startup: auth token restored.');
        await _loadLocalSessionsWithoutNotify();
      } else {
        debugPrint('App startup: no saved auth token.');
      }
    } on Object catch (error) {
      lastError = error.toString();
      debugPrint('App startup failed: $error');
    } finally {
      isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    final LoginResult result = await _apiClient.login(
      email: email,
      password: password,
    );
    _accessToken = result.accessToken;
    userId = result.userId;
    userRole = result.role;
    lastError = null;
    await _authStore.saveSession(
      AuthSession(
        accessToken: result.accessToken,
        userId: result.userId,
        role: result.role,
      ),
    );
    await loadLocalSessions();
    notifyListeners();
  }

  Future<void> loadLocalSessions() async {
    if (isLoadingLocalSessions) {
      debugPrint('Offline queue refresh skipped: already loading.');
      return;
    }

    isLoadingLocalSessions = true;
    notifyListeners();
    try {
      await _loadLocalSessionsWithoutNotify();
      lastError = null;
    } on Object catch (error) {
      lastError = error.toString();
      debugPrint('Offline queue refresh failed: $error');
    } finally {
      isLoadingLocalSessions = false;
      notifyListeners();
    }
  }

  void logout() {
    unawaited(_authStore.clearSession());
    _accessToken = null;
    userId = null;
    userRole = null;
    sessionDraft = null;
    activeSession = null;
    activeLocalSession = null;
    capturedImages.clear();
    uploadResults.clear();
    localSessions.clear();
    selectedImageIndex = 0;
    uploadState = UploadState.idle;
    lastError = null;
    notifyListeners();
  }

  void saveSessionDraft(SessionDraft draft) {
    sessionDraft = draft;
    activeSession = null;
    activeLocalSession = null;
    capturedImages.clear();
    uploadResults.clear();
    selectedImageIndex = 0;
    uploadState = UploadState.idle;
    lastError = null;
    notifyListeners();
  }

  Future<void> createSession({required bool consentStatus}) async {
    final draft = sessionDraft;
    if (draft == null) {
      throw const ApiException('Thiếu thông tin phiên thu thập.');
    }

    final deviceInfo = await _deviceInfoService.loadDeviceInfo();
    final localDraft = draft.copyWith(
      patientCode: SessionDraft.pendingPatientCode,
      deviceName: deviceInfo.deviceNameForBackend,
    );

    final localSession = LocalCaptureSession.create(
      draft: localDraft,
      consentStatus: consentStatus,
    );
    sessionDraft = localDraft;
    activeLocalSession = localSession;
    activeSession = localSession.toCaptureSession();
    capturedImages.clear();
    uploadResults.clear();
    selectedImageIndex = 0;
    uploadState = UploadState.idle;
    lastError = null;
    _upsertLocalSession(localSession);
    await _saveLocalSessions();
    notifyListeners();
  }

  void clearCapturedImages() {
    unawaited(resetCurrentCaptureImages());
  }

  Future<void> resetCurrentCaptureImages() async {
    for (final image in capturedImages) {
      await _imageFileStore.deleteImage(image.path);
      if (image.rawImagePath != null) {
        await _imageFileStore.deleteImage(image.rawImagePath!);
      }
    }
    capturedImages.clear();
    uploadResults.clear();
    selectedImageIndex = 0;
    uploadState = UploadState.idle;
    lastError = null;
    _updateActiveLocalSession(
      images: const [],
      selectedImageIndex: 0,
      status: LocalCaptureStatus.draft,
      uploadResults: const [],
      clearLastError: true,
    );
    await _saveLocalSessions();
    notifyListeners();
  }

  Future<void> addCapturedImage(String path) async {
    if (capturedImages.length >= 3) {
      return;
    }
    final localSession = activeLocalSession;
    if (localSession == null) {
      throw const ApiException('Chưa tạo phiên thu thập.');
    }

    final nextRole = 'image_${capturedImages.length + 1}';
    final createdAtMillis = DateTime.now().millisecondsSinceEpoch;
    final clientUploadId = _clientUploadIdForRole(
      localSession,
      '${nextRole}_${DateTime.now().microsecondsSinceEpoch}',
    );
    final storedImage = await _imageFileStore.copyCapturedImage(
      sourcePath: path,
      sessionId: localSession.sessionId,
      clientUploadId: clientUploadId,
    );
    final qualityResult = await _checkStoredImageQuality(storedImage);

    capturedImages.add(
      CapturedImage(
        path: storedImage.standardizedPath,
        imageRole: nextRole,
        createdAtMillis: createdAtMillis,
        clientUploadId: clientUploadId,
        rawImagePath: storedImage.rawPath,
        qualityResult: qualityResult,
      ),
    );
    selectedImageIndex = _preferredSelectedIndex(capturedImages);
    _updateActiveLocalSession(
      images: List<CapturedImage>.from(capturedImages),
      selectedImageIndex: selectedImageIndex,
      status: capturedImages.length >= 3
          ? LocalCaptureStatus.pendingUpload
          : LocalCaptureStatus.draft,
      clearLastError: true,
    );
    await _saveLocalSessions();
    notifyListeners();
  }

  Future<void> retakeLastImage() async {
    if (capturedImages.isEmpty) {
      return;
    }
    final removed = capturedImages.removeLast();
    await _imageFileStore.deleteImage(removed.path);
    if (removed.rawImagePath != null) {
      await _imageFileStore.deleteImage(removed.rawImagePath!);
    }
    selectedImageIndex = _preferredSelectedIndex(capturedImages);
    _updateActiveLocalSession(
      images: List<CapturedImage>.from(capturedImages),
      selectedImageIndex: selectedImageIndex,
      status: capturedImages.length >= 3
          ? LocalCaptureStatus.pendingUpload
          : LocalCaptureStatus.draft,
      clearLastError: true,
    );
    await _saveLocalSessions();
    notifyListeners();
  }

  void selectBestImage(int index) {
    if (index < 0 || index >= capturedImages.length) {
      return;
    }
    if (!_imagePassesLocalQuality(capturedImages[index])) {
      return;
    }
    selectedImageIndex = index;
    _updateActiveLocalSession(
      selectedImageIndex: selectedImageIndex,
      status: LocalCaptureStatus.pendingUpload,
      clearLastError: true,
    );
    unawaited(_saveLocalSessions());
    notifyListeners();
  }

  Future<void> uploadCapturedImages({
    void Function(int completed, int total)? onProgress,
  }) async {
    final localSession = activeLocalSession;
    if (localSession == null) {
      throw const ApiException('Chưa tạo phiên thu thập.');
    }
    await syncLocalSession(localSession.localId, onProgress: onProgress);
  }

  Future<void> syncLocalSession(
    String localId, {
    void Function(int completed, int total)? onProgress,
  }) async {
    final token = _requireToken();
    final localSession = _findLocalSession(localId);
    if (localSession == null) {
      throw const ApiException('Không tìm thấy phiên cần đồng bộ.');
    }
    if (!_hasUploadableSelectedImage(localSession)) {
      throw const ApiException(
        'Ảnh đã chọn chưa đạt chất lượng. Vui lòng chọn ảnh khác hoặc chụp lại.',
      );
    }

    if (_syncingLocalIds.contains(localId)) {
      throw const ApiException('Phiên này đang được đồng bộ. Vui lòng chờ.');
    }

    _syncingLocalIds.add(localId);
    debugPrint('Sync started.');

    final isActiveSession = activeLocalSession?.localId == localId;
    late LocalCaptureSession uploadingSession;
    try {
      uploadingSession = await _prepareSelectedImageForUpload(localSession);
      _upsertLocalSession(uploadingSession);
      if (isActiveSession) {
        activeLocalSession = uploadingSession;
        activeSession = uploadingSession.toCaptureSession();
        capturedImages
          ..clear()
          ..addAll(uploadingSession.images);
        uploadResults
          ..clear()
          ..addAll(uploadingSession.uploadResults);
      }
      await _saveLocalSessions();
    } on Object {
      _syncingLocalIds.remove(localId);
      rethrow;
    }

    uploadingSession = uploadingSession.copyWith(
      status: LocalCaptureStatus.uploading,
      clearLastError: true,
    );
    _upsertLocalSession(uploadingSession);
    if (isActiveSession) {
      activeLocalSession = uploadingSession;
      activeSession = uploadingSession.toCaptureSession();
      uploadState = UploadState.uploading;
      uploadResults
        ..clear()
        ..addAll(uploadingSession.uploadResults);
      lastError = null;
    }
    try {
      await _saveLocalSessions();
    } on Object {
      _syncingLocalIds.remove(localId);
      rethrow;
    }
    notifyListeners();

    const totalUploads = 1;
    final results =
        List<ImageUploadResult>.from(uploadingSession.uploadResults);
    var completed = results.isEmpty ? 0 : 1;
    onProgress?.call(completed, totalUploads);

    try {
      final backendSession = await _apiClient.ensureSession(
        token: token,
        sessionId: uploadingSession.sessionId,
        draft: uploadingSession.draft,
        consentStatus: uploadingSession.consentStatus,
        captureTime: uploadingSession.captureTime,
      );
      uploadingSession = _withBackendSessionDetails(
        uploadingSession,
        backendSession,
      );
      _upsertLocalSession(uploadingSession);
      if (isActiveSession) {
        activeLocalSession = uploadingSession;
        activeSession = uploadingSession.toCaptureSession();
      }
      await _saveLocalSessions();
      notifyListeners();

      final selectedImage = uploadingSession.images.first;
      final selectedClientUploadId =
          _clientUploadIdForImage(uploadingSession, selectedImage);
      final existingSelectedResult =
          _findUploadResult(results, selectedClientUploadId);
      if (existingSelectedResult != null) {
        completed = 1;
        onProgress?.call(completed, totalUploads);
      } else {
        debugPrint('Uploading selected image.');
        final selectedResult = await _apiClient.uploadImage(
          token: token,
          sessionId: uploadingSession.sessionId,
          imageRole: 'selected',
          filePath: selectedImage.path,
          clientUploadId: selectedClientUploadId,
        );
        results.add(selectedResult);
        if (isActiveSession) {
          uploadResults.add(selectedResult);
        }
        completed = 1;
        onProgress?.call(completed, totalUploads);
      }

      final uploadedSession = uploadingSession.copyWith(
        status: LocalCaptureStatus.uploaded,
        uploadResults: results,
        clearLastError: true,
      );
      _upsertLocalSession(uploadedSession);
      if (isActiveSession) {
        activeLocalSession = uploadedSession;
        activeSession = uploadedSession.toCaptureSession();
        uploadState = UploadState.uploaded;
        lastError = null;
      }
      await _saveLocalSessions();
      await _deleteCapturedImageFiles(uploadedSession.images);
      _syncingLocalIds.remove(localId);
      debugPrint('Sync completed.');
      notifyListeners();
    } on Object catch (error) {
      debugPrint('Sync failed: $error');
      final failedSession = uploadingSession.copyWith(
        status: LocalCaptureStatus.uploadFailed,
        uploadResults: results,
        lastError: error.toString(),
      );
      _upsertLocalSession(failedSession);
      if (isActiveSession) {
        activeLocalSession = failedSession;
        activeSession = failedSession.toCaptureSession();
        uploadState = UploadState.failed;
        lastError = error.toString();
      }
      await _saveLocalSessions();
      _syncingLocalIds.remove(localId);
      notifyListeners();
      rethrow;
    }
  }

  String _requireToken() {
    final token = _accessToken;
    if (token == null) {
      throw const ApiException('Vui lòng đăng nhập lại.');
    }
    return token;
  }

  LocalCaptureSession? _findLocalSession(String localId) {
    for (final session in localSessions) {
      if (session.localId == localId) {
        return session;
      }
    }
    return null;
  }

  void _updateActiveLocalSession({
    String? status,
    List<CapturedImage>? images,
    int? selectedImageIndex,
    List<ImageUploadResult>? uploadResults,
    bool clearLastError = false,
  }) {
    final localSession = activeLocalSession;
    if (localSession == null) {
      return;
    }
    final updated = localSession.copyWith(
      status: status,
      images: images,
      selectedImageIndex: selectedImageIndex,
      uploadResults: uploadResults,
      clearLastError: clearLastError,
    );
    activeLocalSession = updated;
    activeSession = updated.toCaptureSession();
    _upsertLocalSession(updated);
  }

  LocalCaptureSession _withBackendSessionDetails(
    LocalCaptureSession localSession,
    CaptureSession backendSession,
  ) {
    return localSession.copyWith(
      draft: localSession.draft.copyWith(
        patientCode: backendSession.patientCode,
        deviceName: backendSession.deviceName,
      ),
    );
  }

  Future<void> _deleteCapturedImageFiles(List<CapturedImage> images) async {
    for (final image in images) {
      await _imageFileStore.deleteImage(image.path);
      final rawImagePath = image.rawImagePath;
      if (rawImagePath != null && rawImagePath != image.path) {
        await _imageFileStore.deleteImage(rawImagePath);
      }
    }
  }

  Future<ImageQualityResult> _checkStoredImageQuality(
    StoredCapturedImage image,
  ) async {
    try {
      return await _mobileQualityService.checkImage(image.standardizedPath);
    } on Object catch (error) {
      debugPrint('Local quality check failed: $error');
      await _imageFileStore.deleteImage(image.standardizedPath);
      await _imageFileStore.deleteImage(image.rawPath);
      throw const ApiException(
        'Không thể kiểm tra chất lượng ảnh. Vui lòng chụp lại.',
      );
    }
  }

  bool _hasUploadableSelectedImage(LocalCaptureSession session) {
    if (session.images.length == 1 &&
        session.images.first.imageRole == 'selected') {
      return _imagePassesLocalQuality(session.images.first);
    }
    if (session.images.length < 3 ||
        session.selectedImageIndex < 0 ||
        session.selectedImageIndex >= session.images.length) {
      return false;
    }
    return _imagePassesLocalQuality(session.images[session.selectedImageIndex]);
  }

  Future<LocalCaptureSession> _prepareSelectedImageForUpload(
    LocalCaptureSession session,
  ) async {
    if (session.images.length == 1 &&
        session.images.first.imageRole == 'selected') {
      final selectedImage = session.images.first;
      final selectedClientUploadId =
          _clientUploadIdForImage(session, selectedImage);
      return session.copyWith(
        selectedImageIndex: 0,
        uploadResults: _selectedUploadResults(
          session.uploadResults,
          selectedClientUploadId,
        ),
        clearLastError: true,
      );
    }

    final selectedIndex = session.selectedImageIndex
        .clamp(
          0,
          session.images.length - 1,
        )
        .toInt();
    final selectedImage = session.images[selectedIndex];
    final selectedClientUploadId =
        _selectedClientUploadIdForImage(session, selectedImage);
    final imageForUpload = CapturedImage(
      path: selectedImage.path,
      imageRole: 'selected',
      createdAtMillis: selectedImage.createdAtMillis,
      clientUploadId: selectedClientUploadId,
      rawImagePath: selectedImage.rawImagePath,
      qualityResult: selectedImage.qualityResult,
    );

    for (var index = 0; index < session.images.length; index += 1) {
      if (index == selectedIndex) {
        continue;
      }
      final image = session.images[index];
      await _imageFileStore.deleteImage(image.path);
      final rawImagePath = image.rawImagePath;
      if (rawImagePath != null && rawImagePath != image.path) {
        await _imageFileStore.deleteImage(rawImagePath);
      }
    }

    return session.copyWith(
      images: [imageForUpload],
      selectedImageIndex: 0,
      uploadResults: _selectedUploadResults(
        session.uploadResults,
        selectedClientUploadId,
      ),
      clearLastError: true,
    );
  }

  List<ImageUploadResult> _selectedUploadResults(
    List<ImageUploadResult> results,
    String selectedClientUploadId,
  ) {
    return results
        .where(
          (result) =>
              result.imageRole == 'selected' &&
              result.clientUploadId == selectedClientUploadId,
        )
        .toList(growable: false);
  }

  int _preferredSelectedIndex(List<CapturedImage> images) {
    final currentIndex = selectedImageIndex;
    if (currentIndex >= 0 &&
        currentIndex < images.length &&
        _imagePassesLocalQuality(images[currentIndex])) {
      return currentIndex;
    }

    final firstPassingIndex = _firstPassingImageIndex(images);
    return firstPassingIndex ?? (images.isEmpty ? 0 : images.length - 1);
  }

  int? _firstPassingImageIndex(List<CapturedImage> images) {
    for (var index = 0; index < images.length; index += 1) {
      if (_imagePassesLocalQuality(images[index])) {
        return index;
      }
    }
    return null;
  }

  bool _imagePassesLocalQuality(CapturedImage image) {
    return image.qualityResult?.passed ?? true;
  }

  void _upsertLocalSession(LocalCaptureSession session) {
    final index =
        localSessions.indexWhere((item) => item.localId == session.localId);
    if (index == -1) {
      localSessions.insert(0, session);
    } else {
      localSessions[index] = session;
    }
    localSessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> _saveLocalSessions() {
    return _offlineStore.saveSessions(localSessions);
  }

  Future<void> _loadLocalSessionsWithoutNotify() async {
    final loaded = await _offlineStore.loadSessions();
    localSessions
      ..clear()
      ..addAll(loaded);
    localSessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  String _clientUploadIdForRole(LocalCaptureSession session, String imageRole) {
    return '${session.localId}_$imageRole';
  }

  String _clientUploadIdForImage(
      LocalCaptureSession session, CapturedImage image) {
    return image.clientUploadId ??
        _clientUploadIdForRole(session, image.imageRole);
  }

  String _selectedClientUploadIdForImage(
    LocalCaptureSession session,
    CapturedImage image,
  ) {
    if (image.imageRole == 'selected') {
      return _clientUploadIdForImage(session, image);
    }
    return '${_clientUploadIdForImage(session, image)}_selected';
  }

  ImageUploadResult? _findUploadResult(
    List<ImageUploadResult> results,
    String clientUploadId,
  ) {
    for (final result in results) {
      if (result.clientUploadId == clientUploadId) {
        return result;
      }
    }
    return null;
  }
}
