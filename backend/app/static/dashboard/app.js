const state = {
  token: localStorage.getItem("tongueCollectDashboardToken") || "",
  sessions: [],
  selectedSessionId: null,
  previewUrls: [],
  driveStatus: null,
};

const els = {
  loginPanel: document.getElementById("loginPanel"),
  dashboardPanel: document.getElementById("dashboardPanel"),
  loginForm: document.getElementById("loginForm"),
  emailInput: document.getElementById("emailInput"),
  passwordInput: document.getElementById("passwordInput"),
  loginError: document.getElementById("loginError"),
  logoutButton: document.getElementById("logoutButton"),
  refreshButton: document.getElementById("refreshButton"),
  downloadSessionButton: document.getElementById("downloadSessionButton"),
  driveSyncButton: document.getElementById("driveSyncButton"),
  driveSyncAllButton: document.getElementById("driveSyncAllButton"),
  driveConnectButton: document.getElementById("driveConnectButton"),
  driveDisconnectButton: document.getElementById("driveDisconnectButton"),
  driveConnectionStatus: document.getElementById("driveConnectionStatus"),
  bulkDriveStatus: document.getElementById("bulkDriveStatus"),
  sessionList: document.getElementById("sessionList"),
  sessionDetail: document.getElementById("sessionDetail"),
  detailStatus: document.getElementById("detailStatus"),
  totalSessions: document.getElementById("totalSessions"),
  uploadedSessions: document.getElementById("uploadedSessions"),
  pendingFailedSessions: document.getElementById("pendingFailedSessions"),
  totalImages: document.getElementById("totalImages"),
  passedImages: document.getElementById("passedImages"),
  failedImages: document.getElementById("failedImages"),
};

function authHeaders() {
  return { Authorization: `Bearer ${state.token}` };
}

async function apiFetch(path, options = {}) {
  const response = await fetch(path, {
    ...options,
    headers: {
      ...(options.headers || {}),
      ...(state.token ? authHeaders() : {}),
    },
  });
  if (!response.ok) {
    let message = "Yêu cầu thất bại. Vui lòng thử lại.";
    try {
      const body = await response.json();
      if (body.detail) message = body.detail;
    } catch (_) {
      message = response.statusText || message;
    }
    throw new Error(message);
  }
  return response;
}

async function login(email, password) {
  const response = await fetch("/auth/login", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email, password }),
  });
  if (!response.ok) {
    throw new Error("Email hoặc mật khẩu không đúng.");
  }
  const body = await response.json();
  state.token = body.access_token;
  localStorage.setItem("tongueCollectDashboardToken", state.token);
}

function showDashboard() {
  els.loginPanel.classList.add("hidden");
  els.dashboardPanel.classList.remove("hidden");
  els.logoutButton.classList.remove("hidden");
}

function showLogin() {
  state.token = "";
  state.sessions = [];
  state.selectedSessionId = null;
  state.driveStatus = null;
  localStorage.removeItem("tongueCollectDashboardToken");
  revokePreviewUrls();
  els.loginPanel.classList.remove("hidden");
  els.dashboardPanel.classList.add("hidden");
  els.logoutButton.classList.add("hidden");
  if (els.downloadSessionButton) {
    els.downloadSessionButton.classList.add("hidden");
  }
  if (els.driveSyncButton) {
    els.driveSyncButton.classList.add("hidden");
  }
  if (els.bulkDriveStatus) {
    els.bulkDriveStatus.textContent = "Đồng bộ từng phiên hoặc tất cả phiên đã tải lên.";
  }
  if (els.driveConnectionStatus) {
    els.driveConnectionStatus.textContent = "";
  }
  if (els.driveConnectButton) {
    els.driveConnectButton.classList.add("hidden");
  }
  if (els.driveDisconnectButton) {
    els.driveDisconnectButton.classList.add("hidden");
  }
  els.loginError.textContent = "";
}

