(() => {
  'use strict';

  const API_BASE = '/api/v1';
  const STORAGE_KEYS = {
    access: 'robolens_access_token',
    refresh: 'robolens_refresh_token',
    interests: 'robolens_interests',
  };

  const DEMO_CREDENTIALS = {
    contributor: { email: 'contributor@robolens.ai', password: 'ContributorPassword123!' },
    reviewer: { email: 'reviewer@robolens.ai', password: 'ReviewerPassword123!' },
    enterprise: { email: 'researcher@physical-ai.org', password: 'EnterprisePassword123!' },
    admin: { email: 'admin@robolens.ai', password: 'AdminPassword123!' },
  };

  const VIEW_TITLES = {
    overview: 'Discover & Telemetry',
    tasks: 'Task Marketplace',
    capture: 'Capture & Upload Studio',
    submissions: 'My Submissions & Provenance',
    review: 'QA Review Workbench',
    datasets: 'Datasets & LeRobot/RLDS Exports',
    audit: 'Operations & Audit Logs',
  };

  const INTEREST_OPTIONS = [
    { key: 'tabletop_manipulation', label: 'Tabletop Pick & Place' },
    { key: 'household_manipulation', label: 'Kitchen & Drawer' },
    { key: 'precision_assembly', label: 'Precision Assembly' },
    { key: 'human_robot_collaboration', label: 'Tool Handover' },
    { key: 'deformable_object_manipulation', label: 'Deformable Cables' },
    { key: 'bimanual_tasks', label: 'Bimanual Tasks' },
    { key: 'egocentric_rgb', label: 'Egocentric RGB' },
    { key: 'cloth_folding', label: 'Cloth Folding' },
  ];

  const ONBOARDING_SLIDES = [
    {
      title: 'Capture real-world manipulation from anywhere',
      subtitle: 'Record crisp egocentric demonstrations directly from your smartphone or studio viewport with live HUD framing.',
      svg: `<svg viewBox="0 0 200 160" width="170" height="140" fill="none">
        <circle cx="100" cy="80" r="64" fill="#252833"/>
        <rect x="64" y="34" width="72" height="96" rx="14" fill="#181A20" stroke="#FF4D67" stroke-width="2.5"/>
        <circle cx="100" cy="76" r="20" fill="rgba(255,77,103,0.18)" stroke="#FF4D67" stroke-width="2"/>
        <polygon points="94,68 110,76 94,84" fill="#FF4D67"/>
        <rect x="82" y="110" width="36" height="6" rx="3" fill="#35383F"/>
      </svg>`,
    },
    {
      title: 'Verify actions with AI + human precision',
      subtitle: 'OpenCV motion segmentation detects reach, grasp, transport & place phases—verified in our QA Workbench.',
      svg: `<svg viewBox="0 0 200 160" width="170" height="140" fill="none">
        <circle cx="100" cy="80" r="64" fill="#252833"/>
        <rect x="44" y="48" width="112" height="64" rx="14" fill="#181A20" stroke="#35383F" stroke-width="2"/>
        <rect x="56" y="64" width="26" height="14" rx="7" fill="#FF4D67"/>
        <rect x="86" y="64" width="34" height="14" rx="7" fill="#FF758C"/>
        <rect x="124" y="64" width="20" height="14" rx="7" fill="#10B981"/>
        <path d="M56 94 H144" stroke="#35383F" stroke-width="4" stroke-linecap="round"/>
        <circle cx="116" cy="94" r="6" fill="#FF4D67"/>
      </svg>`,
    },
    {
      title: 'Export LeRobot & RLDS datasets now!',
      subtitle: 'Build reproducible, SHA-256 checksummed robotics training archives ready for Physical AI policies.',
      svg: `<svg viewBox="0 0 200 160" width="170" height="140" fill="none">
        <circle cx="100" cy="80" r="64" fill="#252833"/>
        <path d="M100 36 L142 58 V102 L100 124 L58 102 V58 Z" fill="#181A20" stroke="#FF4D67" stroke-width="2.5"/>
        <path d="M58 58 L100 80 L142 58 M100 80 V124" stroke="#FF4D67" stroke-width="2"/>
        <circle cx="100" cy="80" r="8" fill="#FF4D67"/>
      </svg>`,
    },
  ];

  const state = {
    currentView: 'overview',
    user: null,
    tasks: [],
    selectedTaskCategory: 'ALL',
    selectedTask: null,
    submissions: [],
    selectedSubFilter: 'ALL',
    activeSubmissionId: null,
    reviewQueue: [],
    selectedReviewSubId: null,
    datasets: [],
    lastExportId: null,
    authMode: 'login',
    onbSlideIdx: 0,
    interests: new Set(JSON.parse(localStorage.getItem(STORAGE_KEYS.interests) || '["tabletop_manipulation","precision_assembly"]')),
    feedTab: 'foryou',
    feedLikes: 248,
    feedLiked: false,
    feedAnimId: null,
    // Capture state
    stream: null,
    recorder: null,
    recordedChunks: [],
    recTimer: null,
    recSeconds: 0,
    simAnimId: null,
    mediaBlob: null,
    mediaName: null,
    mediaMime: 'video/mp4',
    mediaSha256: null,
    pollTimer: null,
  };

  // ---------------------------------------------------------------------------
  // Utilities & XSS-safe helpers
  // ---------------------------------------------------------------------------
  function escapeHtml(val) {
    if (val === null || val === undefined) return '';
    return String(val)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function $(id) {
    return document.getElementById(id);
  }

  function showToast(message, type = 'info') {
    const stack = $('toastStack');
    const el = document.createElement('div');
    el.className = `toast ${type}`;
    el.textContent = message;
    stack.appendChild(el);
    setTimeout(() => el.remove(), 4500);
  }

  function formatBytes(bytes) {
    if (!bytes) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    let i = 0;
    let val = Number(bytes);
    while (val >= 1024 && i < units.length - 1) {
      val /= 1024;
      i++;
    }
    return `${val.toFixed(i === 0 ? 0 : 2)} ${units[i]}`;
  }

  function formatDate(iso) {
    if (!iso) return '—';
    try {
      return new Date(iso).toLocaleString();
    } catch {
      return iso;
    }
  }

  function badgeClassForStatus(status) {
    return `badge badge-${String(status || '').toLowerCase()}`;
  }

  async function computeSha256Hex(blob) {
    if (!window.crypto || !window.crypto.subtle) return null;
    const buf = await blob.arrayBuffer();
    const digest = await window.crypto.subtle.digest('SHA-256', buf);
    return Array.from(new Uint8Array(digest))
      .map((b) => b.toString(16).padStart(2, '0'))
      .join('');
  }

  // ---------------------------------------------------------------------------
  // API Client with Automatic Single-Use Refresh Token Rotation
  // ---------------------------------------------------------------------------
  function getAccessToken() {
    return localStorage.getItem(STORAGE_KEYS.access);
  }

  function getRefreshToken() {
    return localStorage.getItem(STORAGE_KEYS.refresh);
  }

  function saveTokens(access, refresh) {
    if (access) localStorage.setItem(STORAGE_KEYS.access, access);
    if (refresh) localStorage.setItem(STORAGE_KEYS.refresh, refresh);
  }

  function clearTokens() {
    localStorage.removeItem(STORAGE_KEYS.access);
    localStorage.removeItem(STORAGE_KEYS.refresh);
  }

  let refreshInFlight = null;

  async function tryRefreshSession() {
    const rt = getRefreshToken();
    if (!rt) return false;
    if (refreshInFlight) return refreshInFlight;

    refreshInFlight = (async () => {
      try {
        const res = await fetch(`${API_BASE}/auth/refresh`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ refresh_token: rt }),
        });
        if (!res.ok) {
          clearTokens();
          return false;
        }
        const json = await res.json();
        if (json.success && json.data) {
          saveTokens(json.data.access_token, json.data.refresh_token);
          return true;
        }
        clearTokens();
        return false;
      } catch {
        return false;
      } finally {
        refreshInFlight = null;
      }
    })();

    return refreshInFlight;
  }

  async function apiRequest(path, options = {}, retryOn401 = true) {
    const headers = Object.assign({}, options.headers || {});
    const token = getAccessToken();
    if (token && !headers['Authorization']) {
      headers['Authorization'] = `Bearer ${token}`;
    }
    if (options.body && !(options.body instanceof FormData) && !(options.body instanceof URLSearchParams) && !headers['Content-Type']) {
      headers['Content-Type'] = 'application/json';
    }

    const res = await fetch(`${API_BASE}${path}`, {
      ...options,
      headers,
    });

    if (res.status === 401 && retryOn401 && getRefreshToken()) {
      const refreshed = await tryRefreshSession();
      if (refreshed) return apiRequest(path, options, false);
    }

    const reqId = res.headers.get('X-Request-ID') || '';
    const text = await res.text();
    let parsed = null;
    try {
      parsed = text ? JSON.parse(text) : null;
    } catch {
      parsed = null;
    }

    if (!res.ok) {
      const errMsg = parsed?.error?.message || parsed?.detail || `HTTP ${res.status}`;
      const err = new Error(reqId ? `${errMsg} [${reqId}]` : errMsg);
      err.status = res.status;
      err.requestId = reqId;
      throw err;
    }
    return parsed;
  }

  // ---------------------------------------------------------------------------
  // Navigation, Drawer & Modals
  // ---------------------------------------------------------------------------
  function openDrawer() {
    $('appSidebar')?.classList.add('open');
    $('sidebarBackdrop')?.classList.add('open');
  }

  function closeDrawer() {
    $('appSidebar')?.classList.remove('open');
    $('sidebarBackdrop')?.classList.remove('open');
  }

  function openModal(id) {
    $(id)?.classList.add('open');
  }

  function closeModal(id) {
    $(id)?.classList.remove('open');
  }

  function switchView(view) {
    closeDrawer();
    state.currentView = view;
    document.querySelectorAll('.view-section').forEach((sec) => {
      sec.classList.toggle('hidden', sec.id !== `view-${view}`);
    });
    document.querySelectorAll('.nav-btn[data-view]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.view === view);
    });
    document.querySelectorAll('.mobile-nav-btn[data-view]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.view === view);
    });
    $('topbarTitle').textContent = VIEW_TITLES[view] || 'ROBOLENS Studio';

    if (view !== 'capture') stopCameraStream();

    if (view === 'overview') loadOverview();
    else if (view === 'tasks') loadTasks();
    else if (view === 'capture') prepareCaptureTasks();
    else if (view === 'submissions') loadSubmissions();
    else if (view === 'review') loadReviewQueue();
    else if (view === 'datasets') loadDatasets();
    else if (view === 'audit') loadOpsAndAudit();
  }

  // ---------------------------------------------------------------------------
  // Onboarding Carousel & Robotics Interests Picker (Reference Rows 1 & 3)
  // ---------------------------------------------------------------------------
  function renderOnboardingSlide() {
    const slide = ONBOARDING_SLIDES[state.onbSlideIdx] || ONBOARDING_SLIDES[0];
    $('onbSlideContent').innerHTML = `
      <div class="onboarding-art">${slide.svg}</div>
      <h2 style="font-size:1.35rem; font-weight:800; line-height:1.25; margin-bottom:10px;">${escapeHtml(slide.title)}</h2>
      <p class="panel-sub" style="max-width:360px; margin:0 auto; line-height:1.5;">${escapeHtml(slide.subtitle)}</p>
    `;
    $('onbDotsRow').innerHTML = ONBOARDING_SLIDES
      .map((_, i) => `<span class="onb-dot ${i === state.onbSlideIdx ? 'active' : ''}"></span>`)
      .join('');
    $('onbNextBtn').textContent = state.onbSlideIdx >= ONBOARDING_SLIDES.length - 1 ? 'Get Started' : 'Next';
  }

  function openOnboardingModal(startAtInterests = false) {
    state.onbSlideIdx = 0;
    $('onboardingSlidesWrap').classList.toggle('hidden', startAtInterests);
    $('onboardingInterestsWrap').classList.toggle('hidden', !startAtInterests);
    if (startAtInterests) renderInterestChips();
    else renderOnboardingSlide();
    openModal('modal-onboarding');
  }

  function renderInterestChips() {
    $('interestChipsGrid').innerHTML = INTEREST_OPTIONS
      .map((opt) => {
        const active = state.interests.has(opt.key);
        return `<button type="button" class="chip ${active ? 'active' : ''}" data-interest-key="${escapeHtml(opt.key)}">${escapeHtml(opt.label)}</button>`;
      })
      .join('');
  }

  // ---------------------------------------------------------------------------
  // Authentication & Fill Profile
  // ---------------------------------------------------------------------------
  function renderAuthChrome() {
    const user = state.user;
    const isAuthed = Boolean(user);
    $('guestWelcomeBanner').classList.toggle('hidden', isAuthed);
    $('sidebarLogoutBtn').classList.toggle('hidden', !isAuthed);
    $('tabProfileBtn').classList.toggle('hidden', !isAuthed);
    $('sidebarAuthBtn').textContent = isAuthed ? 'Switch User' : 'Sign In';
    $('topbarAuthBtn').textContent = isAuthed ? user.role : 'Sign In';

    if (isAuthed) {
      const displayName = user.full_name || user.email;
      const initials = displayName.split(/\s+/).map((p) => p[0]).join('').slice(0, 2).toUpperCase();
      $('sidebarAvatar').textContent = initials || 'RL';
      $('sidebarUserName').textContent = displayName;
      $('sidebarUserRole').textContent = user.role;
      $('openCreateTaskBtn').classList.toggle('hidden', user.role !== 'ADMIN');

      $('profileAvatarPreview').textContent = initials || 'RL';
      $('profileEmailReadout').textContent = user.email;
      $('profileRoleReadout').textContent = user.role;
      $('profileFullNameInput').value = user.full_name || '';
    } else {
      $('sidebarAvatar').textContent = '?';
      $('sidebarUserName').textContent = 'Not Signed In';
      $('sidebarUserRole').textContent = 'GUEST';
      $('openCreateTaskBtn').classList.add('hidden');
    }
  }

  async function hydrateSession() {
    if (!getAccessToken()) {
      state.user = null;
      renderAuthChrome();
      return;
    }
    try {
      const res = await apiRequest('/auth/users/me');
      state.user = res.data;
    } catch {
      clearTokens();
      state.user = null;
    }
    renderAuthChrome();
  }

  function setAuthMode(mode) {
    state.authMode = mode;
    const isReg = mode === 'register';
    const isProf = mode === 'profile';

    $('tabLoginBtn').classList.toggle('active', mode === 'login');
    $('tabRegisterBtn').classList.toggle('active', isReg);
    $('tabProfileBtn').classList.toggle('active', isProf);

    $('authForm').classList.toggle('hidden', isProf);
    $('profileForm').classList.toggle('hidden', !isProf);
    $('personaQuickFillWrap').classList.toggle('hidden', isProf);
    $('authFullNameGroup').classList.toggle('hidden', !isReg);

    $('authModalTitle').textContent = isProf
      ? 'Fill Your Profile'
      : isReg
      ? 'Create your Account'
      : 'Login to your Account';
    $('authSubmitBtn').textContent = isReg ? 'Sign up' : 'Sign in';
  }

  async function handleAuthSubmit(e) {
    e.preventDefault();
    const email = $('authEmail').value.trim();
    const password = $('authPassword').value;
    const fullName = $('authFullName').value.trim();
    const btn = $('authSubmitBtn');
    btn.disabled = true;

    try {
      if (state.authMode === 'register') {
        await apiRequest('/auth/register', {
          method: 'POST',
          body: JSON.stringify({ email, password, full_name: fullName || null }),
        }, false);
      }

      const formBody = new URLSearchParams();
      formBody.set('username', email);
      formBody.set('password', password);
      const loginRes = await apiRequest('/auth/login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: formBody,
      }, false);

      saveTokens(loginRes.data.access_token, loginRes.data.refresh_token);
      await hydrateSession();
      closeModal('modal-auth');
      showToast(`Signed in as ${state.user?.email} (${state.user?.role})`, 'success');
      switchView(state.currentView);
    } catch (err) {
      showToast(err.message, 'error');
    } finally {
      btn.disabled = false;
    }
  }

  async function handleProfileSave(e) {
    e.preventDefault();
    try {
      const res = await apiRequest('/auth/users/me', {
        method: 'PATCH',
        body: JSON.stringify({ full_name: $('profileFullNameInput').value.trim() }),
      });
      state.user = res.data;
      renderAuthChrome();
      closeModal('modal-auth');
      showToast('Profile updated.', 'success');
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function handleLogout() {
    try {
      await apiRequest('/auth/logout', {
        method: 'POST',
        body: JSON.stringify({ refresh_token: getRefreshToken() }),
      }, false);
    } catch {
      // Clear local session even if token already expired
    }
    clearTokens();
    state.user = null;
    state.tasks = [];
    state.submissions = [];
    state.reviewQueue = [];
    state.datasets = [];
    renderAuthChrome();
    closeModal('modal-auth');
    showToast('Session revoked and signed out.', 'success');
    switchView('overview');
  }

  // ---------------------------------------------------------------------------
  // Vertical Episode Feed Stage & Bottom Sheets (Reference Row 5-6)
  // ---------------------------------------------------------------------------
  function startFeedCanvasLoop() {
    const canvas = $('feedPreviewCanvas');
    if (!canvas || state.feedAnimId) return;
    const ctx = canvas.getContext('2d');
    let t = 0;

    const frame = () => {
      if (!canvas.isConnected) return;
      const w = (canvas.width = canvas.clientWidth || 640);
      const h = (canvas.height = canvas.clientHeight || 460);
      t += 0.025;

      // Matte charcoal studio background + subtle grid
      ctx.fillStyle = '#14161b';
      ctx.fillRect(0, 0, w, h);

      ctx.strokeStyle = 'rgba(255,255,255,0.04)';
      ctx.lineWidth = 1;
      for (let x = 0; x < w; x += 48) {
        ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke();
      }
      for (let y = 0; y < h; y += 48) {
        ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke();
      }

      // Tabletop workspace surface
      ctx.fillStyle = '#1f222a';
      ctx.beginPath();
      ctx.roundRect(w * 0.1, h * 0.48, w * 0.8, h * 0.36, 18);
      ctx.fill();

      // Target tray
      ctx.strokeStyle = 'rgba(16,185,129,0.7)';
      ctx.lineWidth = 2;
      ctx.strokeRect(w * 0.64, h * 0.56, 86, 56);

      // Animated manipulation object + Coral tracking reticle
      const prog = (Math.sin(t) + 1) / 2;
      const objX = w * 0.24 + prog * (w * 0.44);
      const objY = h * 0.62 - Math.sin(prog * Math.PI) * (h * 0.18);

      ctx.fillStyle = '#ff4d67';
      ctx.beginPath();
      ctx.roundRect(objX - 24, objY - 28, 48, 56, 12);
      ctx.fill();

      ctx.strokeStyle = '#ff758c';
      ctx.lineWidth = 2;
      ctx.setLineDash([6, 4]);
      ctx.strokeRect(objX - 36, objY - 40, 72, 80);
      ctx.setLineDash([]);

      ctx.fillStyle = '#ff4d67';
      ctx.fillRect(objX - 36, objY - 58, 96, 16);
      ctx.fillStyle = '#ffffff';
      ctx.font = 'bold 10px monospace';
      ctx.fillText('TARGET 0.96', objX - 31, objY - 46);

      state.feedAnimId = requestAnimationFrame(frame);
    };
    frame();
  }

  function updateFeedCardFromState() {
    const task = state.tasks[0];
    const sub = state.submissions[0];
    if (task) {
      $('feedTaskTitle').textContent = task.title;
      $('feedTaskSubtitle').textContent = `@robolens · ${task.category} · +${task.reward_amount} pts`;
      $('feedTaskDesc').textContent = task.description;
    }
    if (sub) {
      $('feedEpisodeBadge').textContent = sub.status;
      $('feedEpisodeBadge').className = badgeClassForStatus(sub.status);
    }
  }

  async function openFeedAnnotationsSheet() {
    const sub = state.submissions[0];
    openModal('modal-sheet-annotations');

    if (sub && state.user) {
      try {
        const res = await apiRequest(`/submissions/${encodeURIComponent(sub.id)}/annotations`);
        const annos = res.data || [];
        $('sheetAnnoSub').textContent = `Episode ${sub.episode_id.slice(0, 12)} · ${annos.length} segment(s)`;
        renderTimelineBar($('sheetAnnoTimeline'), annos);
        $('sheetAnnoList').innerHTML = annos.length
          ? annos
              .map((a) => `
                <div style="display:flex; justify-content:space-between; align-items:center; gap:8px; padding:10px 0; border-bottom:1px solid var(--border-subtle); font-size:0.82rem;">
                  <div>
                    <strong>${escapeHtml(a.label)}</strong>
                    <span class="mono" style="color:var(--text-muted); margin-left:6px;">${a.start_time_ms}–${a.end_time_ms}ms</span>
                  </div>
                  <span class="badge ${a.source === 'HUMAN_VERIFIED' ? 'badge-human' : 'badge-ai'}">${escapeHtml(a.source)}</span>
                </div>
              `)
              .join('')
          : `<div class="panel-sub" style="padding:12px 0;">No annotations generated yet for this episode.</div>`;
        return;
      } catch {
        // Fallback below
      }
    }

    const sampleAnnos = [
      { label: 'reach_for_object', start_time_ms: 0, end_time_ms: 2800, source: 'AI_GENERATED' },
      { label: 'grasp_object', start_time_ms: 2800, end_time_ms: 5600, source: 'AI_GENERATED' },
      { label: 'transport_object', start_time_ms: 5600, end_time_ms: 9200, source: 'HUMAN_VERIFIED' },
      { label: 'place_object', start_time_ms: 9200, end_time_ms: 12000, source: 'HUMAN_VERIFIED' },
    ];
    $('sheetAnnoSub').textContent = 'Sample CV Motion Segmentation Preview';
    renderTimelineBar($('sheetAnnoTimeline'), sampleAnnos);
    $('sheetAnnoList').innerHTML = sampleAnnos
      .map((a) => `
        <div style="display:flex; justify-content:space-between; align-items:center; gap:8px; padding:10px 0; border-bottom:1px solid var(--border-subtle); font-size:0.82rem;">
          <div>
            <strong>${escapeHtml(a.label)}</strong>
            <span class="mono" style="color:var(--text-muted); margin-left:6px;">${a.start_time_ms}–${a.end_time_ms}ms</span>
          </div>
          <span class="badge ${a.source === 'HUMAN_VERIFIED' ? 'badge-human' : 'badge-ai'}">${escapeHtml(a.source)}</span>
        </div>
      `)
      .join('');
  }

  // ---------------------------------------------------------------------------
  // Overview & Health Telemetry
  // ---------------------------------------------------------------------------
  async function loadHealthProbe() {
    const dot = $('liveHealthDot');
    const txt = $('liveHealthText');
    try {
      const t0 = performance.now();
      const res = await fetch(`${API_BASE}/health/ready`);
      const ms = Math.round(performance.now() - t0);
      const json = await res.json();
      const info = json.data || {};
      const status = info.status || 'UNKNOWN';
      const dbBackend = info.database_backend || 'unknown';

      dot.className = 'status-dot' + (status === 'HEALTHY' ? '' : status === 'DEGRADED' ? ' warn' : ' err');
      txt.textContent = `${status} · ${dbBackend.toUpperCase()} · ${ms}ms`;

      $('kpiHealthStatus').textContent = status;
      $('kpiDbBackend').textContent = `DB Engine: ${dbBackend}`;

      const services = info.services || {};
      $('serviceHealthGrid').innerHTML = Object.entries(services)
        .map(([name, val]) => {
          const upper = String(val).toUpperCase();
          const cls = upper === 'UP' ? 'badge-up' : upper === 'DISABLED' ? 'badge-disabled' : upper === 'OFFLINE' ? 'badge-offline' : 'badge-down';
          return `
            <div class="panel" style="padding:12px; background:var(--bg-surface); display:flex; justify-content:space-between; align-items:center;">
              <span style="font-size:0.8rem; font-weight:600; text-transform:capitalize;">${escapeHtml(name.replace('_', ' '))}</span>
              <span class="badge ${cls}">${escapeHtml(val)}</span>
            </div>
          `;
        })
        .join('');
    } catch {
      dot.className = 'status-dot err';
      txt.textContent = 'API OFFLINE';
      $('kpiHealthStatus').textContent = 'OFFLINE';
    }
  }

  async function loadOverview() {
    startFeedCanvasLoop();
    await loadHealthProbe();
    if (!state.user) {
      $('kpiTasks').textContent = '—';
      $('kpiSubmissions').textContent = '—';
      $('kpiApprovedSub').textContent = 'Sign in to load live counts';
      $('kpiReviewQueue').textContent = '—';
      return;
    }

    try {
      const tasksRes = await apiRequest('/tasks?limit=100');
      state.tasks = tasksRes.data || [];
      $('kpiTasks').textContent = String(state.tasks.length);
      $('badge-tasks-count').textContent = String(state.tasks.length);
    } catch {
      $('kpiTasks').textContent = '—';
    }

    try {
      const subsRes = await apiRequest('/submissions?limit=100');
      const items = subsRes.data?.items || [];
      state.submissions = items;
      const approved = items.filter((s) => s.status === 'APPROVED').length;
      $('kpiSubmissions').textContent = String(subsRes.data?.total ?? items.length);
      $('kpiApprovedSub').textContent = `Approved episodes: ${approved}`;
      $('badge-subs-count').textContent = String(subsRes.data?.total ?? items.length);
    } catch {
      $('kpiSubmissions').textContent = '—';
    }

    if (state.user.role === 'REVIEWER' || state.user.role === 'ADMIN') {
      try {
        const qRes = await apiRequest('/reviews/queue');
        const q = qRes.data || [];
        $('kpiReviewQueue').textContent = String(q.length);
        $('badge-review-count').textContent = String(q.length);
      } catch {
        $('kpiReviewQueue').textContent = '—';
      }
    } else {
      $('kpiReviewQueue').textContent = 'RBAC';
    }

    updateFeedCardFromState();
  }

  // ---------------------------------------------------------------------------
  // Task Marketplace
  // ---------------------------------------------------------------------------
  async function loadTasks() {
    const grid = $('tasksGrid');
    if (!state.user) {
      grid.innerHTML = `<div class="panel" style="grid-column:1/-1;">Sign in to browse active robotics collection tasks.</div>`;
      return;
    }

    grid.innerHTML = `<div class="panel" style="grid-column:1/-1;">Loading active tasks...</div>`;
    try {
      const res = await apiRequest('/tasks?limit=100');
      state.tasks = res.data || [];
      $('badge-tasks-count').textContent = String(state.tasks.length);
      renderTaskFilters();
      renderTasksGrid();
    } catch (err) {
      grid.innerHTML = `<div class="panel" style="grid-column:1/-1; color:var(--rose);">${escapeHtml(err.message)}</div>`;
    }
  }

  function renderTaskFilters() {
    const cats = ['ALL', ...new Set(state.tasks.map((t) => t.category))];
    $('taskCategoryChips').innerHTML = cats
      .map((cat) => `<button class="chip ${state.selectedTaskCategory === cat ? 'active' : ''}" data-cat="${escapeHtml(cat)}">${escapeHtml(cat)}</button>`)
      .join('');
  }

  function renderTasksGrid() {
    const q = ($('taskSearchInput').value || '').trim().toLowerCase();
    const filtered = state.tasks.filter((t) => {
      const catOk = state.selectedTaskCategory === 'ALL' || t.category === state.selectedTaskCategory;
      const textOk = !q || t.title.toLowerCase().includes(q) || t.category.toLowerCase().includes(q) || t.description.toLowerCase().includes(q);
      return catOk && textOk;
    });

    if (!filtered.length) {
      $('tasksGrid').innerHTML = `<div class="panel" style="grid-column:1/-1;">No matching tasks found.</div>`;
      return;
    }

    $('tasksGrid').innerHTML = filtered
      .map((t) => `
        <div class="task-card">
          <div style="display:flex; justify-content:space-between; align-items:flex-start; gap:8px;">
            <span class="badge badge-processing">${escapeHtml(t.category)}</span>
            <span class="badge badge-approved">+${escapeHtml(t.reward_amount)} pts</span>
          </div>
          <div>
            <div style="font-size:1rem; font-weight:700; margin-bottom:4px;">${escapeHtml(t.title)}</div>
            <div style="font-size:0.8rem; color:var(--text-secondary); line-height:1.45;">${escapeHtml(t.description)}</div>
          </div>
          <div style="margin-top:auto; display:flex; justify-content:space-between; align-items:center; gap:8px; padding-top:10px; border-top:1px solid var(--border-subtle);">
            <span class="mono" style="font-size:0.72rem; color:var(--text-muted);">${escapeHtml(t.expected_duration_min)}–${escapeHtml(t.expected_duration_max)}s · v${escapeHtml(t.version)}</span>
            <button class="btn btn-primary btn-sm" data-open-task="${escapeHtml(t.id)}">Inspect &amp; Record</button>
          </div>
        </div>
      `)
      .join('');
  }

  async function openTaskDetailModal(taskId) {
    const task = state.tasks.find((t) => t.id === taskId);
    if (!task) return;
    state.selectedTask = task;

    $('taskDetailTitle').textContent = task.title;
    $('taskDetailCategory').textContent = `${task.category} · ID: ${task.id}`;
    $('taskDetailDescription').textContent = task.description;
    $('taskDetailInstructions').textContent = task.instructions_md;
    $('taskDetailMeta').innerHTML = `
      <span class="badge badge-processing">${escapeHtml(task.expected_duration_min)}–${escapeHtml(task.expected_duration_max)}s</span>
      <span class="badge badge-approved">+${escapeHtml(task.reward_amount)} pts</span>
      <span class="badge badge-draft">Checking quota...</span>
    `;
    openModal('modal-task-detail');

    try {
      const elig = await apiRequest(`/tasks/${encodeURIComponent(task.id)}/eligibility`);
      const d = elig.data;
      $('taskDetailMeta').innerHTML = `
        <span class="badge badge-processing">${escapeHtml(task.expected_duration_min)}–${escapeHtml(task.expected_duration_max)}s</span>
        <span class="badge badge-approved">+${escapeHtml(task.reward_amount)} pts</span>
        <span class="badge ${d.eligible ? 'badge-approved' : 'badge-rejected'}">
          ${d.eligible ? `Eligible (${d.remaining_submissions} slots left)` : escapeHtml(d.reason || 'Ineligible')}
        </span>
      `;
    } catch {
      // Ignore secondary probe failure
    }
  }

  async function handleCreateTask(e) {
    e.preventDefault();
    try {
      await apiRequest('/tasks', {
        method: 'POST',
        body: JSON.stringify({
          title: $('newTaskTitle').value.trim(),
          category: $('newTaskCategory').value.trim(),
          reward_amount: Number($('newTaskReward').value || 100),
          expected_duration_min: Number($('newTaskMinDur').value || 5),
          expected_duration_max: Number($('newTaskMaxDur').value || 60),
          max_submissions: Number($('newTaskMaxSubs').value || 500),
          description: $('newTaskDesc').value.trim(),
          instructions_md: $('newTaskMd').value,
        }),
      });
      closeModal('modal-create-task');
      showToast('Task published to marketplace.', 'success');
      loadTasks();
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  // ---------------------------------------------------------------------------
  // Capture & Direct-to-S3 Ingestion Studio
  // ---------------------------------------------------------------------------
  async function prepareCaptureTasks() {
    const sel = $('captureTaskSelect');
    if (!state.user) {
      sel.innerHTML = `<option value="">Sign in first</option>`;
      return;
    }
    if (!state.tasks.length) {
      try {
        const res = await apiRequest('/tasks?limit=100');
        state.tasks = res.data || [];
      } catch {
        state.tasks = [];
      }
    }
    sel.innerHTML = state.tasks.length
      ? state.tasks.map((t) => `<option value="${escapeHtml(t.id)}">${escapeHtml(t.title)} (${escapeHtml(t.expected_duration_min)}–${escapeHtml(t.expected_duration_max)}s)</option>`).join('')
      : `<option value="">No active tasks available</option>`;

    if (state.selectedTask) sel.value = state.selectedTask.id;
    updateUploadButtonState();
  }

  function stopCameraStream() {
    if (state.recTimer) {
      clearInterval(state.recTimer);
      state.recTimer = null;
    }
    if (state.simAnimId) {
      cancelAnimationFrame(state.simAnimId);
      state.simAnimId = null;
    }
    if (state.recorder && state.recorder.state === 'recording') {
      state.recorder.stop();
    }
    if (state.stream) {
      state.stream.getTracks().forEach((t) => t.stop());
      state.stream = null;
    }
  }

  async function enableCameraOrSimulator() {
    stopCameraStream();
    const video = $('studioVideo');
    const canvas = $('studioCanvas');

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment', width: { ideal: 1280 }, height: { ideal: 720 } },
        audio: false,
      });
      state.stream = stream;
      video.srcObject = stream;
      video.classList.remove('hidden');
      canvas.classList.add('hidden');
      $('hudStreamSource').textContent = 'SOURCE: LIVE WEBCAM';
      $('captureModeBadge').textContent = 'CAMERA READY';
      $('btnToggleRecord').disabled = false;
    } catch {
      video.classList.add('hidden');
      canvas.classList.remove('hidden');
      canvas.width = 1280;
      canvas.height = 720;
      const ctx = canvas.getContext('2d');
      let tick = 0;

      const draw = () => {
        tick++;
        ctx.fillStyle = '#14161b';
        ctx.fillRect(0, 0, canvas.width, canvas.height);
        ctx.fillStyle = '#1f222a';
        ctx.fillRect(120, 340, 1040, 340);

        const phase = (Math.sin(tick * 0.04) + 1) / 2;
        const x = 260 + phase * 680;
        const y = 460 - Math.sin(phase * Math.PI) * 140;

        ctx.strokeStyle = '#ff4d67';
        ctx.lineWidth = 3;
        ctx.strokeRect(x - 45, y - 55, 90, 110);

        ctx.fillStyle = '#ff4d67';
        ctx.beginPath();
        ctx.roundRect(x - 35, y - 45, 70, 90, 14);
        ctx.fill();

        ctx.fillStyle = '#ffffff';
        ctx.font = 'bold 20px monospace';
        ctx.fillText(`ROBOLENS SIMULATOR · FRAME ${tick}`, 44, 54);
        state.simAnimId = requestAnimationFrame(draw);
      };
      draw();

      state.stream = canvas.captureStream(30);
      $('hudStreamSource').textContent = 'SOURCE: CANVAS SIMULATOR';
      $('captureModeBadge').textContent = 'SIM READY';
      $('btnToggleRecord').disabled = false;
      showToast('Physical camera unavailable; running 720p Canvas Simulator.', 'info');
    }
  }

  async function setSelectedMedia(blob, fileName, mimeType) {
    state.mediaBlob = blob;
    state.mediaName = fileName;
    state.mediaMime = mimeType || 'video/webm';
    $('hudFileSize').textContent = formatBytes(blob.size);
    $('selectedMediaName').textContent = `${fileName} (${formatBytes(blob.size)})`;
    $('selectedMediaHash').textContent = 'Computing SHA-256...';
    const hash = await computeSha256Hex(blob);
    state.mediaSha256 = hash;
    $('selectedMediaHash').textContent = hash ? `SHA-256: ${hash}` : 'SHA-256: unavailable';
    updateUploadButtonState();
  }

  function updateUploadButtonState() {
    const canUpload = Boolean(
      state.user &&
      state.mediaBlob &&
      $('captureTaskSelect').value &&
      $('consentCheckbox').checked
    );
    $('btnSubmitUpload').disabled = !canUpload;
  }

  function toggleRecording() {
    const btn = $('btnToggleRecord');
    if (state.recorder && state.recorder.state === 'recording') {
      state.recorder.stop();
      clearInterval(state.recTimer);
      state.recTimer = null;
      btn.textContent = '● Start Recording';
      $('captureModeBadge').textContent = 'CAPTURED';
      return;
    }

    if (!state.stream) return;
    state.recordedChunks = [];
    const mimeType = MediaRecorder.isTypeSupported('video/webm;codecs=vp8') ? 'video/webm;codecs=vp8' : 'video/webm';
    const recorder = new MediaRecorder(state.stream, { mimeType });
    state.recorder = recorder;

    recorder.ondataavailable = (ev) => {
      if (ev.data && ev.data.size > 0) state.recordedChunks.push(ev.data);
    };
    recorder.onstop = async () => {
      const blob = new Blob(state.recordedChunks, { type: 'video/webm' });
      const ts = new Date().toISOString().replace(/[:.]/g, '-');
      await setSelectedMedia(blob, `robolens_${ts}.webm`, 'video/webm');
      showToast('Recording captured and SHA-256 hashed.', 'success');
    };

    recorder.start(250);
    state.recSeconds = 0;
    $('hudTimer').textContent = '00:00';
    btn.textContent = '■ Stop Recording';
    $('captureModeBadge').textContent = 'RECORDING';
    state.recTimer = setInterval(() => {
      state.recSeconds++;
      const mm = String(Math.floor(state.recSeconds / 60)).padStart(2, '0');
      const ss = String(state.recSeconds % 60).padStart(2, '0');
      $('hudTimer').textContent = `${mm}:${ss}`;
    }, 1000);
  }

  async function handleLocalVideoFile(ev) {
    const file = ev.target.files?.[0];
    if (!file) return;
    await setSelectedMedia(file, file.name, file.type || 'video/mp4');
    showToast(`Loaded ${file.name}`, 'success');
  }

  async function executeIngestionPipeline() {
    if (!state.user) {
      openModal('modal-auth');
      return;
    }
    const taskId = $('captureTaskSelect').value;
    if (!taskId || !state.mediaBlob) return;

    const btn = $('btnSubmitUpload');
    const fill = $('uploadProgressFill');
    const stageTxt = $('uploadStageText');
    const pctTxt = $('uploadPctText');
    btn.disabled = true;

    try {
      stageTxt.textContent = '1/4 Creating submission & consent record...';
      fill.style.width = '20%';
      pctTxt.textContent = '20%';

      const subRes = await apiRequest('/submissions', {
        method: 'POST',
        body: JSON.stringify({
          task_id: taskId,
          consent_agreed: true,
          policy_version: '1.0',
        }),
      });
      const subId = subRes.data.id;

      stageTxt.textContent = '2/4 Requesting presigned S3 upload session...';
      fill.style.width = '45%';
      pctTxt.textContent = '45%';

      const upRes = await apiRequest(`/submissions/${encodeURIComponent(subId)}/uploads`, {
        method: 'POST',
        body: JSON.stringify({
          file_name: state.mediaName || 'capture.mp4',
          file_size_bytes: Math.max(1, state.mediaBlob.size),
          mime_type: (state.mediaMime || 'video/mp4').split(';')[0],
          checksum_sha256: state.mediaSha256,
        }),
      });
      const { upload_id: uploadId, upload_url: uploadUrl } = upRes.data;

      stageTxt.textContent = '3/4 Uploading media to object storage...';
      fill.style.width = '75%';
      pctTxt.textContent = '75%';

      if (!uploadUrl.includes('presigned=mock')) {
        try {
          await fetch(uploadUrl, {
            method: 'PUT',
            headers: { 'Content-Type': (state.mediaMime || 'video/mp4').split(';')[0] },
            body: state.mediaBlob,
          });
        } catch {
          // Development S3 offline fallback
        }
      }

      stageTxt.textContent = '4/4 Finalizing upload & dispatching AI worker...';
      fill.style.width = '92%';
      pctTxt.textContent = '92%';

      await apiRequest(`/submissions/uploads/${encodeURIComponent(uploadId)}/complete`, {
        method: 'POST',
        body: JSON.stringify({
          checksum_sha256: state.mediaSha256,
          actual_file_size: state.mediaBlob.size,
        }),
      });

      fill.style.width = '100%';
      pctTxt.textContent = '100%';
      stageTxt.textContent = 'Ingested! Worker pipeline processing...';
      showToast('Submission uploaded and queued for CV pipeline.', 'success');
      pollSubmissionProcessing(subId);
    } catch (err) {
      stageTxt.textContent = `Error: ${err.message}`;
      showToast(err.message, 'error');
    } finally {
      updateUploadButtonState();
    }
  }

  function pollSubmissionProcessing(subId) {
    if (state.pollTimer) clearInterval(state.pollTimer);
    $('liveProcessingCard').classList.remove('hidden');

    const tick = async () => {
      try {
        const res = await apiRequest(`/submissions/${encodeURIComponent(subId)}/processing`);
        const p = res.data;
        $('liveProcBadge').textContent = p.status;
        $('liveProcBadge').className = badgeClassForStatus(p.status);
        $('liveProcStage').textContent = `Stage: ${p.current_stage} · Annotations: ${p.annotations_count}`;
        if (['APPROVED', 'IN_REVIEW', 'REJECTED', 'FAILED'].includes(p.status)) {
          clearInterval(state.pollTimer);
          state.pollTimer = null;
        }
      } catch {
        clearInterval(state.pollTimer);
        state.pollTimer = null;
      }
    };
    tick();
    state.pollTimer = setInterval(tick, 2500);
  }

  // ---------------------------------------------------------------------------
  // My Submissions & Provenance Inspector
  // ---------------------------------------------------------------------------
  async function loadSubmissions() {
    const tbody = $('submissionsTableBody');
    if (!state.user) {
      tbody.innerHTML = `<tr><td colspan="5">Sign in to view your submitted episodes.</td></tr>`;
      return;
    }

    tbody.innerHTML = `<tr><td colspan="5">Loading submissions...</td></tr>`;
    try {
      const res = await apiRequest('/submissions?limit=100');
      state.submissions = res.data?.items || [];
      $('badge-subs-count').textContent = String(res.data?.total ?? state.submissions.length);
      renderSubmissionsTable();
    } catch (err) {
      tbody.innerHTML = `<tr><td colspan="5" style="color:var(--rose);">${escapeHtml(err.message)}</td></tr>`;
    }
  }

  function renderSubmissionsTable() {
    const tbody = $('submissionsTableBody');
    const items = state.submissions.filter(
      (s) => state.selectedSubFilter === 'ALL' || s.status === state.selectedSubFilter
    );

    if (!items.length) {
      tbody.innerHTML = `<tr><td colspan="5" style="color:var(--text-muted);">No submissions matching filter "${escapeHtml(state.selectedSubFilter)}".</td></tr>`;
      return;
    }

    tbody.innerHTML = items
      .map((s) => `
        <tr>
          <td data-label="Episode" class="mono">${escapeHtml(s.episode_id.slice(0, 12))}...</td>
          <td data-label="Task" class="mono">${escapeHtml(s.task_id)}</td>
          <td data-label="Status"><span class="${badgeClassForStatus(s.status)}">${escapeHtml(s.status)}</span></td>
          <td data-label="Created" style="color:var(--text-secondary);">${escapeHtml(formatDate(s.created_at))}</td>
          <td data-label="Action">
            <button class="btn btn-sm" data-inspect-sub="${escapeHtml(s.id)}">Inspect Provenance</button>
          </td>
        </tr>
      `)
      .join('');
  }

  function renderTimelineBar(containerEl, annotations) {
    if (!annotations.length) {
      containerEl.innerHTML = `<div style="margin:auto; font-size:0.72rem; color:var(--text-muted);">No action segments recorded yet</div>`;
      return;
    }
    const maxEnd = Math.max(...annotations.map((a) => a.end_time_ms), 1);
    const colors = ['#ff4d67', '#ff758c', '#a855f7', '#10b981', '#f59e0b'];
    containerEl.innerHTML = annotations
      .map((a, idx) => {
        const widthPct = Math.max(8, ((a.end_time_ms - a.start_time_ms) / maxEnd) * 100);
        const bg = a.source === 'HUMAN_VERIFIED' ? '#059669' : colors[idx % colors.length];
        return `<div class="timeline-seg" style="width:${widthPct.toFixed(1)}%; background:${bg};" title="${escapeHtml(a.label)} (${a.start_time_ms}-${a.end_time_ms}ms · ${a.source})">${escapeHtml(a.label)}</div>`;
      })
      .join('');
  }

  async function openSubmissionDetail(subId) {
    state.activeSubmissionId = subId;
    $('subDetailId').textContent = `Submission ID: ${subId}`;
    openModal('modal-submission-detail');

    try {
      const [procRes, annoRes, revRes] = await Promise.all([
        apiRequest(`/submissions/${encodeURIComponent(subId)}/processing`),
        apiRequest(`/submissions/${encodeURIComponent(subId)}/annotations`),
        apiRequest(`/submissions/${encodeURIComponent(subId)}/reviews`),
      ]);
      const proc = procRes.data;
      const annos = annoRes.data || [];
      const revs = revRes.data || [];

      const stages = ['RECEIVE_VERIFY', 'AI_ANALYSIS', 'HUMAN_REVIEW', 'BUILD_DATASET'];
      const activeIdx = Math.max(0, stages.indexOf(proc.current_stage));
      $('subDetailStepper').innerHTML = stages
        .map((st, idx) => {
          const cls = idx < activeIdx || proc.status === 'APPROVED' ? 'done' : idx === activeIdx ? 'active' : '';
          return `<div class="pipe-step ${cls}"><div class="mono" style="font-weight:700;">${escapeHtml(st)}</div></div>`;
        })
        .join('');

      renderTimelineBar($('subDetailTimeline'), annos);

      $('subDetailAnnotations').innerHTML = annos.length
        ? annos
            .map((a) => `
              <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:6px; padding:8px 0; border-bottom:1px solid var(--border-subtle); font-size:0.8rem;">
                <div>
                  <strong>${escapeHtml(a.label)}</strong>
                  <span class="mono" style="color:var(--text-muted); margin-left:8px;">${a.start_time_ms}–${a.end_time_ms}ms</span>
                </div>
                <div style="display:flex; gap:6px; align-items:center;">
                  <span class="mono" style="font-size:0.72rem;">${a.confidence != null ? `${Math.round(a.confidence * 100)}%` : '100%'}</span>
                  <span class="badge ${a.source === 'HUMAN_VERIFIED' ? 'badge-human' : 'badge-ai'}">${escapeHtml(a.source)}</span>
                </div>
              </div>
            `)
            .join('')
        : `<div style="color:var(--text-muted); font-size:0.8rem;">No annotations generated yet.</div>`;

      $('subDetailReviews').innerHTML = revs.length
        ? `<strong>Review History:</strong> ${revs.map((r) => `${escapeHtml(r.decision)} (${escapeHtml(r.feedback_notes || r.rejection_reason || 'No notes')})`).join(' · ')}`
        : `Status: <strong>${escapeHtml(proc.status)}</strong>${proc.rejection_reason ? ` · Reason: ${escapeHtml(proc.rejection_reason)}` : ''}`;
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  // ---------------------------------------------------------------------------
  // QA Review Workbench (REVIEWER / ADMIN)
  // ---------------------------------------------------------------------------
  async function loadReviewQueue() {
    const tbody = $('reviewQueueBody');
    if (!state.user || !['REVIEWER', 'ADMIN'].includes(state.user.role)) {
      tbody.innerHTML = `<tr><td colspan="5" style="color:var(--amber);">QA Review Queue requires REVIEWER or ADMIN role. Click Sign In to switch persona.</td></tr>`;
      return;
    }

    try {
      const res = await apiRequest('/reviews/queue');
      state.reviewQueue = res.data || [];
      $('badge-review-count').textContent = String(state.reviewQueue.length);

      if (!state.reviewQueue.length) {
        tbody.innerHTML = `<tr><td colspan="5" style="color:var(--text-muted);">Review queue is empty.</td></tr>`;
        return;
      }

      tbody.innerHTML = state.reviewQueue
        .map((item) => `
          <tr>
            <td data-label="Task">${escapeHtml(item.task_title)}</td>
            <td data-label="Episode" class="mono">${escapeHtml(item.episode_id.slice(0, 10))}...</td>
            <td data-label="Status"><span class="${badgeClassForStatus(item.status)}">${escapeHtml(item.status)}</span></td>
            <td data-label="Annotations" class="mono">${escapeHtml(item.annotation_count)}</td>
            <td data-label="Action"><button class="btn btn-sm btn-primary" data-review-sub="${escapeHtml(item.submission_id)}">Inspect</button></td>
          </tr>
        `)
        .join('');
    } catch (err) {
      tbody.innerHTML = `<tr><td colspan="5" style="color:var(--rose);">${escapeHtml(err.message)}</td></tr>`;
    }
  }

  async function inspectReviewSubmission(subId) {
    state.selectedReviewSubId = subId;
    $('reviewSelectedLabel').textContent = `Submission: ${subId}`;
    $('reviewInspectorEmpty').classList.add('hidden');
    $('reviewInspectorBody').classList.remove('hidden');

    try {
      const res = await apiRequest(`/reviews/submissions/${encodeURIComponent(subId)}/annotations`);
      const annos = res.data || [];
      renderTimelineBar($('reviewTimelineBar'), annos);
      $('reviewAnnotationsList').innerHTML = annos.length
        ? annos
            .map((a) => `
              <div style="display:flex; justify-content:space-between; flex-wrap:wrap; gap:6px; padding:6px 0; border-bottom:1px solid var(--border-subtle); font-size:0.78rem;">
                <span><strong>${escapeHtml(a.label)}</strong> <span class="mono" style="color:var(--text-muted);">(${a.start_time_ms}–${a.end_time_ms}ms)</span></span>
                <span class="badge ${a.source === 'HUMAN_VERIFIED' ? 'badge-human' : 'badge-ai'}">${escapeHtml(a.source)}</span>
              </div>
            `)
            .join('')
        : `<div style="color:var(--text-muted); font-size:0.78rem;">No annotations yet.</div>`;
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function addHumanVerifiedAnnotation() {
    if (!state.selectedReviewSubId) return;
    const label = $('annoLabelInput').value.trim();
    const startMs = Number($('annoStartInput').value);
    const endMs = Number($('annoEndInput').value);
    if (!label || Number.isNaN(startMs) || Number.isNaN(endMs) || endMs <= startMs) {
      showToast('Enter a valid label and start_ms < end_ms.', 'error');
      return;
    }

    try {
      await apiRequest(`/reviews/submissions/${encodeURIComponent(state.selectedReviewSubId)}/annotations`, {
        method: 'POST',
        body: JSON.stringify({ label, start_time_ms: startMs, end_time_ms: endMs }),
      });
      $('annoLabelInput').value = '';
      showToast('HUMAN_VERIFIED annotation added.', 'success');
      inspectReviewSubmission(state.selectedReviewSubId);
      loadReviewQueue();
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function submitReviewDecision(decision) {
    if (!state.selectedReviewSubId) return;
    const notes = $('reviewNotesInput').value.trim();
    try {
      await apiRequest(`/reviews/submissions/${encodeURIComponent(state.selectedReviewSubId)}/reviews`, {
        method: 'POST',
        body: JSON.stringify({
          decision,
          rejection_reason: decision === 'REJECTED' ? (notes || 'Quality standards not met') : null,
          feedback_notes: notes || `Reviewed via QA Workbench (${decision})`,
        }),
      });
      showToast(`Submission ${decision}.`, 'success');
      $('reviewNotesInput').value = '';
      $('reviewInspectorBody').classList.add('hidden');
      $('reviewInspectorEmpty').classList.remove('hidden');
      state.selectedReviewSubId = null;
      loadReviewQueue();
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  // ---------------------------------------------------------------------------
  // Datasets & LeRobot / RLDS Exports
  // ---------------------------------------------------------------------------
  async function loadDatasets() {
    const grid = $('datasetsGrid');
    if (!state.user || !['ENTERPRISE', 'ADMIN'].includes(state.user.role)) {
      grid.innerHTML = `<div class="panel" style="grid-column:1/-1; color:var(--amber);">Datasets &amp; Exports require ENTERPRISE or ADMIN role. Click Sign In to switch to Enterprise Lab or Admin.</div>`;
      return;
    }

    try {
      const res = await apiRequest('/datasets');
      state.datasets = res.data || [];
      if (!state.datasets.length) {
        grid.innerHTML = `<div class="panel" style="grid-column:1/-1;">No datasets available.</div>`;
        return;
      }

      grid.innerHTML = state.datasets
        .map((ds) => `
          <div class="panel">
            <div class="panel-header">
              <div>
                <div class="panel-title">${escapeHtml(ds.name)}</div>
                <div class="panel-sub mono">${escapeHtml(ds.slug)} · ${escapeHtml(ds.license)}</div>
              </div>
              <span class="badge badge-approved">PUBLISHED</span>
            </div>
            <div style="font-size:0.82rem; color:var(--text-secondary); margin-bottom:14px; line-height:1.45;">${escapeHtml(ds.description)}</div>
            <div class="toolbar-group">
              <select class="select" style="flex:1 1 150px;" id="fmt-${escapeHtml(ds.id)}">
                <option value="LEROBOT">LEROBOT</option>
                <option value="RLDS">RLDS</option>
                <option value="JSON_MANIFEST">JSON_MANIFEST</option>
              </select>
              <button class="btn btn-primary btn-sm" data-export-ds="${escapeHtml(ds.id)}">Build &amp; Export Archive</button>
            </div>
          </div>
        `)
        .join('');
    } catch (err) {
      grid.innerHTML = `<div class="panel" style="grid-column:1/-1; color:var(--rose);">${escapeHtml(err.message)}</div>`;
    }
  }

  function renderExportReceipt(exp) {
    state.lastExportId = exp.export_id;
    $('exportReceiptPanel').classList.remove('hidden');
    $('exportReceiptMeta').textContent = `Format: ${exp.format} · Version: ${exp.version_tag}`;
    $('exportReceiptStatus').textContent = exp.status;
    $('exportReceiptId').textContent = exp.export_id;
    $('exportReceiptHash').textContent = exp.checksum_sha256 ? `${exp.checksum_sha256.slice(0, 20)}...` : '—';
    $('exportReceiptSize').textContent = `${formatBytes(exp.file_size_bytes || 0)} · ${exp.total_episodes ?? 0} episodes`;
    $('exportDownloadLink').href = exp.download_url || '#';
  }

  async function triggerDatasetExport(datasetId) {
    const fmt = $(`fmt-${datasetId}`)?.value || 'LEROBOT';
    try {
      const res = await apiRequest(`/datasets/${encodeURIComponent(datasetId)}/exports`, {
        method: 'POST',
        body: JSON.stringify({ format: fmt }),
      });
      renderExportReceipt(res.data);
      showToast(`Export ${fmt} built & persisted.`, 'success');
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  async function verifyPersistedExport() {
    if (!state.lastExportId) return;
    try {
      const res = await apiRequest(`/datasets/exports/${encodeURIComponent(state.lastExportId)}`);
      renderExportReceipt(res.data);
      showToast('Verified persisted DatasetExport record.', 'success');
    } catch (err) {
      showToast(err.message, 'error');
    }
  }

  // ---------------------------------------------------------------------------
  // Operations, Audit Logs & Prometheus Metrics
  // ---------------------------------------------------------------------------
  async function loadOpsAndAudit() {
    loadMetricsSnapshot();
    const tbody = $('auditTableBody');
    if (!state.user || state.user.role !== 'ADMIN') {
      tbody.innerHTML = `<tr><td colspan="5" style="color:var(--amber);">Audit log viewer requires ADMIN role.</td></tr>`;
      return;
    }

    const actionFilter = ($('auditActionFilter').value || '').trim();
    const qs = actionFilter ? `?action=${encodeURIComponent(actionFilter)}&limit=50` : '?limit=50';
    try {
      const res = await apiRequest(`/audit-logs${qs}`);
      const logs = res.data || [];
      tbody.innerHTML = logs.length
        ? logs
            .map((l) => `
              <tr>
                <td data-label="Timestamp" class="mono" style="font-size:0.74rem; color:var(--text-secondary);">${escapeHtml(formatDate(l.created_at))}</td>
                <td data-label="Action"><span class="badge badge-processing">${escapeHtml(l.action)}</span></td>
                <td data-label="Resource" class="mono" style="font-size:0.74rem;">${escapeHtml(l.resource_type)}:${escapeHtml((l.resource_id || '—').slice(0, 8))}</td>
                <td data-label="IP" class="mono" style="font-size:0.74rem;">${escapeHtml(l.ip_address || '—')}</td>
                <td data-label="Details" class="mono" style="font-size:0.72rem; color:var(--text-muted); max-width:260px; overflow:hidden; text-overflow:ellipsis; white-space:nowrap;">${escapeHtml(l.details_json || '—')}</td>
              </tr>
            `)
            .join('')
        : `<tr><td colspan="5" style="color:var(--text-muted);">No audit entries found.</td></tr>`;
    } catch (err) {
      tbody.innerHTML = `<tr><td colspan="5" style="color:var(--rose);">${escapeHtml(err.message)}</td></tr>`;
    }
  }

  async function loadMetricsSnapshot() {
    try {
      const res = await fetch('/metrics');
      $('metricsPreviewBox').textContent = await res.text();
    } catch {
      $('metricsPreviewBox').textContent = 'Could not load /metrics.';
    }
  }

  // ---------------------------------------------------------------------------
  // Event Wiring & Initialization
  // ---------------------------------------------------------------------------
  function bindEvents() {
    $('mobileMenuBtn')?.addEventListener('click', openDrawer);
    $('mobileDrawerCloseBtn')?.addEventListener('click', closeDrawer);
    $('sidebarBackdrop')?.addEventListener('click', closeDrawer);

    document.querySelectorAll('[data-view]').forEach((el) => {
      el.addEventListener('click', () => switchView(el.dataset.view));
    });
    document.querySelectorAll('[data-jump]').forEach((el) => {
      el.addEventListener('click', () => switchView(el.dataset.jump));
    });
    document.querySelectorAll('[data-close-modal]').forEach((el) => {
      el.addEventListener('click', () => closeModal(el.dataset.closeModal));
    });

    // Onboarding & Interests
    $('openOnboardingBtn')?.addEventListener('click', () => openOnboardingModal(false));
    $('heroOnboardingBtn')?.addEventListener('click', () => openOnboardingModal(false));
    $('openInterestsBtn')?.addEventListener('click', () => openOnboardingModal(true));

    $('onbSkipBtn')?.addEventListener('click', () => {
      $('onboardingSlidesWrap').classList.add('hidden');
      $('onboardingInterestsWrap').classList.remove('hidden');
      renderInterestChips();
    });
    $('onbNextBtn')?.addEventListener('click', () => {
      if (state.onbSlideIdx < ONBOARDING_SLIDES.length - 1) {
        state.onbSlideIdx++;
        renderOnboardingSlide();
      } else {
        $('onboardingSlidesWrap').classList.add('hidden');
        $('onboardingInterestsWrap').classList.remove('hidden');
        renderInterestChips();
      }
    });
    $('interestChipsGrid')?.addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-interest-key]');
      if (!btn) return;
      const k = btn.dataset.interestKey;
      if (state.interests.has(k)) state.interests.delete(k);
      else state.interests.add(k);
      renderInterestChips();
    });
    $('interestSkipBtn')?.addEventListener('click', () => closeModal('modal-onboarding'));
    $('interestContinueBtn')?.addEventListener('click', () => {
      localStorage.setItem(STORAGE_KEYS.interests, JSON.stringify([...state.interests]));
      closeModal('modal-onboarding');
      showToast('Robotics interests saved.', 'success');
      if (!state.user) openModal('modal-auth');
    });

    // Auth & Profile
    const openAuthOrProfile = () => {
      setAuthMode(state.user ? 'profile' : 'login');
      openModal('modal-auth');
    };
    $('sidebarUserCard')?.addEventListener('click', openAuthOrProfile);
    $('sidebarAuthBtn').addEventListener('click', () => { setAuthMode('login'); openModal('modal-auth'); });
    $('topbarAuthBtn').addEventListener('click', openAuthOrProfile);
    $('heroSignInBtn').addEventListener('click', () => { setAuthMode('login'); openModal('modal-auth'); });
    $('heroRegisterBtn').addEventListener('click', () => { setAuthMode('register'); openModal('modal-auth'); });
    $('mobileAuthTrigger').addEventListener('click', openAuthOrProfile);
    $('sidebarLogoutBtn').addEventListener('click', handleLogout);
    $('modalLogoutBtn')?.addEventListener('click', handleLogout);

    $('tabLoginBtn').addEventListener('click', () => setAuthMode('login'));
    $('tabRegisterBtn').addEventListener('click', () => setAuthMode('register'));
    $('tabProfileBtn')?.addEventListener('click', () => setAuthMode('profile'));
    $('authForm').addEventListener('submit', handleAuthSubmit);
    $('profileForm')?.addEventListener('submit', handleProfileSave);

    document.querySelectorAll('[data-demo-role]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const creds = DEMO_CREDENTIALS[btn.dataset.demoRole];
        if (!creds) return;
        setAuthMode('login');
        $('authEmail').value = creds.email;
        $('authPassword').value = creds.password;
      });
    });

    // Feed Action Rail & Bottom Sheets
    document.querySelectorAll('[data-feed-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.feedTab = btn.dataset.feedTab;
        document.querySelectorAll('[data-feed-tab]').forEach((b) => b.classList.toggle('active', b === btn));
        updateFeedCardFromState();
      });
    });
    $('railLikeBtn')?.addEventListener('click', () => {
      state.feedLiked = !state.feedLiked;
      state.feedLikes += state.feedLiked ? 1 : -1;
      $('railLikeBtn').classList.toggle('liked', state.feedLiked);
      $('railLikeCount').textContent = String(state.feedLikes);
    });
    $('railAnnoBtn')?.addEventListener('click', openFeedAnnotationsSheet);
    $('railExportBtn')?.addEventListener('click', () => openModal('modal-sheet-export'));
    $('railFlagBtn')?.addEventListener('click', () => openModal('modal-sheet-flag'));
    document.querySelectorAll('[data-quick-jump-export]').forEach((btn) => {
      btn.addEventListener('click', () => {
        closeModal('modal-sheet-export');
        switchView('datasets');
      });
    });
    $('btnCopyApiUrl')?.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(`${window.location.origin}/api/v1`);
        showToast('API base URL copied.', 'success');
      } catch {
        showToast(`${window.location.origin}/api/v1`, 'info');
      }
    });
    $('flagEpisodeForm')?.addEventListener('submit', (e) => {
      e.preventDefault();
      const reason = document.querySelector('input[name="flagReason"]:checked')?.value || 'Quality flag';
      closeModal('modal-sheet-flag');
      showToast(`Quality flag recorded: "${reason}"`, 'success');
    });

    $('toggleMobileFrameBtn').addEventListener('click', () => {
      $('workspaceContent').classList.toggle('mobile-sim');
    });

    $('refreshOverviewBtn').addEventListener('click', loadOverview);
    $('refreshTasksBtn').addEventListener('click', loadTasks);
    $('taskSearchInput').addEventListener('input', renderTasksGrid);
    $('taskCategoryChips').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-cat]');
      if (!btn) return;
      state.selectedTaskCategory = btn.dataset.cat;
      renderTaskFilters();
      renderTasksGrid();
    });

    $('tasksGrid').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-open-task]');
      if (btn) openTaskDetailModal(btn.dataset.openTask);
    });

    $('btnStartTaskCapture').addEventListener('click', () => {
      closeModal('modal-task-detail');
      switchView('capture');
    });

    $('openCreateTaskBtn').addEventListener('click', () => openModal('modal-create-task'));
    $('createTaskForm').addEventListener('submit', handleCreateTask);

    // Capture Studio
    $('btnStartCamera').addEventListener('click', enableCameraOrSimulator);
    $('btnToggleRecord').addEventListener('click', toggleRecording);
    $('localVideoFileInput').addEventListener('change', handleLocalVideoFile);
    $('consentCheckbox').addEventListener('change', updateUploadButtonState);
    $('captureTaskSelect').addEventListener('change', updateUploadButtonState);
    $('btnSubmitUpload').addEventListener('click', executeIngestionPipeline);

    // Submissions
    $('refreshSubmissionsBtn').addEventListener('click', loadSubmissions);
    $('submissionFilterChips').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-sub-filter]');
      if (!btn) return;
      state.selectedSubFilter = btn.dataset.subFilter;
      document.querySelectorAll('#submissionFilterChips .chip').forEach((c) => {
        c.classList.toggle('active', c.dataset.subFilter === state.selectedSubFilter);
      });
      renderSubmissionsTable();
    });
    $('submissionsTableBody').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-inspect-sub]');
      if (btn) openSubmissionDetail(btn.dataset.inspectSub);
    });
    $('btnRefreshSubDetail').addEventListener('click', () => {
      if (state.activeSubmissionId) openSubmissionDetail(state.activeSubmissionId);
    });

    // Review Workbench
    $('refreshReviewBtn').addEventListener('click', loadReviewQueue);
    $('reviewQueueBody').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-review-sub]');
      if (btn) inspectReviewSubmission(btn.dataset.reviewSub);
    });
    $('btnAddHumanAnno').addEventListener('click', addHumanVerifiedAnnotation);
    $('btnApproveSubmission').addEventListener('click', () => submitReviewDecision('APPROVED'));
    $('btnRejectSubmission').addEventListener('click', () => submitReviewDecision('REJECTED'));

    // Datasets & Exports
    $('refreshDatasetsBtn').addEventListener('click', loadDatasets);
    $('datasetsGrid').addEventListener('click', (ev) => {
      const btn = ev.target.closest('[data-export-ds]');
      if (btn) triggerDatasetExport(btn.dataset.exportDs);
    });
    $('btnVerifyExportStatus').addEventListener('click', verifyPersistedExport);

    // Audit & Metrics
    $('refreshAuditBtn').addEventListener('click', loadOpsAndAudit);
    $('refreshMetricsBtn').addEventListener('click', loadMetricsSnapshot);

    document.addEventListener('keydown', (ev) => {
      if (ev.key === 'Escape') {
        closeDrawer();
        document.querySelectorAll('.modal-backdrop.open').forEach((m) => m.classList.remove('open'));
      }
    });
    document.querySelectorAll('.modal-backdrop').forEach((backdrop) => {
      backdrop.addEventListener('click', (ev) => {
        if (ev.target === backdrop) backdrop.classList.remove('open');
      });
    });
  }

  window.addEventListener('DOMContentLoaded', async () => {
    bindEvents();
    await hydrateSession();
    await loadOverview();
  });
})();