async function loadDashboard() {
  showDashboard();
  setRefreshDisabled(true);
  try {
    const [summaryResponse, sessionsResponse] = await Promise.all([
      apiFetch("/dashboard/summary"),
      apiFetch("/sessions"),
    ]);
    const summary = await summaryResponse.json();
    state.sessions = await sessionsResponse.json();
    renderSummary(summary);
    await loadDriveStatus();
    renderSessionList();
    if (state.sessions.length > 0 && !state.selectedSessionId) {
      await selectSession(state.sessions[0].session_id);
    } else if (state.selectedSessionId) {
      await selectSession(state.selectedSessionId);
    }
  } finally {
    setRefreshDisabled(false);
  }
}

function renderSummary(summary) {
  els.totalSessions.textContent = summary.total_sessions ?? 0;
  els.uploadedSessions.textContent = summary.uploaded_sessions ?? 0;
  const pending = summary.pending_upload_sessions ?? 0;
  const failed = summary.failed_sessions ?? 0;
  els.pendingFailedSessions.textContent = pending + failed;
  els.totalImages.textContent = summary.total_uploaded_images ?? 0;
  els.passedImages.textContent = summary.passed_images ?? 0;
  els.failedImages.textContent = summary.failed_images ?? 0;
}

async function loadDriveStatus() {
  if (!els.driveConnectionStatus) return;
  try {
    const response = await apiFetch("/google-drive/status");
    state.driveStatus = await response.json();
    renderDriveStatus();
  } catch (error) {
    state.driveStatus = null;
    els.driveConnectionStatus.textContent = friendlyError(error);
    if (els.driveConnectButton) {
      els.driveConnectButton.classList.add("hidden");
    }
    if (els.driveDisconnectButton) {
      els.driveDisconnectButton.classList.add("hidden");
    }
  }
}

function renderDriveStatus() {
  if (!els.driveConnectionStatus) return;

  const status = state.driveStatus;
  if (!status || !status.enabled) {
    els.driveConnectionStatus.textContent = "Google Drive chưa được bật trong cấu hình backend.";
  } else if (status.auth_mode === "oauth_user" && status.connected) {
    els.driveConnectionStatus.textContent = "Trạng thái: Đã kết nối Google Drive bằng tài khoản cá nhân.";
  } else if (status.auth_mode === "oauth_user") {
    els.driveConnectionStatus.textContent = status.message || "Trạng thái: Chưa kết nối Google Drive.";
  } else if (status.connected) {
    els.driveConnectionStatus.textContent = "Trạng thái: Đang dùng service account.";
  } else {
    els.driveConnectionStatus.textContent = status.message || "Google Drive chưa được cấu hình.";
  }

  if (els.driveConnectButton) {
    els.driveConnectButton.classList.toggle(
      "hidden",
      !status || status.auth_mode !== "oauth_user" || status.connected
    );
  }
  if (els.driveDisconnectButton) {
    els.driveDisconnectButton.classList.toggle(
      "hidden",
      !status || status.auth_mode !== "oauth_user" || !status.connected
    );
  }
  if (els.driveSyncAllButton) {
    els.driveSyncAllButton.disabled = !canUseDriveSync();
  }
  if (els.driveSyncButton && !els.driveSyncButton.classList.contains("hidden")) {
    els.driveSyncButton.disabled = els.driveSyncButton.disabled || !canUseDriveSync();
  }
}

function canUseDriveSync() {
  const status = state.driveStatus;
  if (!status || !status.enabled || !status.connected) return false;
  if (status.auth_mode === "oauth_user") return true;
  return status.auth_mode === "service_account";
}

function renderSessionList() {
  if (state.sessions.length === 0) {
    els.sessionList.innerHTML = '<div class="detail-empty">Chưa có phiên thu thập.</div>';
    return;
  }

  els.sessionList.innerHTML = "";
  for (const session of state.sessions) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = `session-item ${session.session_id === state.selectedSessionId ? "active" : ""}`;
    button.innerHTML = `
      <div class="session-item-header">
        <strong>${escapeHtml(session.patient_code)}</strong>
        <span class="status-chip ${statusClass(session.upload_status)}">${formatStatus(session.upload_status)}</span>
      </div>
      <span>${escapeHtml(session.department || "-")}</span>
      <span>Drive: ${formatDriveStatus(session.drive_sync_status)}</span>
      <span>${formatDate(session.capture_time)}</span>
    `;
    button.addEventListener("click", () => selectSession(session.session_id));
    els.sessionList.appendChild(button);
  }
}

async function selectSession(sessionId) {
  state.selectedSessionId = sessionId;
  renderSessionList();
  els.sessionDetail.innerHTML = '<div class="detail-empty">Đang tải chi tiết...</div>';
  if (els.downloadSessionButton) {
    els.downloadSessionButton.classList.add("hidden");
  }
  if (els.driveSyncButton) {
    els.driveSyncButton.classList.add("hidden");
  }

  try {
    const response = await apiFetch(`/sessions/${encodeURIComponent(sessionId)}`);
    const session = await response.json();
    renderSessionDetail(session);
  } catch (error) {
    els.sessionDetail.innerHTML = `<div class="detail-empty">${escapeHtml(friendlyError(error))}</div>`;
  }
}

function renderSessionDetail(session) {
  revokePreviewUrls();
  els.detailStatus.textContent = formatStatus(session.upload_status);
  els.detailStatus.className = `status-chip ${statusClass(session.upload_status)}`;
  if (els.downloadSessionButton) {
    els.downloadSessionButton.classList.remove("hidden");
  }
  if (els.driveSyncButton) {
    els.driveSyncButton.classList.remove("hidden");
    els.driveSyncButton.disabled = session.upload_status !== "uploaded" || !canUseDriveSync();
  }

  const imagesHtml = session.images.length
    ? session.images.map(renderImageCard).join("")
    : '<div class="detail-empty">Phiên này chưa có ảnh tải lên.</div>';

  els.sessionDetail.innerHTML = `
    <div class="detail-meta">
      ${metaRow("Mã bệnh nhân", session.patient_code)}
      ${metaRow("Phiên", session.session_id)}
      ${metaRow("Nhóm tuổi", session.age_group)}
      ${metaRow("Giới tính", formatGender(session.gender))}
      ${metaRow("Khoa", session.department)}
      ${metaRow("Thiết bị", session.device_name)}
      ${metaRow("Thời gian chụp", formatDate(session.capture_time))}
      ${metaRow("Đồng ý", session.consent_status ? "Có" : "Không")}
      ${metaRow("Drive", formatDriveStatus(session.drive_sync_status))}
      ${metaRowHtml("File Drive", driveFileLink(session))}
      ${metaRow("Đồng bộ Drive lúc", formatDate(session.drive_synced_at))}
      ${metaRow("Lỗi Drive", session.drive_error_message)}
    </div>
    <div class="image-grid">${imagesHtml}</div>
  `;

  for (const image of session.images) {
    loadPreview(image);
  }
}

function renderImageCard(image) {
  const report = image.quality_report;
  const status = report ? report.quality_status : "pending";
  const statusText = report ? formatQualityStatus(report.quality_status) : "Chưa có báo cáo";
  const metrics = report
    ? `
      <span class="metric-line">Độ nét: ${formatNumber(report.blur_score)}</span>
      <span class="metric-line">Độ sáng: ${formatNumber(report.brightness_score)}</span>
      <span class="metric-line">Kích thước: ${report.width || image.width || "-"} x ${report.height || image.height || "-"}</span>
    `
    : '<span class="metric-line">Chưa có chỉ số chất lượng.</span>';
  const messages = report && report.messages.length
    ? `<ul class="quality-messages">${report.messages.map((message) => `<li>${escapeHtml(qualityMessage(message))}</li>`).join("")}</ul>`
    : "";

  return `
    <article class="image-card">
      <div id="preview-${image.id}" class="image-placeholder">Đang tải ảnh...</div>
      <div class="image-body">
        <strong>${formatImageRole(image.image_role)}</strong>
        <span class="metric-line">File: ${escapeHtml(image.file_name || "-")}</span>
        <span class="status-chip ${statusClass(status)}">${statusText}</span>
        ${metrics}
        ${messages}
      </div>
    </article>
  `;
}

async function loadPreview(image) {
  const target = document.getElementById(`preview-${image.id}`);
  if (!target) return;

  try {
    const response = await apiFetch(image.preview_url);
    const blob = await response.blob();
    const objectUrl = URL.createObjectURL(blob);
    state.previewUrls.push(objectUrl);

    const img = document.createElement("img");
    img.src = objectUrl;
    img.alt = image.file_name;
    target.replaceWith(img);
  } catch (error) {
    target.textContent = "Không thể tải ảnh xem trước.";
  }
}

async function downloadSelectedSession() {
  const sessionId = state.selectedSessionId;
  if (!sessionId) return;

  setDownloadButtonsDisabled(true);
  try {
    const link = document.createElement("a");
    link.href = downloadUrl(sessionId);
    link.download = `tongue_session_${sessionId}.zip`;
    document.body.appendChild(link);
    link.click();
    link.remove();
  } catch (error) {
    window.alert(downloadErrorMessage(error));
  } finally {
    window.setTimeout(() => setDownloadButtonsDisabled(false), 1500);
  }
}

async function syncSelectedSessionToDrive() {
  const sessionId = state.selectedSessionId;
  if (!sessionId) return;
  if (!canUseDriveSync()) {
    window.alert("Google Drive chưa được kết nối. Vui lòng bấm Kết nối Google Drive trước.");
    await loadDriveStatus();
    return;
  }

  setDriveSyncDisabled(true);
  try {
    const response = await apiFetch(`/sessions/${encodeURIComponent(sessionId)}/drive-sync`, {
      method: "POST",
    });
    const result = await response.json();
    if (result.drive_sync_status === "synced") {
      window.alert("Đã đồng bộ phiên lên Google Drive.");
    } else if (result.drive_sync_status === "disabled") {
      window.alert("Google Drive chưa được bật hoặc chưa cấu hình credentials.");
    } else {
      window.alert(result.drive_error_message || "Không thể đồng bộ Drive. Vui lòng thử lại.");
    }
    await selectSession(sessionId);
  } catch (error) {
    window.alert(friendlyError(error));
  } finally {
    setDriveSyncDisabled(false);
  }
}

async function syncAllSessionsToDrive() {
  if (!canUseDriveSync()) {
    window.alert("Google Drive chưa được kết nối. Vui lòng bấm Kết nối Google Drive trước.");
    await loadDriveStatus();
    return;
  }

  const confirmed = window.confirm(
    "Bạn có muốn đồng bộ tất cả phiên đã upload lên Google Drive không?"
  );
  if (!confirmed) return;

  setBulkDriveSyncDisabled(true);
  if (els.bulkDriveStatus) {
    els.bulkDriveStatus.textContent = "Đang đồng bộ lên Google Drive...";
  }

  try {
    const response = await apiFetch("/sessions/drive-sync-all", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ retry_failed: true, force: false }),
    });
    const summary = await response.json();
    const message = `Hoàn tất: Đã đồng bộ ${summary.synced_count}, bỏ qua ${summary.skipped_count}, lỗi ${summary.failed_count}.`;
    if (els.bulkDriveStatus) {
      els.bulkDriveStatus.textContent = message;
    }
    window.alert(message);
    await loadDashboard();
  } catch (error) {
    const message = friendlyError(error);
    if (els.bulkDriveStatus) {
      els.bulkDriveStatus.textContent = message;
    }
    window.alert(message);
  } finally {
    setBulkDriveSyncDisabled(false);
  }
}

function connectGoogleDrive() {
  if (!state.token) {
    showLogin();
    return;
  }
  const params = new URLSearchParams({ access_token: state.token });
  window.location.href = `/google-drive/auth?${params.toString()}`;
}

async function disconnectGoogleDrive() {
  const confirmed = window.confirm("Bạn có muốn ngắt kết nối Google Drive khỏi dashboard này không?");
  if (!confirmed) return;

  if (els.driveDisconnectButton) {
    els.driveDisconnectButton.disabled = true;
  }
  try {
    const response = await apiFetch("/google-drive/disconnect", {
      method: "POST",
    });
    state.driveStatus = await response.json();
    renderDriveStatus();
    window.alert("Đã ngắt kết nối Google Drive.");
  } catch (error) {
    window.alert(friendlyError(error));
  } finally {
    if (els.driveDisconnectButton) {
      els.driveDisconnectButton.disabled = false;
    }
  }
}

function revokePreviewUrls() {
  for (const url of state.previewUrls) {
    URL.revokeObjectURL(url);
  }
  state.previewUrls = [];
}

function metaRow(label, value) {
  return `
    <div class="meta-row">
      <span>${escapeHtml(label)}</span>
      <strong>${escapeHtml(value ?? "-")}</strong>
    </div>
  `;
}

function metaRowHtml(label, html) {
  return `
    <div class="meta-row">
      <span>${escapeHtml(label)}</span>
      <strong>${html || "-"}</strong>
    </div>
  `;
}

function formatStatus(status) {
  if (status === "uploaded") return "Đã tải lên";
  if (status === "failed" || status === "upload_failed") return "Lỗi";
  if (status === "uploading") return "Đang tải";
  return "Chờ tải lên";
}

function formatDriveStatus(status) {
  if (status === "synced") return "Đã đồng bộ";
  if (status === "failed") return "Lỗi đồng bộ";
  if (status === "disabled") return "Chưa bật Drive";
  return "Chưa đồng bộ";
}

function formatQualityStatus(status) {
  if (status === "passed") return "Đạt";
  if (status === "failed") return "Không đạt";
  return "Chưa kiểm tra";
}

function statusClass(status) {
  if (status === "uploaded" || status === "passed" || status === "synced") return "passed";
  if (status === "failed" || status === "upload_failed") return "failed";
  return "pending";
}

function formatGender(gender) {
  if (gender === "male") return "Nam";
  if (gender === "female") return "Nữ";
  return "Khác";
}

function formatImageRole(role) {
  if (role === "selected") return "Ảnh đã chọn";
  if (role.startsWith("image_")) return `Ảnh ${role.substring(6)}`;
  return role;
}

function formatDate(value) {
  if (!value) return "-";
  return new Intl.DateTimeFormat("vi-VN", {
    dateStyle: "medium",
    timeStyle: "short",
  }).format(new Date(value));
}

function formatNumber(value) {
  if (value === null || value === undefined) return "-";
  return Number(value).toFixed(2);
}

function driveFileLink(session) {
  if (!session.drive_web_link) {
    return "-";
  }
  const label = session.drive_file_name || session.drive_file_id || "Mở file Drive";
  return `<a href="${escapeHtml(session.drive_web_link)}" target="_blank" rel="noopener">${escapeHtml(label)}</a>`;
}

function qualityMessage(message) {
  const messages = {
    "Image quality is acceptable": "Chất lượng ảnh đạt yêu cầu.",
    "Image is too blurry": "Ảnh quá mờ.",
    "Image is slightly blurry but acceptable": "Ảnh hơi mờ nhưng vẫn chấp nhận được.",
    "Image is too dark": "Ảnh quá tối.",
    "Image is slightly dark but acceptable": "Ảnh hơi tối nhưng vẫn chấp nhận được.",
    "Image is too bright": "Ảnh quá sáng.",
    "Image is slightly bright but acceptable": "Ảnh hơi sáng nhưng vẫn chấp nhận được.",
    "Image resolution is too low": "Độ phân giải ảnh quá thấp.",
    "Image resolution is low but acceptable": "Độ phân giải thấp nhưng vẫn chấp nhận được.",
    "Image resolution is moderate but acceptable": "Độ phân giải trung bình, vẫn chấp nhận được.",
  };
  return messages[message] || message;
}

function downloadUrl(sessionId) {
  const params = new URLSearchParams({
    access_token: state.token,
    t: Date.now().toString(),
  });
  return `/sessions/${encodeURIComponent(sessionId)}/download?${params.toString()}`;
}

function setDownloadButtonsDisabled(disabled) {
  if (els.downloadSessionButton) {
    els.downloadSessionButton.disabled = disabled;
  }
}

function setDriveSyncDisabled(disabled) {
  if (els.driveSyncButton) {
    els.driveSyncButton.disabled = disabled;
  }
}

function setBulkDriveSyncDisabled(disabled) {
  if (els.driveSyncAllButton) {
    els.driveSyncAllButton.disabled = disabled;
  }
}

function setRefreshDisabled(disabled) {
  if (els.refreshButton) {
    els.refreshButton.disabled = disabled;
  }
}

function friendlyError(error) {
  const detail = error && error.message ? error.message : String(error || "");
  const lower = detail.toLowerCase();
  if (
    lower.includes("failed to fetch") ||
    lower.includes("network") ||
    lower.includes("socket") ||
    lower.includes("connection")
  ) {
    return "Không thể kết nối máy chủ. Vui lòng kiểm tra backend và mạng nội bộ.";
  }
  if (
    lower.includes("google drive sync is not enabled") ||
    lower.includes("google_drive_folder_id") ||
    lower.includes("google_oauth") ||
    lower.includes("oauth client") ||
    lower.includes("google drive is not connected") ||
    lower.includes("google_service_account_file") ||
    lower.includes("service account")
  ) {
    return "Google Drive chưa được kết nối hoặc chưa cấu hình đầy đủ.";
  }
  if (lower.includes("token") || lower.includes("unauthorized") || lower.includes("401")) {
    return "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.";
  }
  return detail || "Yêu cầu thất bại. Vui lòng thử lại.";
}

function downloadErrorMessage(error) {
  const prefix = "Không thể tải phiên này. Vui lòng kiểm tra lại dữ liệu ảnh.";
  const detail = friendlyError(error);
  if (!detail || detail === prefix) {
    return prefix;
  }
  return `${prefix}\nChi tiết: ${detail}`;
}

function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#039;");
}

els.loginForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  els.loginError.textContent = "";
  try {
    await login(els.emailInput.value.trim(), els.passwordInput.value);
    await loadDashboard();
  } catch (error) {
    els.loginError.textContent = friendlyError(error);
  }
});

els.logoutButton.addEventListener("click", showLogin);
if (els.downloadSessionButton) {
  els.downloadSessionButton.addEventListener("click", downloadSelectedSession);
}
if (els.driveSyncButton) {
  els.driveSyncButton.addEventListener("click", syncSelectedSessionToDrive);
}
if (els.driveSyncAllButton) {
  els.driveSyncAllButton.addEventListener("click", syncAllSessionsToDrive);
}
if (els.driveConnectButton) {
  els.driveConnectButton.addEventListener("click", connectGoogleDrive);
}
if (els.driveDisconnectButton) {
  els.driveDisconnectButton.addEventListener("click", disconnectGoogleDrive);
}
els.refreshButton.addEventListener("click", () => {
  loadDashboard().catch((error) => {
    if (friendlyError(error).includes("đăng nhập")) {
      showLogin();
    } else {
      window.alert(friendlyError(error));
    }
  });
});

if (state.token) {
  loadDashboard().catch(() => showLogin());
}
