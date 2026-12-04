(() => {
  'use strict';

  const API_BASE = '/api/v1';
  const KEYS = {
    access: 'robolens_access_token',
    refresh: 'robolens_refresh_token',
    onbDone: 'robolens_onboarding_done',
    interests: 'robolens_interests',
    pin: 'robolens_pin',
    roleIntent: 'robolens_role_intent',
    birthday: 'robolens_birthday',
    nickname: 'robolens_nickname',
    phone: 'robolens_phone',
    country: 'robolens_country',
  };

  const DEMO_USERS = {
    contributor: { email: 'contributor@robolens.ai', password: 'ContributorPassword123!' },
    reviewer: { email: 'reviewer@robolens.ai', password: 'ReviewerPassword123!' },
    enterprise: { email: 'researcher@physical-ai.org', password: 'EnterprisePassword123!' },
    admin: { email: 'admin@robolens.ai', password: 'AdminPassword123!' },
  };

  const ONBOARDING_SLIDES = [
    {
      headline: 'Watch robotics actions from around the world',
      svg: `<svg width="210" height="190" viewBox="0 0 220 200" fill="none">
        <circle cx="110" cy="100" r="82" fill="#1F222A"/>
        <rect x="44" y="54" width="94" height="66" rx="14" fill="#2A2E39" stroke="#35383F" stroke-width="2"/>
        <circle cx="91" cy="87" r="18" fill="#FF4D67"/>
        <polygon points="86,79 101,87 86,95" fill="#fff"/>
        <circle cx="152" cy="70" r="16" fill="#FF637A"/>
        <path d="M134 128c4-22 16-32 28-32s22 10 26 32" fill="#FF4D67"/>
      </svg>`,
    },
    {
      headline: 'Record & verify actions with AI precision',
      svg: `<svg width="210" height="190" viewBox="0 0 220 200" fill="none">
        <circle cx="110" cy="100" r="82" fill="#1F222A"/>
        <rect x="52" y="58" width="116" height="84" rx="18" fill="#181A20" stroke="#FF4D67" stroke-width="2.5"/>
        <rect x="66" y="80" width="28" height="14" rx="7" fill="#FF4D67"/>
        <rect x="98" y="80" width="34" height="14" rx="7" fill="#FF758C"/>
        <rect x="136" y="80" width="20" height="14" rx="7" fill="#10B981"/>
        <circle cx="110" cy="116" r="9" fill="#FF4D67"/>
      </svg>`,
    },
    {
      headline: "Let's build & export Physical AI datasets now!",
      svg: `<svg width="210" height="190" viewBox="0 0 220 200" fill="none">
        <circle cx="110" cy="100" r="82" fill="#1F222A"/>
        <path d="M110 42 L162 70 V128 L110 156 L58 128 V70 Z" fill="#181A20" stroke="#FF4D67" stroke-width="3"/>
        <path d="M58 70 L110 98 L162 70 M110 98 V156" stroke="#FF4D67" stroke-width="2.5"/>
        <circle cx="110" cy="98" r="10" fill="#FF4D67"/>
      </svg>`,
    },
  ];

  const INTERESTS = [
    { key: 'tabletop_manipulation', label: 'Tabletop Pick & Place' },
    { key: 'household_manipulation', label: 'Kitchen & Drawer' },
    { key: 'precision_assembly', label: 'Precision Assembly' },
    { key: 'human_robot_collaboration', label: 'Tool Handover' },
    { key: 'deformable_object_manipulation', label: 'Deformable Cables' },
    { key: 'bimanual_tasks', label: 'Bimanual Tasks' },
    { key: 'cloth_folding', label: 'Cloth Folding' },
    { key: 'pouring_liquids', label: 'Pouring' },
    { key: 'doors_hinges', label: 'Doors & Hinges' },
    { key: 'object_sorting', label: 'Sorting' },
    { key: 'packing_kitting', label: 'Packing' },
    { key: 'egocentric_rgb', label: 'Egocentric RGB' },
    { key: 'warehouse', label: 'Warehouse' },
    { key: 'lab_bench', label: 'Lab Bench' },
    { key: 'electronics', label: 'Electronics' },
  ];

  const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  const state = {
    user: null,
    onbIndex: 0,
    interests: new Set(JSON.parse(localStorage.getItem(KEYS.interests) || '["tabletop_manipulation","precision_assembly"]')),
    roleChoice: localStorage.getItem(KEYS.roleIntent) || 'Contributor',
    bMonth: 11,
    bDay: 27,
    bYear: 1998,
    pin: '',
    otp: '',
    recoveryChannel: 'email',
    recoveryEmail: '',
    resetToken: '',
    otpTimerId: null,
    otpSeconds: 55,
    standaloneEdit: false,
    tasks: [],
    submissions: [],
    reviewQueue: [],
    feedIdx: 0,
    feedLiked: new Set(),
    feedSaved: new Set(),
    feedComments: {},
    feedAnimId: null,
    discoverCat: 'ALL',
    inboxMode: 'activity',
    selectedTask: null,
    reels: [],
    feedFilter: 'for_you',
    reelIdx: 0,
    feedUserPaused: false,
    muted: true,
    mySocialProfile: null,
    profileTab: 'posts',
    profileReels: [],
    notifications: [],
    lastViewedReelId: null,
    // TikTok Studio
    studioFilter: 'original',
    studioMusicTitle: 'Original Sound · ROBOLENS',
    studioSpeed: '1x',
    studioCountdownSec: 0,
    studioFlipped: false,
    studioCoverMs: 0,
    audioCtx: null,
    // Camera
    stream: null,
    recorder: null,
    abortRecording: false,
    chunks: [],
    recTimer: null,
    recSeconds: 0,
    simAnimId: null,
    mediaBlob: null,
    mediaName: null,
    mediaMime: 'video/mp4',
    mediaSha256: null,
  };

  function $(id) {
    return document.getElementById(id);
  }

  function escapeHtml(val) {
    if (val === null || val === undefined) return '';
    return String(val)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function toast(msg) {
    const el = $('mobileToast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(el._t);
    el._t = setTimeout(() => el.classList.remove('show'), 3400);
  }

  // ---------------------------------------------------------------------------
  // Screen & Tab Navigation
  // ---------------------------------------------------------------------------
  function showScreen(screenId) {
    document.querySelectorAll('.screen').forEach((s) => s.classList.remove('active'));
    $('app-main').classList.remove('active');
    stopCamera();

    if (screenId === 'app-main') {
      $('app-main').classList.add('active');
      loadAppData();
    } else {
      const v = $('feedVideoEl');
      if (v) v.pause();
      const el = $(screenId);
      if (el) el.classList.add('active');
    }
  }

  function switchTab(tabName) {
    document.querySelectorAll('.tab-pane').forEach((p) => p.classList.toggle('active', p.id === `tab-${tabName}`));
    document.querySelectorAll('.tab-btn[data-tab]').forEach((b) => b.classList.toggle('active', b.dataset.tab === tabName));

    const v = $('feedVideoEl');
    if (tabName === 'home') {
      if (v && v.src) v.play().catch(() => {});
      if (!state.reels.length) loadReelsFeed();
    } else if (v) {
      v.pause();
    }
    if (tabName === 'discover') { loadReelsFeed().then(renderDiscover); }
    if (tabName === 'inbox') loadInbox();
    if (tabName === 'profile') renderProfileTab();
  }

  function openSheet(id) {
    $(id)?.classList.add('open');
  }

  function closeSheet(id) {
    $(id)?.classList.remove('open');
  }

  function showCongrats(message, nextCallback) {
    $('congratsMessage').textContent = message;
    openSheet('sheet-congrats');
    setTimeout(() => {
      closeSheet('sheet-congrats');
      nextCallback();
    }, 1500);
  }

  // ---------------------------------------------------------------------------
  // API Client with Automatic Refresh Token Rotation
  // ---------------------------------------------------------------------------
  function getToken() {
    return localStorage.getItem(KEYS.access);
  }

  function saveTokens(access, refresh) {
    if (access) localStorage.setItem(KEYS.access, access);
    if (refresh) localStorage.setItem(KEYS.refresh, refresh);
  }

  function clearTokens() {
    localStorage.removeItem(KEYS.access);
    localStorage.removeItem(KEYS.refresh);
  }

  let refreshPromise = null;
  async function tryRefreshSession() {
    const rt = localStorage.getItem(KEYS.refresh);
    if (!rt) return false;
    if (refreshPromise) return refreshPromise;
    refreshPromise = (async () => {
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
        refreshPromise = null;
      }
    })();
    return refreshPromise;
  }

  async function apiRequest(path, options = {}, retry = true) {
    const headers = Object.assign({}, options.headers || {});
    const token = getToken();
    if (token && !headers['Authorization']) {
      headers['Authorization'] = `Bearer ${token}`;
    }
    if (options.body && !(options.body instanceof URLSearchParams) && !headers['Content-Type']) {
      headers['Content-Type'] = 'application/json';
    }

    const res = await fetch(`${API_BASE}${path}`, { ...options, headers });
    if (res.status === 401 && retry && localStorage.getItem(KEYS.refresh)) {
      if (await tryRefreshSession()) return apiRequest(path, options, false);
    }

    const text = await res.text();
    let json = null;
    try { json = text ? JSON.parse(text) : null; } catch { json = null; }
    if (!res.ok) {
      const msg = json?.error?.message || json?.detail || `HTTP ${res.status}`;
      throw new Error(msg);
    }
    return json;
  }

  // ---------------------------------------------------------------------------
  // Onboarding, Interests, Birthday Wheel, Keypads
  // ---------------------------------------------------------------------------
  function renderOnboardingSlide() {
    const s = ONBOARDING_SLIDES[state.onbIndex] || ONBOARDING_SLIDES[0];
    $('onbArtBox').innerHTML = s.svg;
    $('onbHeadline').textContent = s.headline;
    $('onbDots').innerHTML = ONBOARDING_SLIDES
      .map((_, i) => `<span class="onb-dot ${i === state.onbIndex ? 'active' : ''}"></span>`)
      .join('');
    $('onbNextBtn').textContent = state.onbIndex >= ONBOARDING_SLIDES.length - 1 ? 'Get Started' : 'Next';
  }

  function renderInterests() {
    $('interestGrid').innerHTML = INTERESTS
      .map((item) => {
        const active = state.interests.has(item.key);
        return `<button type="button" class="interest-pill ${active ? 'active' : ''}" data-int-key="${escapeHtml(item.key)}">${escapeHtml(item.label)}</button>`;
      })
      .join('');
  }

  function initBirthdayWheel() {
    const mCol = $('wheelMonth');
    const dCol = $('wheelDay');
    const yCol = $('wheelYear');

    mCol.innerHTML = MONTHS.map((m, i) => `<div class="wheel-item ${i === state.bMonth ? 'active' : ''}" data-m="${i}">${m}</div>`).join('');
    dCol.innerHTML = Array.from({ length: 31 }, (_, i) => `<div class="wheel-item ${i + 1 === state.bDay ? 'active' : ''}" data-d="${i + 1}">${i + 1}</div>`).join('');
    yCol.innerHTML = Array.from({ length: 50 }, (_, i) => {
      const yr = 1965 + i;
      return `<div class="wheel-item ${yr === state.bYear ? 'active' : ''}" data-y="${yr}">${yr}</div>`;
    }).join('');

    const syncPreview = () => {
      $('birthdayPreviewInput').value = `${MONTHS[state.bMonth]} ${state.bDay}, ${state.bYear}`;
      mCol.querySelectorAll('.wheel-item').forEach((el) => el.classList.toggle('active', Number(el.dataset.m) === state.bMonth));
      dCol.querySelectorAll('.wheel-item').forEach((el) => el.classList.toggle('active', Number(el.dataset.d) === state.bDay));
      yCol.querySelectorAll('.wheel-item').forEach((el) => el.classList.toggle('active', Number(el.dataset.y) === state.bYear));
    };

    mCol.addEventListener('click', (e) => {
      const item = e.target.closest('[data-m]');
      if (item) {
        state.bMonth = Number(item.dataset.m);
        mCol.scrollTo({ top: state.bMonth * 54, behavior: 'smooth' });
        syncPreview();
      }
    });
    dCol.addEventListener('click', (e) => {
      const item = e.target.closest('[data-d]');
      if (item) {
        state.bDay = Number(item.dataset.d);
        dCol.scrollTo({ top: (state.bDay - 1) * 54, behavior: 'smooth' });
        syncPreview();
      }
    });
    yCol.addEventListener('click', (e) => {
      const item = e.target.closest('[data-y]');
      if (item) {
        state.bYear = Number(item.dataset.y);
        yCol.scrollTo({ top: (state.bYear - 1965) * 54, behavior: 'smooth' });
        syncPreview();
      }
    });

    let mScrollTimer = null;
    mCol.addEventListener('scroll', () => {
      clearTimeout(mScrollTimer);
      mScrollTimer = setTimeout(() => {
        const idx = Math.max(0, Math.min(MONTHS.length - 1, Math.round(mCol.scrollTop / 54)));
        if (idx !== state.bMonth) { state.bMonth = idx; syncPreview(); }
      }, 60);
    }, { passive: true });
    let dScrollTimer = null;
    dCol.addEventListener('scroll', () => {
      clearTimeout(dScrollTimer);
      dScrollTimer = setTimeout(() => {
        const day = Math.max(1, Math.min(31, Math.round(dCol.scrollTop / 54) + 1));
        if (day !== state.bDay) { state.bDay = day; syncPreview(); }
      }, 60);
    }, { passive: true });
    let yScrollTimer = null;
    yCol.addEventListener('scroll', () => {
      clearTimeout(yScrollTimer);
      yScrollTimer = setTimeout(() => {
        const yr = Math.max(1965, Math.min(2014, 1965 + Math.round(yCol.scrollTop / 54)));
        if (yr !== state.bYear) { state.bYear = yr; syncPreview(); }
      }, 60);
    }, { passive: true });

    mCol.scrollTop = state.bMonth * 54;
    dCol.scrollTop = (state.bDay - 1) * 54;
    yCol.scrollTop = (state.bYear - 1965) * 54;
    syncPreview();
  }

  function renderCodeBoxes(rowId, val, mask = false) {
    const boxes = $(rowId).querySelectorAll('.code-box');
    boxes.forEach((box, idx) => {
      const hasChar = idx < val.length;
      const isCurrent = idx === val.length;
      box.classList.toggle('active', isCurrent);
      box.textContent = hasChar ? (mask ? '●' : val[idx]) : '';
    });
  }

  function buildKeypads() {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '⌫'];
    document.querySelectorAll('.num-keypad').forEach((pad) => {
      const mode = pad.dataset.keypad;
      pad.innerHTML = keys.map((k) => `<button type="button" class="keypad-key" data-key="${k}">${k}</button>`).join('');
      pad.addEventListener('click', (e) => {
        const btn = e.target.closest('[data-key]');
        if (!btn) return;
        const k = btn.dataset.key;
        if (mode === 'pin') {
          if (k === '⌫') state.pin = state.pin.slice(0, -1);
          else if (k !== '*' && state.pin.length < 4) state.pin += k;
          renderCodeBoxes('pinBoxesRow', state.pin, true);
        } else if (mode === 'otp') {
          if (k === '⌫') state.otp = state.otp.slice(0, -1);
          else if (k !== '*' && state.otp.length < 4) state.otp += k;
          renderCodeBoxes('otpBoxesRow', state.otp, false);
        }
      });
    });

    document.addEventListener('keydown', (e) => {
      if (['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement?.tagName)) return;
      const onPin = $('screen-create-pin')?.classList.contains('active');
      const onOtp = $('screen-forgot-otp')?.classList.contains('active');
      if (!onPin && !onOtp) return;

      if (/^[0-9]$/.test(e.key)) {
        e.preventDefault();
        if (onPin && state.pin.length < 4) {
          state.pin += e.key;
          renderCodeBoxes('pinBoxesRow', state.pin, true);
        } else if (onOtp && state.otp.length < 4) {
          state.otp += e.key;
          renderCodeBoxes('otpBoxesRow', state.otp, false);
        }
      } else if (e.key === 'Backspace') {
        e.preventDefault();
        if (onPin) {
          state.pin = state.pin.slice(0, -1);
          renderCodeBoxes('pinBoxesRow', state.pin, true);
        } else if (onOtp) {
          state.otp = state.otp.slice(0, -1);
          renderCodeBoxes('otpBoxesRow', state.otp, false);
        }
      } else if (e.key === 'Enter') {
        e.preventDefault();
        if (onPin) $('pinContinueBtn')?.click();
        else if (onOtp) $('otpVerifyBtn')?.click();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Auth, Profile & Password Recovery
  // ---------------------------------------------------------------------------
  async function hydrateUser() {
    if (!getToken()) {
      state.user = null;
      return false;
    }
    try {
      const res = await apiRequest('/auth/users/me');
      state.user = res.data;
      return true;
    } catch {
      clearTokens();
      state.user = null;
      return false;
    }
  }

  async function loginWithCredentials(email, password, nextScreen = 'app-main') {
    const form = new URLSearchParams();
    form.set('username', email);
    form.set('password', password);
    const res = await apiRequest('/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: form,
    }, false);
    saveTokens(res.data.access_token, res.data.refresh_token);
    await hydrateUser();
    if (nextScreen === 'app-main') {
      showScreen('app-main');
      switchTab('home');
    } else {
      prefillProfileForm();
      showScreen(nextScreen);
    }
  }

  function prefillProfileForm() {
    $('profFullName').value = state.user?.full_name || '';
    $('profEmail').value = state.user?.email || '';
    $('profNickname').value = localStorage.getItem(KEYS.nickname) || '';
    $('profPhone').value = localStorage.getItem(KEYS.phone) || '';
    $('profCountry').value = localStorage.getItem(KEYS.country) || 'India';
    const initial = (state.user?.full_name || state.user?.email || 'R')[0].toUpperCase();
    $('fillAvatarCircle').textContent = initial;
  }

  function startOtpCountdown() {
    clearInterval(state.otpTimerId);
    state.otpSeconds = 55;
    $('otpResendBtn').textContent = `${state.otpSeconds} s`;
    state.otpTimerId = setInterval(() => {
      state.otpSeconds = Math.max(0, state.otpSeconds - 1);
      $('otpResendBtn').textContent = state.otpSeconds > 0 ? `${state.otpSeconds} s` : 'Resend now';
      if (state.otpSeconds === 0) clearInterval(state.otpTimerId);
    }, 1000);
  }

  // ---------------------------------------------------------------------------
  // Live Feed, Tasks, Capture, Inbox, Profile
  // ---------------------------------------------------------------------------
  async function loadAppData() {
    await Promise.all([loadReelsFeed(), loadTasks(), loadSubmissions()]);
    renderDiscover();
    updateFeedOverlay();
    renderProfileTab();
  }

  async function loadReelsFeed() {
    try {
      const q = encodeURIComponent(state.feedFilter || 'for_you');
      const res = await apiRequest(`/reels/feed?tab=${q}&limit=30`, {}, Boolean(getToken()));
      state.reels = res.data || [];
      const params = new URLSearchParams(window.location.search);
      const targetReel = params.get('reel');
      if (targetReel) {
        const hit = state.reels.findIndex((r) => r.id === targetReel);
        if (hit >= 0) state.reelIdx = hit;
      }
      if (state.reelIdx >= state.reels.length) state.reelIdx = 0;
      renderDiscover();
      updateFeedOverlay();
    } catch {
      // Fallback gracefully if offline
    }
  }

  async function ensureCreatorSession() {
    if (state.user && getToken()) return true;
    const creds = DEMO_USERS.contributor;
    try {
      await loginWithCredentials(creds.email, creds.password, null);
      return true;
    } catch {
      try {
        await apiRequest('/auth/register', {
          method: 'POST',
          body: JSON.stringify({
            email: creds.email,
            password: creds.password,
            full_name: 'ROBOLENS Creator',
          }),
        }, false);
        await loginWithCredentials(creds.email, creds.password, null);
        return true;
      } catch {
        return false;
      }
    }
  }

  async function loadTasks() {
    if (!state.user) {
      if (!state.tasks.length) state.tasks = [currentFeedTask()];
      return;
    }
    try {
      const res = await apiRequest('/tasks?limit=100');
      state.tasks = (res.data && res.data.length) ? res.data : [currentFeedTask()];
    } catch {
      if (!state.tasks.length) state.tasks = [currentFeedTask()];
    }
  }

  async function loadSubmissions() {
    if (!state.user) return;
    try {
      const res = await apiRequest('/submissions?limit=100');
      state.submissions = res.data?.items || [];
    } catch {
      state.submissions = [];
    }
  }

  function startFeedCanvas() {
    const canvas = $('feedCanvas');
    if (!canvas || state.feedAnimId) return;
    const ctx = canvas.getContext('2d');
    let t = 0;

    const loop = () => {
      if (!$('app-main').classList.contains('active')) {
        state.feedAnimId = null;
        return;
      }
      const w = (canvas.width = canvas.clientWidth || 393);
      const h = (canvas.height = canvas.clientHeight || 720);
      t += 0.025;

      ctx.fillStyle = '#14161B';
      ctx.fillRect(0, 0, w, h);

      ctx.strokeStyle = 'rgba(255,255,255,0.04)';
      for (let x = 0; x < w; x += 44) {
        ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke();
      }
      for (let y = 0; y < h; y += 44) {
        ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke();
      }

      ctx.fillStyle = '#1F222A';
      ctx.beginPath();
      ctx.roundRect(w * 0.08, h * 0.42, w * 0.84, h * 0.28, 22);
      ctx.fill();

      ctx.strokeStyle = 'rgba(16,185,129,0.6)';
      ctx.lineWidth = 2;
      ctx.strokeRect(w * 0.62, h * 0.5, 84, 54);

      const phase = (Math.sin(t + state.feedIdx) + 1) / 2;
      const ox = w * 0.24 + phase * (w * 0.44);
      const oy = h * 0.54 - Math.sin(phase * Math.PI) * (h * 0.14);

      ctx.fillStyle = '#FF4D67';
      ctx.beginPath();
      ctx.roundRect(ox - 24, oy - 30, 48, 60, 14);
      ctx.fill();

      ctx.strokeStyle = '#FF637A';
      ctx.strokeRect(ox - 34, oy - 40, 68, 80);

      state.feedAnimId = requestAnimationFrame(loop);
    };
    loop();
  }

  function currentFeedTask() {
    if (state.tasks.length) {
      return state.tasks[state.feedIdx % state.tasks.length];
    }
    return {
      id: 'task_cup_manipulation_v1',
      title: 'Tabletop Cup Pick & Place',
      category: 'tabletop_manipulation',
      description: 'Pick up cup from table, rotate 90°, and place gently into tray.',
      instructions_md: 'Frame 30° from above. Keep cup and hand visible.',
      expected_duration_min: 8,
      expected_duration_max: 35,
      reward_amount: 150,
    };
  }

  function currentReel() {
    if (state.reels.length) {
      const len = state.reels.length;
      const idx = ((state.reelIdx % len) + len) % len;
      return state.reels[idx];
    }
    return null;
  }

  function formatCompactCount(n) {
    const num = Number(n || 0);
    if (num >= 1000000) return `${(num / 1000000).toFixed(1)}M`;
    if (num >= 1000) return `${(num / 1000).toFixed(1)}K`;
    return String(num);
  }

  function updateSoundButtonIcon() {
    $('feedSoundSvgMuted')?.classList.toggle('hidden', !state.muted);
    $('feedSoundSvgOn')?.classList.toggle('hidden', state.muted);
  }

  function updateFeedOverlay() {
    const reel = currentReel();
    const videoEl = $('feedVideoEl');
    const canvasEl = $('feedCanvas');

    if (!reel) {
      if (videoEl) { videoEl.pause(); videoEl.removeAttribute('src'); videoEl.classList.add('hidden'); }
      if (canvasEl) { canvasEl.classList.remove('hidden'); startFeedCanvas(); }
      const task = currentFeedTask();
      $('feedCreatorName').textContent = state.feedFilter === 'following' ? 'No following reels yet' : '@robolens_lab';
      $('feedCreatorAvatar').textContent = 'R';
      $('feedFollowBtn').classList.add('hidden');
      $('feedEpisodeDesc').textContent = state.feedFilter === 'following'
        ? 'Follow creators on For You to see their Reels here!'
        : task.description;
      $('feedHashtags').textContent = '#robotics #robolens';
      $('feedMusicLabel').textContent = 'ROBOLENS Original';
      updateSoundButtonIcon();
      return;
    }

    if (canvasEl) canvasEl.classList.add('hidden');
    if (videoEl) {
      const preset = reel.filter_preset || 'original';
      videoEl.className = `feed-video filter-${preset}`;
      videoEl.muted = state.muted;
      const spd = parseFloat(String(reel.speed || '1x').replace('x', '')) || 1;
      videoEl.playbackRate = spd;
      const isNewReel = videoEl.getAttribute('data-reel-id') !== reel.id;
      if (isNewReel) {
        state.feedUserPaused = false;
        videoEl.setAttribute('data-reel-id', reel.id);
        videoEl.src = reel.video_url;
        videoEl.load();
      }
      if ($('app-main').classList.contains('active') && $('tab-home').classList.contains('active')) {
        if (!state.feedUserPaused) {
          videoEl.play().catch(() => {});
          $('feedPlayBadge')?.classList.add('hidden');
        } else {
          videoEl.pause();
          $('feedPlayBadge')?.classList.remove('hidden');
        }
      }
    }

    if (state.lastViewedReelId !== reel.id) {
      state.lastViewedReelId = reel.id;
      fetch(`${API_BASE}/reels/${encodeURIComponent(reel.id)}/view`, { method: 'POST' }).catch(() => {});
    }

    const creator = reel.creator || {};
    const uname = creator.username || 'creator';
    $('feedCreatorName').textContent = `@${uname}`;
    $('feedCreatorAvatar').textContent = (creator.full_name || uname || 'R')[0].toUpperCase();
    $('feedEpisodeDesc').textContent = reel.caption || 'Real-world action reel';
    $('feedHashtags').textContent = (reel.hashtags || []).map((t) => `#${t}`).join(' ') || '#robotics';
    $('feedMusicLabel').textContent = reel.music_title || 'Original Sound · ROBOLENS';

    const followBtn = $('feedFollowBtn');
    if (followBtn) {
      const isMe = state.user && creator.user_id === state.user.id;
      followBtn.classList.toggle('hidden', Boolean(isMe));
      followBtn.textContent = creator.is_following ? '✓' : '+';
      followBtn.classList.toggle('following', Boolean(creator.is_following));
    }

    $('railLikeBtn').classList.toggle('liked', Boolean(reel.is_liked));
    $('railLikeTxt').textContent = formatCompactCount(reel.likes_count);
    $('railCommentTxt').textContent = formatCompactCount(reel.comments_count);
    $('railSaveBtn').classList.toggle('saved', Boolean(reel.is_saved));
    $('railSaveTxt').textContent = formatCompactCount(reel.saves_count);
    $('railShareTxt').textContent = reel.shares_count ? formatCompactCount(reel.shares_count) : 'Share';
    updateSoundButtonIcon();
  }

  async function openCommentsSheet() {
    const reel = currentReel();
    if (!reel) return;
    $('commentsSheetTitle').textContent = `${reel.comments_count || 0} Comments`;
    $('commentsSheetList').innerHTML = `<p class="sub-copy">Loading comments...</p>`;
    openSheet('sheet-comments');

    try {
      const res = await apiRequest(`/reels/${encodeURIComponent(reel.id)}/comments`, {}, false);
      const list = res.data || [];
      $('commentsSheetTitle').textContent = `${list.length} Comments`;
      $('commentsSheetList').innerHTML = list.length
        ? list
            .map((c) => `
              <div style="display:flex; gap:10px; padding:10px 0; border-bottom:1px solid var(--border);">
                <div class="profile-avatar-circle" style="width:32px; height:32px; font-size:0.78rem; flex-shrink:0;">${escapeHtml((c.username || 'U')[0].toUpperCase())}</div>
                <div style="flex:1; min-width:0;">
                  <div style="font-weight:700; font-size:0.8rem; color:var(--text-sec);">@${escapeHtml(c.username)}</div>
                  <div style="font-size:0.84rem; color:#fff; margin-top:2px;">${escapeHtml(c.body)}</div>
                </div>
              </div>
            `)
            .join('')
        : `<p class="sub-copy" style="text-align:center; padding:16px 0;">Be the first to comment!</p>`;
    } catch (e) {
      $('commentsSheetList').innerHTML = `<p class="sub-copy" style="color:var(--coral);">${escapeHtml(e.message)}</p>`;
    }
  }

  async function openMotionInspector(reel) {
    if (!reel) return;
    $('detailSheetTitle').textContent = '🤖 Robot Motion Capture Data';
    $('detailSheetBody').innerHTML = `<p class="sub-copy">Loading kinematics &amp; action trajectory...</p>`;
    openSheet('sheet-detail');

    try {
      const res = await apiRequest(`/reels/${encodeURIComponent(reel.id)}/motion`, {}, false);
      const m = res.data;
      const summary = m.summary || {};
      const phases = summary.action_phases || [];
      const traj = m.sample_trajectory || [];
      const maxE = Math.max(1, ...traj.map((p) => Number(p.motion_energy || 0)));

      $('detailSheetBody').innerHTML = `
        <div class="profile-stats-row" style="margin-bottom:12px;">
          <div><div class="stat-num" style="color:var(--emerald);">${m.robot_readiness_score}%</div><div class="stat-lbl">Robot Ready</div></div>
          <div><div class="stat-num">${m.motion_frames_count}</div><div class="stat-lbl">Traj Frames</div></div>
          <div><div class="stat-num">${m.fps}</div><div class="stat-lbl">FPS</div></div>
        </div>
        <div style="font-size:0.78rem; font-weight:700; margin-bottom:6px;">Motion Energy Curve (Hand/Body Velocity)</div>
        <div class="motion-bars" style="margin-bottom:12px;">
          ${traj.length ? traj.map((p) => {
            const h = Math.max(10, Math.round((Number(p.motion_energy || 0) / maxE) * 100));
            return `<div class="motion-bar" style="height:${h}%;" title="t=${p.t_ms}ms energy=${p.motion_energy}"></div>`;
          }).join('') : '<span class="sub-copy">No trajectory samples</span>'}
        </div>
        <div style="font-size:0.78rem; font-weight:700; margin-bottom:6px;">Segmented Action Phases</div>
        ${phases.map((p) => `
          <div style="display:flex; justify-content:space-between; padding:7px 0; border-bottom:1px solid var(--border); font-size:0.8rem;">
            <span>${escapeHtml(p.label)} (${p.start_time_ms}–${p.end_time_ms}ms)</span>
            <span class="status-pill status-approved">${Math.round((p.confidence || 0.85) * 100)}%</span>
          </div>
        `).join('')}
        ${m.trajectory_url ? `
          <a href="${escapeHtml(m.trajectory_url)}" download class="btn-coral" style="margin-top:14px; text-decoration:none; height:44px; font-size:0.84rem;">⬇ Download Robot Trajectory JSON</a>
        ` : ''}
      `;
    } catch (e) {
      $('detailSheetBody').innerHTML = `<p class="sub-copy" style="color:var(--coral);">${escapeHtml(e.message)}</p>`;
    }
  }

  async function openCreatorProfileSheet(userId) {
    $('detailSheetTitle').textContent = 'Creator Profile';
    $('detailSheetBody').innerHTML = `<p class="sub-copy">Loading profile...</p>`;
    openSheet('sheet-detail');
    try {
      const [profRes, vidsRes] = await Promise.all([
        apiRequest(`/reels/users/${encodeURIComponent(userId)}/profile`, {}, Boolean(getToken())),
        apiRequest(`/reels/users/${encodeURIComponent(userId)}/videos?tab=posts`, {}, Boolean(getToken())),
      ]);
      const p = profRes.data;
      const vids = vidsRes.data || [];
      const isMe = state.user && p.user_id === state.user.id;
      $('detailSheetTitle').textContent = `@${p.username}`;
      $('detailSheetBody').innerHTML = `
        <div style="text-align:center; margin-bottom:12px;">
          <div class="profile-avatar-circle" style="width:68px; height:68px; margin:0 auto 8px auto;">${escapeHtml((p.full_name || p.username)[0].toUpperCase())}</div>
          <div style="font-weight:800; font-size:1rem;">${escapeHtml(p.full_name || p.username)}</div>
          <div style="font-size:0.78rem; color:var(--text-sec); margin-top:4px;">${escapeHtml(p.bio || '')}</div>
        </div>
        <div class="profile-stats-row">
          <div><div class="stat-num">${p.following_count}</div><div class="stat-lbl">Following</div></div>
          <div><div class="stat-num" id="modalCreatorFollowers">${p.followers_count}</div><div class="stat-lbl">Followers</div></div>
          <div><div class="stat-num">${p.likes_received_count}</div><div class="stat-lbl">Likes</div></div>
        </div>
        ${!isMe ? `<button class="btn-coral" id="modalFollowBtn" style="height:40px; margin-bottom:12px;">${p.is_following ? 'Following' : '+ Follow Creator'}</button>` : ''}
        <div class="reel-grid-3">
          ${vids.map((r) => `
            <div class="reel-thumb-card" data-jump-reel="${escapeHtml(r.id)}">
              <img src="${escapeHtml(r.thumbnail_url || '/static/robolens-logo.png')}" alt="Reel">
              <div class="reel-thumb-overlay">▶ ${formatCompactCount(r.views_count)}</div>
            </div>
          `).join('')}
        </div>
      `;
      $('detailSheetBody').querySelectorAll('[data-jump-reel]').forEach((el) => {
        el.onclick = () => {
          closeSheet('sheet-detail');
          playReelById(el.dataset.jumpReel);
        };
      });
      const fb = $('modalFollowBtn');
      if (fb) {
        fb.onclick = async () => {
          if (!state.user) { closeSheet('sheet-detail'); showScreen('screen-lets-in'); toast('Sign in to follow creators.'); return; }
          const fr = await apiRequest(`/reels/users/${encodeURIComponent(userId)}/follow`, { method: 'POST' });
          fb.textContent = fr.data.is_following ? 'Following' : '+ Follow Creator';
          $('modalCreatorFollowers').textContent = fr.data.followers_count;
          loadReelsFeed();
        };
      }
    } catch (e) {
      $('detailSheetBody').innerHTML = `<p class="sub-copy" style="color:var(--coral);">${escapeHtml(e.message)}</p>`;
    }
  }

  function playReelById(reelId) {
    let idx = state.reels.findIndex((r) => r.id === reelId);
    if (idx === -1) {
      const fromProf = state.profileReels.find((r) => r.id === reelId);
      if (fromProf) { state.reels.unshift(fromProf); idx = 0; }
    }
    if (idx >= 0) state.reelIdx = idx;
    showScreen('app-main');
    switchTab('home');
    updateFeedOverlay();
  }

  function renderDiscover() {
    const cats = ['ALL', ...new Set(state.reels.map((r) => r.motion_category).filter(Boolean))];
    $('discoverFilterPills').innerHTML = cats
      .map((c) => `<button class="interest-pill ${state.discoverCat === c ? 'active' : ''}" data-dcat="${escapeHtml(c)}" style="padding:7px 14px; font-size:0.74rem;">${escapeHtml(c.replace(/_/g, ' '))}</button>`)
      .join('');

    const q = ($('discoverSearchInput').value || '').trim().toLowerCase();
    const list = state.reels.filter((r) => {
      const catOk = state.discoverCat === 'ALL' || r.motion_category === state.discoverCat;
      const text = `${r.caption} ${(r.hashtags || []).join(' ')} ${r.creator?.username || ''} ${r.motion_category}`.toLowerCase();
      return catOk && (!q || text.includes(q));
    });

    if (!list.length) {
      $('discoverTaskList').innerHTML = `<div class="m-card">No matching reels found.</div>`;
      return;
    }

    const groups = new Map();
    list.forEach((r) => {
      const key = r.motion_category || 'robotics_motion';
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(r);
    });

    $('discoverTaskList').innerHTML = [...groups.entries()]
      .map(([cat, items]) => {
        const totalViews = items.reduce((acc, it) => acc + Number(it.views_count || 0), 0);
        return `
          <div class="discover-group">
            <div class="discover-group-head">
              <div style="display:flex; align-items:center; gap:9px;">
                <div class="discover-hash-badge">#</div>
                <div>
                  <div style="font-weight:800; font-size:0.88rem; color:#fff;">#${escapeHtml(cat)}</div>
                  <div style="font-size:0.7rem; color:var(--text-muted);">Trending robot motion</div>
                </div>
              </div>
              <span class="discover-views-pill">${formatCompactCount(totalViews)} ›</span>
            </div>
            <div class="discover-3strip">
              ${items
                .slice(0, 6)
                .map((r) => `
                  <div class="reel-thumb-card" data-play-reel="${escapeHtml(r.id)}">
                    <img src="${escapeHtml(r.thumbnail_url || '/static/robolens-logo.png')}" alt="${escapeHtml(r.caption)}">
                    <div style="position:absolute; top:6px; left:6px; background:rgba(16,185,129,0.9); color:#042f2e; font-size:0.6rem; font-weight:800; padding:2px 6px; border-radius:999px;">🤖 ${Math.round(r.robot_readiness_score || 0)}%</div>
                    <div class="reel-thumb-overlay">▶ ${formatCompactCount(r.views_count)}</div>
                  </div>
                `)
                .join('')}
            </div>
          </div>
        `;
      })
      .join('');
  }

  function openTaskDetail(task) {
    state.selectedTask = task;
    $('tdCategory').textContent = String(task.category || '').toUpperCase();
    $('tdReward').textContent = `₹${task.reward_amount || 150}`;
    $('tdTitle').textContent = task.title;
    $('tdDesc').textContent = task.description;
    $('tdMeta').textContent = `Target Duration: ${task.expected_duration_min || 8}s – ${task.expected_duration_max || 35}s`;
    $('tdInstructions').textContent = task.instructions_md || 'Ensure clear lighting and steady framing.';
    showScreen('screen-task-detail');
  }

  async function loadInbox() {
    const box = $('inboxListContainer');
    if (state.inboxMode === 'activity') {
      if (!state.user) {
        box.innerHTML = `<div class="m-card" style="text-align:center; color:var(--text-muted);">Sign in to see Likes, Comments, Followers &amp; Robot Motion alerts.</div>`;
        return;
      }
      try {
        const res = await apiRequest('/reels/notifications/list');
        const notes = res.data || [];
        state.notifications = notes;
        box.innerHTML = notes.length
          ? `<div style="font-size:0.74rem; font-weight:700; color:var(--text-muted); margin-bottom:6px;">New</div>` +
            notes
              .map((n) => `
                <div class="activity-row">
                  <div style="display:flex; align-items:center; gap:10px; min-width:0; flex:1;">
                    <div class="profile-avatar-circle" style="width:40px; height:40px; font-size:0.86rem; flex-shrink:0;">${escapeHtml((n.actor_username || 'R')[0].toUpperCase())}</div>
                    <div style="min-width:0;">
                      <div style="font-size:0.82rem; font-weight:700; color:#fff; white-space:nowrap; overflow:hidden; text-overflow:ellipsis;">${escapeHtml(n.actor_username ? `@${n.actor_username}` : 'ROBOLENS Motion')}</div>
                      <div style="font-size:0.75rem; color:var(--text-muted);">${escapeHtml(n.message)}</div>
                    </div>
                  </div>
                  ${
                    n.reel_id
                      ? `<button type="button" class="activity-cta-btn" data-note-reel="${escapeHtml(n.reel_id)}">${n.type === 'MOTION_READY' ? 'View AI' : 'Watch'}</button>`
                      : `<span class="activity-cta-btn" style="background:rgba(255,77,103,0.18); color:var(--coral);">${escapeHtml(n.type)}</span>`
                  }
                </div>
              `)
              .join('')
          : `<div class="m-card" style="text-align:center; color:var(--text-muted);">No activity yet. Post a Reel or engage with creators!</div>`;
        apiRequest('/reels/notifications/read', { method: 'POST' }).catch(() => {});
      } catch (e) {
        box.innerHTML = `<div class="m-card" style="color:var(--coral);">${escapeHtml(e.message)}</div>`;
      }
      return;
    }
    if (state.inboxMode === 'mine') {
      await loadSubmissions();
      box.innerHTML = state.submissions.length
        ? state.submissions
            .map((s) => `
              <div class="m-card" data-sub-id="${escapeHtml(s.id)}" style="cursor:pointer;">
                <div style="display:flex; justify-content:space-between; align-items:center;">
                  <div>
                    <div style="font-weight:800;">Episode ${escapeHtml(s.episode_id.slice(0, 8))}</div>
                    <div style="font-size:0.76rem; color:var(--text-muted); margin-top:4px;">Task: ${escapeHtml(s.task_id)}</div>
                  </div>
                  <span class="status-pill status-${escapeHtml(s.status.toLowerCase())}">${escapeHtml(s.status)}</span>
                </div>
              </div>
            `)
            .join('')
        : `<div class="m-card" style="text-align:center; color:var(--text-muted);">No submissions yet. Tap + below to record!</div>`;
    } else {
      if (!state.user || !['REVIEWER', 'ADMIN'].includes(state.user.role)) {
        box.innerHTML = `<div class="m-card" style="color:var(--amber);">QA Review Queue requires REVIEWER or ADMIN account.</div>`;
        return;
      }
      try {
        const res = await apiRequest('/reviews/queue');
        state.reviewQueue = res.data || [];
        box.innerHTML = state.reviewQueue.length
          ? state.reviewQueue
              .map((q) => `
                <div class="m-card" data-qa-id="${escapeHtml(q.submission_id)}" style="cursor:pointer;">
                  <div style="display:flex; justify-content:space-between; align-items:center;">
                    <div>
                      <div style="font-weight:800;">${escapeHtml(q.task_title)}</div>
                      <div style="font-size:0.76rem; color:var(--text-muted); margin-top:4px;">${escapeHtml(q.annotation_count)} annotations</div>
                    </div>
                    <span class="status-pill status-${escapeHtml(q.status.toLowerCase())}">${escapeHtml(q.status)}</span>
                  </div>
                </div>
              `)
              .join('')
          : `<div class="m-card" style="color:var(--text-muted);">Review queue is empty.</div>`;
      } catch (e) {
        box.innerHTML = `<div class="m-card" style="color:var(--coral);">${escapeHtml(e.message)}</div>`;
      }
    }
  }

  async function inspectSubmissionSheet(subId, isQa = false) {
    $('detailSheetTitle').textContent = isQa ? 'QA Episode Review' : 'Episode Provenance';
    $('detailSheetBody').innerHTML = `<p class="sub-copy">Loading annotations...</p>`;
    openSheet('sheet-detail');

    try {
      const [procRes, annoRes] = await Promise.all([
        apiRequest(`/submissions/${encodeURIComponent(subId)}/processing`),
        apiRequest(`/submissions/${encodeURIComponent(subId)}/annotations`),
      ]);
      const p = procRes.data;
      const annos = annoRes.data || [];
      $('detailSheetBody').innerHTML = `
        <div style="margin-bottom:12px;">
          <span class="status-pill status-${escapeHtml(p.status.toLowerCase())}">${escapeHtml(p.status)}</span>
          <span style="font-size:0.78rem; color:var(--text-muted); margin-left:8px;">Stage: ${escapeHtml(p.current_stage)}</span>
        </div>
        ${
          annos.length
            ? annos
                .map((a) => `
                  <div style="display:flex; justify-content:space-between; padding:8px 0; border-bottom:1px solid var(--border); font-size:0.82rem;">
                    <span>${escapeHtml(a.label)} (${a.start_time_ms}–${a.end_time_ms}ms)</span>
                    <span class="status-pill ${a.source === 'HUMAN_VERIFIED' ? 'status-approved' : 'status-processing'}">${escapeHtml(a.source)}</span>
                  </div>
                `)
                .join('')
            : `<p class="sub-copy">No action segments generated yet.</p>`
        }
        ${
          isQa
            ? `<div class="dual-btn-row" style="margin-top:16px;">
                <button class="btn-secondary" id="qaRejectBtn">Reject</button>
                <button class="btn-coral" id="qaApproveBtn">Approve</button>
              </div>`
            : ''
        }
      `;
      if (isQa) {
        $('qaApproveBtn').onclick = () => submitQa(subId, 'APPROVED');
        $('qaRejectBtn').onclick = () => submitQa(subId, 'REJECTED');
      }
    } catch (e) {
      $('detailSheetBody').innerHTML = `<p class="sub-copy" style="color:var(--coral);">${escapeHtml(e.message)}</p>`;
    }
  }

  async function submitQa(subId, decision) {
    try {
      await apiRequest(`/reviews/submissions/${encodeURIComponent(subId)}/reviews`, {
        method: 'POST',
        body: JSON.stringify({
          decision,
          rejection_reason: decision === 'REJECTED' ? 'Quality criteria not met' : null,
          feedback_notes: `Reviewed via ROBOLENS Mobile App (${decision})`,
        }),
      });
      closeSheet('sheet-detail');
      toast(`Submission ${decision}`);
      loadInbox();
    } catch (e) {
      toast(e.message);
    }
  }

  async function renderProfileTab() {
    const name = state.user?.full_name || state.user?.email || 'Contributor';
    $('meFullName').textContent = `${name} ▾`;
    $('meEmailRole').textContent = state.user ? `${state.user.email} · ${state.user.role}` : 'Guest';
    $('meAvatarCircle').textContent = name[0].toUpperCase();

    if (!state.user) {
      $('meUsernameTop').textContent = '@guest';
      $('meBioText').textContent = 'Tap Edit profile or upload your first Reel!';
      $('meFollowingStat').textContent = '0';
      $('meFollowersStat').textContent = '0';
      $('meLikesStat').textContent = '0';
      $('meReelsGrid').innerHTML = `
        <div class="profile-empty-upload">
          <div style="font-size:2.1rem; margin-bottom:8px;">🎬</div>
          <div style="font-weight:700; color:#fff; margin-bottom:4px;">Share your first action reel</div>
          <div style="font-size:0.78rem; color:var(--text-muted); margin-bottom:14px;">Record or upload video — ROBOLENS captures robot motion automatically.</div>
          <button type="button" class="btn-coral" id="meEmptyUploadBtn" style="width:140px; height:40px; font-size:0.84rem; margin:0 auto;">Upload</button>
        </div>
      `;
      return;
    }

    try {
      const [profRes, vidsRes] = await Promise.all([
        apiRequest(`/reels/users/${encodeURIComponent(state.user.id)}/profile`),
        apiRequest(`/reels/users/${encodeURIComponent(state.user.id)}/videos?tab=${encodeURIComponent(state.profileTab)}`),
      ]);
      const p = profRes.data;
      state.mySocialProfile = p;
      state.profileReels = vidsRes.data || [];
      $('meUsernameTop').textContent = `@${p.username}`;
      $('meBioText').textContent = p.bio || 'Tap Edit profile to add bio';
      $('meFollowingStat').textContent = formatCompactCount(p.following_count);
      $('meFollowersStat').textContent = formatCompactCount(p.followers_count);
      $('meLikesStat').textContent = formatCompactCount(p.likes_received_count);

      $('meReelsGrid').innerHTML = state.profileReels.length
        ? state.profileReels
            .map((r) => `
              <div class="reel-thumb-card" data-prof-reel="${escapeHtml(r.id)}">
                <img src="${escapeHtml(r.thumbnail_url || '/static/robolens-logo.png')}" alt="Reel">
                <div class="reel-thumb-overlay">▶ ${formatCompactCount(r.views_count)}</div>
              </div>
            `)
            .join('')
        : `
          <div class="profile-empty-upload">
            <div style="font-size:2.1rem; margin-bottom:8px;">🎬</div>
            <div style="font-weight:700; color:#fff; margin-bottom:4px;">${state.profileTab === 'posts' ? 'Share a motion reel' : `No ${state.profileTab} reels yet`}</div>
            <div style="font-size:0.78rem; color:var(--text-muted); margin-bottom:14px;">Every video builds your creator feed &amp; robot motion dataset.</div>
            ${state.profileTab === 'posts' ? `<button type="button" class="btn-coral" id="meEmptyUploadBtn" style="width:140px; height:40px; font-size:0.84rem; margin:0 auto;">Upload</button>` : ''}
          </div>
        `;
    } catch {
      // Keep basic profile view on transient error
    }
  }

  // ---------------------------------------------------------------------------
  // Camera Capture & Direct-to-S3 Upload
  // ---------------------------------------------------------------------------
  async function startCameraStudio(task) {
    state.selectedTask = task || currentFeedTask();
    $('camTaskLabel').textContent = state.selectedTask.title || 'Record or Upload Motion Reel';
    showScreen('screen-capture');

    const v = $('camVideoEl');
    const c = $('camCanvasEl');

    // Immediately initialize canvas stream so Shutter works at 0ms even while camera permission prompts
    v.classList.add('hidden');
    c.classList.remove('hidden');
    c.width = 720;
    c.height = 1280;
    const ctx = c.getContext('2d');
    let tick = 0;
    const draw = () => {
      if (!$('screen-capture').classList.contains('active')) return;
      tick++;
      ctx.fillStyle = '#14161B';
      ctx.fillRect(0, 0, c.width, c.height);
      ctx.fillStyle = '#1F222A';
      ctx.fillRect(60, 560, 600, 420);
      const x = 160 + ((Math.sin(tick * 0.05) + 1) / 2) * 360;
      ctx.fillStyle = '#FF4D67';
      ctx.beginPath();
      ctx.roundRect(x, 660, 80, 96, 16);
      ctx.fill();
      state.simAnimId = requestAnimationFrame(draw);
    };
    draw();
    try {
      state.stream = c.captureStream(30);
    } catch {
      state.stream = null;
    }

    if (navigator.mediaDevices?.getUserMedia) {
      try {
        const camStream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: 'environment', width: { ideal: 1280 }, height: { ideal: 720 } },
          audio: false,
        });
        if (!$('screen-capture').classList.contains('active')) {
          camStream.getTracks().forEach((t) => t.stop());
          return;
        }
        cancelAnimationFrame(state.simAnimId);
        state.stream = camStream;
        v.srcObject = camStream;
        v.classList.remove('hidden');
        c.classList.add('hidden');
      } catch {
        // Keep ready canvas simulation stream
      }
    }
  }

  function stopCamera() {
    clearInterval(state.recTimer);
    cancelAnimationFrame(state.simAnimId);
    if (state.recorder && state.recorder.state === 'recording') {
      state.abortRecording = true;
      state.recorder.stop();
    }
    if (state.stream) {
      state.stream.getTracks().forEach((t) => t.stop());
      state.stream = null;
    }
    $('camShutterBtn')?.classList.remove('recording');
  }

  async function computeSha256(blob) {
    if (!window.crypto?.subtle) return 'a'.repeat(64);
    const buf = await blob.arrayBuffer();
    const digest = await window.crypto.subtle.digest('SHA-256', buf);
    return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, '0')).join('');
  }

  function toggleShutter() {
    const btn = $('camShutterBtn');
    if (state.recorder && state.recorder.state === 'recording') {
      state.abortRecording = false;
      state.recorder.stop();
      clearInterval(state.recTimer);
      btn.classList.remove('recording');
      return;
    }
    if (state.countdownBusy) return;
    if (!state.stream) {
      toast('Camera stream unavailable — tap Upload Video to pick a file.');
      return;
    }
    if (typeof MediaRecorder === 'undefined') {
      toast('Browser recording unsupported — tap Upload Video to pick a file.');
      return;
    }
    if (state.studioCountdownSec > 0) {
      state.countdownBusy = true;
      let rem = state.studioCountdownSec;
      const ov = $('camCountdownOverlay');
      if (ov) { ov.textContent = String(rem); ov.classList.remove('hidden'); }
      const cdTimer = setInterval(() => {
        rem--;
        if (rem <= 0) {
          clearInterval(cdTimer);
          ov?.classList.add('hidden');
          state.countdownBusy = false;
          beginMediaRecording();
        } else if (ov) {
          ov.textContent = String(rem);
        }
      }, 1000);
      return;
    }
    beginMediaRecording();
  }

  function beginMediaRecording() {
    const btn = $('camShutterBtn');
    state.abortRecording = false;
    state.chunks = [];
    const preferred = MediaRecorder.isTypeSupported?.('video/webm') ? 'video/webm' : 'video/mp4';
    let rec;
    try {
      rec = new MediaRecorder(state.stream, { mimeType: preferred });
    } catch {
      try {
        rec = new MediaRecorder(state.stream);
      } catch (err) {
        toast(`Could not start recorder: ${err.message}. Use Upload Video.`);
        return;
      }
    }
    const actualMime = rec.mimeType || preferred || 'video/webm';
    state.recorder = rec;
    rec.ondataavailable = (e) => { if (e.data?.size) state.chunks.push(e.data); };
    rec.onstop = async () => {
      if (state.abortRecording) {
        state.abortRecording = false;
        state.chunks = [];
        return;
      }
      const blob = new Blob(state.chunks, { type: actualMime });
      if (!blob.size) {
        toast('Recording too short — record for 1–2 seconds or tap Upload Video.');
        return;
      }
      state.mediaBlob = blob;
      state.mediaName = `capture_${Date.now()}.${actualMime.includes('mp4') ? 'mp4' : 'webm'}`;
      state.mediaMime = actualMime;
      state.mediaSha256 = blob.size <= 15 * 1024 * 1024 ? await computeSha256(blob) : 'ready';
      const pv = $('previewVideoEl');
      if (pv) {
        if (pv.src && pv.src.startsWith('blob:')) URL.revokeObjectURL(pv.src);
        pv.src = URL.createObjectURL(blob);
      }
      $('previewDurationTxt').textContent = `Captured ${state.recSeconds}s · ${(blob.size / 1024).toFixed(0)} KB`;
      $('previewHashTxt').textContent = state.mediaSha256 === 'ready' ? 'Ready to post' : `SHA-256: ${state.mediaSha256.slice(0, 16)}...`;
      showScreen('screen-video-preview');
    };
    rec.start(250);
    state.recSeconds = 0;
    $('camTimerBadge').textContent = '00:00';
    btn.classList.add('recording');
    state.recTimer = setInterval(() => {
      state.recSeconds++;
      $('camTimerBadge').textContent = `00:${String(state.recSeconds).padStart(2, '0')}`;
    }, 1000);
  }

  async function executeUpload() {
    if (!$('previewConsentCheck').checked) {
      toast('Consent agreement is required.');
      return;
    }
    if (!state.mediaBlob) {
      toast('Record or pick a video first.');
      return;
    }
    $('previewVideoEl')?.pause();

    if (!state.user || !getToken()) {
      const ok = await ensureCreatorSession();
      if (!ok) {
        showScreen('screen-lets-in');
        toast('Please sign in to post your Reel.');
        return;
      }
    }

    $('upTitle').textContent = 'Posting Reel & Capturing Motion';
    $('upDoneBtn').textContent = 'Watch on Feed';
    openSheet('sheet-upload');
    $('upDoneBtn').classList.add('hidden');
    const setProg = (pct, txt) => {
      $('upBarFill').style.width = `${pct}%`;
      $('upPctTxt').textContent = `${pct}%`;
      $('upStageText').textContent = txt;
    };

    try {
      setProg(25, 'Uploading video stream to ROBOLENS...');
      const buildForm = () => {
        const form = new FormData();
        form.append('file', state.mediaBlob, state.mediaName || 'reel.webm');
        form.append('caption', ($('reelCaptionInput')?.value || '').trim() || 'Real-world action reel');
        form.append('hashtags', ($('reelTagsInput')?.value || '').trim() || '#viral #robolens');
        form.append('music_title', state.studioMusicTitle || 'Original Sound · ROBOLENS');
        form.append('motion_category', $('reelMotionCategory')?.value || 'tabletop_manipulation');
        form.append('capture_motion_for_robots', $('reelCaptureMotionCheck')?.checked ? 'true' : 'false');
        form.append('filter_preset', state.studioFilter || 'original');
        form.append('visibility', $('reelVisibilitySelect')?.value || 'everyone');
        form.append('allow_comments', $('reelAllowCommentsCheck')?.checked ? 'true' : 'false');
        form.append('speed', state.studioSpeed || '1x');
        form.append('cover_time_ms', String(state.studioCoverMs || 0));
        return form;
      };

      setProg(65, 'Extracting body/hand movement trajectory for robot training...');
      let resp = await fetch(`${API_BASE}/reels/upload`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${getToken()}` },
        body: buildForm(),
      });
      if (resp.status === 401) {
        const refreshed = (await tryRefreshSession()) || (await ensureCreatorSession());
        if (refreshed) {
          resp = await fetch(`${API_BASE}/reels/upload`, {
            method: 'POST',
            headers: { Authorization: `Bearer ${getToken()}` },
            body: buildForm(),
          });
        }
      }
      const json = await resp.json().catch(() => ({}));
      if (!resp.ok) throw new Error(json.error?.message || json.detail || `Upload failed (${resp.status})`);

      const newReel = json.data;
      state.feedFilter = 'for_you';
      document.querySelectorAll('.feed-top-tab').forEach((b) => b.classList.toggle('active', b.dataset.feedFilter === 'for_you'));
      state.reels.unshift(newReel);
      state.reelIdx = 0;
      state.lastUploadedReelId = newReel.id;
      renderDiscover();
      renderProfileTab();

      $('upTitle').textContent = 'Reel Live & Motion Captured!';
      setProg(
        100,
        newReel.motion_status === 'EXTRACTED'
          ? `Extracted ${newReel.motion_frames_count} trajectory frames (${newReel.robot_readiness_score}% Robot Ready)!`
          : 'Reel published to feed!'
      );
      $('upDoneBtn').classList.remove('hidden');
      toast('Reel posted successfully!');
    } catch (e) {
      $('upTitle').textContent = 'Upload Failed';
      $('upDoneBtn').textContent = 'Close & Retry';
      setProg(0, e.message);
      $('upDoneBtn').classList.remove('hidden');
      toast(e.message);
    }
  }

  // ---------------------------------------------------------------------------
  // Event Binding & Boot
  // ---------------------------------------------------------------------------
  function bindEvents() {
    document.querySelectorAll('[data-go]').forEach((el) => {
      el.addEventListener('click', () => showScreen(el.dataset.go));
    });

    document.querySelectorAll('[data-close-sheet]').forEach((el) => {
      el.addEventListener('click', () => closeSheet(el.dataset.closeSheet));
    });

    document.querySelectorAll('[data-toggle-pw]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const inp = $(btn.dataset.togglePw);
        if (inp) inp.type = inp.type === 'password' ? 'text' : 'password';
      });
    });

    // Onboarding
    $('onbSkipBtn').addEventListener('click', () => {
      localStorage.setItem(KEYS.onbDone, '1');
      showScreen('screen-lets-in');
    });
    $('onbNextBtn').addEventListener('click', () => {
      if (state.onbIndex < ONBOARDING_SLIDES.length - 1) {
        state.onbIndex++;
        renderOnboardingSlide();
      } else {
        localStorage.setItem(KEYS.onbDone, '1');
        showScreen('screen-lets-in');
      }
    });

    // Quick Persona Login
    document.querySelectorAll('[data-quick-persona]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const creds = DEMO_USERS[btn.dataset.quickPersona];
        if (!creds) return;
        try {
          await loginWithCredentials(creds.email, creds.password, 'app-main');
          toast(`Signed in as ${state.user?.role}`);
        } catch (e) {
          toast(e.message);
        }
      });
    });

    // Signup & Login
    $('signupForm').addEventListener('submit', async (e) => {
      e.preventDefault();
      const email = $('signupEmail').value.trim();
      const password = $('signupPassword').value;
      try {
        await apiRequest('/auth/register', {
          method: 'POST',
          body: JSON.stringify({ email, password }),
        }, false);
        state.standaloneEdit = false;
        await loginWithCredentials(email, password, 'screen-interests');
        renderInterests();
      } catch (err) {
        toast(err.message);
      }
    });

    $('loginForm').addEventListener('submit', async (e) => {
      e.preventDefault();
      try {
        await loginWithCredentials($('loginEmail').value.trim(), $('loginPassword').value, 'app-main');
        toast(`Welcome back, ${state.user?.full_name || state.user?.email}`);
      } catch (err) {
        toast(err.message);
      }
    });

    // Interests
    $('interestGrid').addEventListener('click', (e) => {
      const pill = e.target.closest('[data-int-key]');
      if (!pill) return;
      const k = pill.dataset.intKey;
      if (state.interests.has(k)) state.interests.delete(k);
      else state.interests.add(k);
      renderInterests();
    });
    $('interestBackBtn').addEventListener('click', () => {
      if (state.standaloneEdit) { showScreen('app-main'); switchTab('profile'); }
      else showScreen('screen-signup');
    });
    $('interestSkipBtn').addEventListener('click', () => {
      if (state.standaloneEdit) { showScreen('app-main'); switchTab('profile'); }
      else showScreen('screen-about-you');
    });
    $('interestContinueBtn').addEventListener('click', () => {
      localStorage.setItem(KEYS.interests, JSON.stringify([...state.interests]));
      if (state.standaloneEdit) { showScreen('app-main'); switchTab('profile'); toast('Interests updated'); }
      else showScreen('screen-about-you');
    });

    // About Yourself Circles
    document.querySelectorAll('[data-role-choice]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.roleChoice = btn.dataset.roleChoice;
        document.querySelectorAll('[data-role-choice]').forEach((b) => b.classList.toggle('active', b === btn));
      });
    });
    $('aboutContinueBtn').addEventListener('click', () => {
      localStorage.setItem(KEYS.roleIntent, state.roleChoice);
      showScreen('screen-birthday');
    });

    // Birthday
    $('birthdayContinueBtn').addEventListener('click', () => {
      if (new Date().getFullYear() - state.bYear < 18) {
        toast('Contributors must be 18+ for data consent.');
        return;
      }
      localStorage.setItem(KEYS.birthday, $('birthdayPreviewInput').value);
      prefillProfileForm();
      showScreen('screen-fill-profile');
    });

    // Fill Profile
    $('avatarFileInput').addEventListener('change', (e) => {
      const f = e.target.files?.[0];
      if (!f) return;
      const url = URL.createObjectURL(f);
      $('fillAvatarCircle').innerHTML = `<img src="${url}" style="width:100%; height:100%; object-fit:cover;">`;
    });
    $('profileBackBtn').addEventListener('click', () => {
      if (state.standaloneEdit) { showScreen('app-main'); switchTab('profile'); }
      else showScreen('screen-birthday');
    });
    $('profileSkipBtn').addEventListener('click', () => {
      if (state.standaloneEdit) { showScreen('app-main'); switchTab('profile'); }
      else showScreen('screen-create-pin');
    });
    $('profileSaveBtn').addEventListener('click', async () => {
      const name = $('profFullName').value.trim();
      const nick = $('profNickname').value.trim();
      localStorage.setItem(KEYS.nickname, nick);
      localStorage.setItem(KEYS.phone, $('profPhone').value.trim());
      localStorage.setItem(KEYS.country, $('profCountry').value.trim());
      if (state.user) {
        try {
          if (name) {
            const res = await apiRequest('/auth/users/me', {
              method: 'PATCH',
              body: JSON.stringify({ full_name: name }),
            });
            state.user = res.data;
          }
          const uname = nick.replace(/[^a-zA-Z0-9_.]/g, '_');
          if (uname.length >= 3) {
            await apiRequest('/reels/me/profile', {
              method: 'PUT',
              body: JSON.stringify({ full_name: name || undefined, username: uname }),
            });
          }
        } catch {
          // Ignore offline
        }
      }
      if (state.standaloneEdit) {
        showScreen('app-main');
        switchTab('profile');
        toast('Profile saved');
      } else {
        state.pin = '';
        renderCodeBoxes('pinBoxesRow', '', true);
        showScreen('screen-create-pin');
      }
    });

    // PIN & Fingerprint
    $('pinBackBtn').addEventListener('click', () => {
      if (state.standaloneEdit) { showScreen('app-main'); switchTab('profile'); }
      else showScreen('screen-fill-profile');
    });
    $('pinContinueBtn').addEventListener('click', () => {
      if (state.pin.length < 4) { toast('Enter a 4-digit PIN.'); return; }
      localStorage.setItem(KEYS.pin, state.pin);
      if (state.standaloneEdit) {
        showScreen('app-main');
        switchTab('profile');
        toast('Security PIN updated');
      } else {
        showScreen('screen-fingerprint');
      }
    });

    $('fingerprintTapBtn').addEventListener('click', () => toast('Fingerprint biometric ready!'));
    const finishSetup = () => {
      showCongrats('Your account is ready to use. Redirecting to Home feed...', () => {
        showScreen('app-main');
        switchTab('home');
      });
    };
    $('fpSkipBtn').addEventListener('click', finishSetup);
    $('fpContinueBtn').addEventListener('click', finishSetup);

    // Forgot Password Flow
    $('openForgotBtn').addEventListener('click', () => {
      const email = $('loginEmail').value.trim();
      $('forgotEmailInput').value = email;
      $('forgotEmailCardReadout').textContent = email || 'contributor@robolens.ai';
      showScreen('screen-forgot-method');
    });
    $('forgotEmailInput').addEventListener('input', () => {
      $('forgotEmailCardReadout').textContent = $('forgotEmailInput').value.trim() || 'contributor@robolens.ai';
    });
    document.querySelectorAll('[data-recovery-channel]').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.recoveryChannel = btn.dataset.recoveryChannel;
        document.querySelectorAll('[data-recovery-channel]').forEach((b) => b.classList.toggle('active', b === btn));
      });
    });
    $('forgotContinueBtn').addEventListener('click', async () => {
      const email = $('forgotEmailInput').value.trim();
      if (!email.includes('@')) { toast('Enter a valid account email.'); return; }
      state.recoveryEmail = email;
      try {
        const res = await apiRequest('/auth/forgot-password', {
          method: 'POST',
          body: JSON.stringify({ email, channel: state.recoveryChannel }),
        }, false);
        state.otp = '';
        renderCodeBoxes('otpBoxesRow', '', false);
        $('otpSentLabel').textContent = `Code has been sent to ${email}`;
        if (res.data?.dev_otp) {
          $('otpDevBadge').classList.remove('hidden');
          $('otpDevCodeText').textContent = `DEV OTP: ${res.data.dev_otp}`;
        }
        startOtpCountdown();
        showScreen('screen-forgot-otp');
      } catch (e) {
        toast(e.message);
      }
    });
    $('otpResendBtn').addEventListener('click', async () => {
      if (state.otpSeconds > 0) return;
      $('forgotContinueBtn').click();
    });
    $('otpVerifyBtn').addEventListener('click', async () => {
      if (state.otp.length < 4) { toast('Enter 4-digit OTP code.'); return; }
      try {
        const res = await apiRequest('/auth/verify-otp', {
          method: 'POST',
          body: JSON.stringify({ email: state.recoveryEmail, otp: state.otp }),
        }, false);
        state.resetToken = res.data.reset_token;
        showScreen('screen-new-password');
      } catch (e) {
        toast(e.message);
      }
    });
    $('resetPassContinueBtn').addEventListener('click', async () => {
      const p1 = $('newPassInput').value;
      const p2 = $('confirmPassInput').value;
      if (p1 !== p2) { toast('Passwords do not match.'); return; }
      try {
        await apiRequest('/auth/reset-password', {
          method: 'POST',
          body: JSON.stringify({
            email: state.recoveryEmail,
            reset_token: state.resetToken,
            new_password: p1,
          }),
        }, false);
        showCongrats('Your password has been updated securely.', () => {
          $('loginEmail').value = state.recoveryEmail;
          $('loginPassword').value = p1;
          showScreen('screen-login');
        });
      } catch (e) {
        toast(e.message);
      }
    });

    // Main Bottom Navigation & TikTok Reels Feed
    document.querySelectorAll('.tab-btn[data-tab]').forEach((btn) => {
      btn.addEventListener('click', () => switchTab(btn.dataset.tab));
    });
    $('fabCaptureBtn').addEventListener('click', () => startCameraStudio(currentFeedTask()));
    $('feedMuteBtn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      state.muted = !state.muted;
      const v = $('feedVideoEl');
      if (v) v.muted = state.muted;
      updateSoundButtonIcon();
    });
    const stepReel = (delta) => {
      if (!state.reels.length) return;
      const len = state.reels.length;
      state.reelIdx = (state.reelIdx + delta + len) % len;
      state.feedIdx = state.reelIdx;
      updateFeedOverlay();
    };
    $('feedPrevBtn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      stepReel(-1);
    });
    $('feedNextBtn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      stepReel(1);
    });
    document.querySelectorAll('.feed-top-tab').forEach((btn) => {
      btn.addEventListener('click', () => {
        document.querySelectorAll('.feed-top-tab').forEach((b) => b.classList.toggle('active', b === btn));
        state.feedFilter = btn.dataset.feedFilter || 'for_you';
        state.reelIdx = 0;
        loadReelsFeed();
      });
    });

    const triggerLikeReel = async (showHeart = false) => {
      const reel = currentReel();
      if (!reel) return;
      if (showHeart) {
        const hb = $('feedHeartBurst');
        hb.classList.add('pop');
        clearTimeout(hb._t);
        hb._t = setTimeout(() => hb.classList.remove('pop'), 650);
      }
      if (!state.user) {
        const ok = await ensureCreatorSession();
        if (!ok) {
          showScreen('screen-lets-in');
          toast('Sign in to like Reels.');
          return;
        }
      }
      try {
        const res = await apiRequest(`/reels/${encodeURIComponent(reel.id)}/like`, { method: 'POST' });
        reel.is_liked = res.data.is_liked;
        reel.likes_count = res.data.likes_count;
        updateFeedOverlay();
      } catch (e) {
        toast(e.message);
      }
    };

    function toggleFeedPlayPause() {
      const v = $('feedVideoEl');
      if (v && !v.classList.contains('hidden')) {
        if (v.paused) {
          state.feedUserPaused = false;
          v.play().catch(() => {});
          $('feedPlayBadge')?.classList.add('hidden');
        } else {
          state.feedUserPaused = true;
          v.pause();
          $('feedPlayBadge')?.classList.remove('hidden');
        }
        return;
      }
      if (state.feedAnimId) {
        cancelAnimationFrame(state.feedAnimId);
        state.feedAnimId = null;
        state.feedUserPaused = true;
        $('feedPlayBadge')?.classList.remove('hidden');
      } else {
        state.feedUserPaused = false;
        startFeedCanvas();
        $('feedPlayBadge')?.classList.add('hidden');
      }
    }

    // Single tap play/pause + Double tap heart + Touch swipe + Mouse wheel + Arrow/Space keys
    let touchStartY = 0;
    let tapTimerId = null;
    let wheelLock = 0;
    $('feedTouchArea').addEventListener('touchstart', (e) => { touchStartY = e.touches[0].clientY; }, { passive: true });
    $('feedTouchArea').addEventListener('touchend', (e) => {
      const dy = touchStartY - e.changedTouches[0].clientY;
      if (Math.abs(dy) > 45) {
        if (tapTimerId) { clearTimeout(tapTimerId); tapTimerId = null; }
        stepReel(dy > 0 ? 1 : -1);
      }
    });
    $('feedTouchArea').addEventListener('wheel', (e) => {
      if (Math.abs(e.deltaY) < 25) return;
      const now = Date.now();
      if (now - wheelLock < 420) return;
      wheelLock = now;
      stepReel(e.deltaY > 0 ? 1 : -1);
    }, { passive: true });
    document.addEventListener('keydown', (e) => {
      if (['INPUT', 'TEXTAREA', 'SELECT'].includes(document.activeElement?.tagName)) return;
      if (!$('app-main')?.classList.contains('active') || !$('tab-home')?.classList.contains('active')) return;
      if (e.key === 'ArrowDown') { e.preventDefault(); stepReel(1); }
      else if (e.key === 'ArrowUp') { e.preventDefault(); stepReel(-1); }
      else if (e.key === ' ') { e.preventDefault(); toggleFeedPlayPause(); }
    });
    $('feedVideoEl').addEventListener('error', () => {
      $('feedVideoEl').classList.add('hidden');
      $('feedCanvas')?.classList.remove('hidden');
      startFeedCanvas();
    });
    $('feedTouchArea').addEventListener('click', (e) => {
      if (e.target.closest('button, a, input, select, textarea, .feed-rail, .feed-top-tabs')) return;
      if (tapTimerId) {
        clearTimeout(tapTimerId);
        tapTimerId = null;
        triggerLikeReel(true);
        return;
      }
      tapTimerId = setTimeout(() => {
        tapTimerId = null;
        toggleFeedPlayPause();
      }, 220);
    });

    $('feedCreatorBtn').addEventListener('click', () => {
      const reel = currentReel();
      if (reel?.creator?.user_id) openCreatorProfileSheet(reel.creator.user_id);
    });
    $('feedFollowBtn').addEventListener('click', async () => {
      const reel = currentReel();
      if (!reel?.creator?.user_id) return;
      if (!state.user) { showScreen('screen-lets-in'); toast('Sign in to follow creators.'); return; }
      try {
        const res = await apiRequest(`/reels/users/${encodeURIComponent(reel.creator.user_id)}/follow`, { method: 'POST' });
        reel.creator.is_following = res.data.is_following;
        state.reels.forEach((r) => {
          if (r.creator?.user_id === reel.creator.user_id) r.creator.is_following = res.data.is_following;
        });
        updateFeedOverlay();
      } catch (e) {
        toast(e.message);
      }
    });
    $('railMotionBtn')?.addEventListener('click', () => openMotionInspector(currentReel()));

    // Rail Actions
    $('railLikeBtn').addEventListener('click', () => triggerLikeReel(false));
    $('railSaveBtn').addEventListener('click', async () => {
      const reel = currentReel();
      if (!reel) return;
      if (!state.user) { showScreen('screen-lets-in'); toast('Sign in to save Reels.'); return; }
      try {
        const res = await apiRequest(`/reels/${encodeURIComponent(reel.id)}/save`, { method: 'POST' });
        reel.is_saved = res.data.is_saved;
        reel.saves_count = res.data.saves_count;
        updateFeedOverlay();
      } catch (e) {
        toast(e.message);
      }
    });
    $('railCommentBtn').addEventListener('click', openCommentsSheet);
    $('commentSendBtn').addEventListener('click', async () => {
      const reel = currentReel();
      const txt = $('commentInput').value.trim();
      if (!txt || !reel) return;
      if (!state.user) { closeSheet('sheet-comments'); showScreen('screen-lets-in'); toast('Sign in to comment.'); return; }
      try {
        await apiRequest(`/reels/${encodeURIComponent(reel.id)}/comments`, {
          method: 'POST',
          body: JSON.stringify({ body: txt }),
        });
        reel.comments_count = (reel.comments_count || 0) + 1;
        $('commentInput').value = '';
        await openCommentsSheet();
        updateFeedOverlay();
      } catch (e) {
        toast(e.message);
      }
    });
    $('railSendBtn').addEventListener('click', () => openSheet('sheet-sendto'));
    document.querySelectorAll('[data-send-action]').forEach((btn) => {
      btn.addEventListener('click', async () => {
        closeSheet('sheet-sendto');
        const reel = currentReel();
        if (!reel) return;
        const action = btn.dataset.sendAction;
        try {
          const res = await apiRequest(`/reels/${encodeURIComponent(reel.id)}/share`, {
            method: 'POST',
            body: JSON.stringify({ channel: action.toLowerCase().replace(/\s+/g, '_') }),
          }, Boolean(getToken()));
          reel.shares_count = res.data.shares_count;
          updateFeedOverlay();

          const shareUrl = res.data.share_url || window.location.href;
          if (action === 'Copy Link') {
            if (navigator.clipboard) await navigator.clipboard.writeText(shareUrl).catch(() => {});
            toast('Reel link copied!');
          } else if (action === 'WhatsApp') {
            window.open(`https://wa.me/?text=${encodeURIComponent(`Watch this ROBOLENS Motion Reel: ${shareUrl}`)}`, '_blank', 'noopener');
          } else if (action === 'Download Video') {
            window.open(reel.video_url, '_blank', 'noopener');
          } else if (action === 'Robot Motion') {
            if (reel.trajectory_url) window.open(reel.trajectory_url, '_blank', 'noopener');
            else openMotionInspector(reel);
          } else if (action === 'Report Reel') {
            showScreen('screen-report');
            return;
          }
        } catch (e) {
          toast(e.message);
        }
      });
    });
    $('reportBackBtn')?.addEventListener('click', () => showScreen('app-main'));
    $('reportCancelBtn').addEventListener('click', () => showScreen('app-main'));
    $('reportSubmitBtn').addEventListener('click', () => {
      const reason = document.querySelector('input[name="reportReason"]:checked')?.value || 'Quality issue';
      showScreen('app-main');
      toast(`Quality report submitted: ${reason}`);
    });

    // Discover Reels
    $('discoverRefreshBtn').addEventListener('click', loadReelsFeed);
    $('discoverSearchInput').addEventListener('input', renderDiscover);
    $('discoverFilterPills').addEventListener('click', (e) => {
      const pill = e.target.closest('[data-dcat]');
      if (!pill) return;
      state.discoverCat = pill.dataset.dcat;
      renderDiscover();
    });
    $('discoverTaskList').addEventListener('click', (e) => {
      const card = e.target.closest('[data-play-reel]');
      if (card) { playReelById(card.dataset.playReel); return; }
      const tCard = e.target.closest('[data-open-task]');
      if (!tCard) return;
      const task = state.tasks.find((t) => t.id === tCard.dataset.openTask);
      if (task) openTaskDetail(task);
    });
    $('taskDetailBackBtn').addEventListener('click', () => {
      showScreen('app-main');
      switchTab('discover');
    });
    $('tdStartCamBtn').addEventListener('click', () => startCameraStudio(state.selectedTask));

    // Camera & Upload Reel
    $('camCloseBtn').addEventListener('click', () => showScreen('app-main'));
    $('camShutterBtn').addEventListener('click', toggleShutter);
    $('camUploadBtn')?.addEventListener('click', () => $('camFilePicker')?.click());
    $('camFilePicker').addEventListener('change', async (e) => {
      const f = e.target.files?.[0];
      if (!f) return;
      state.mediaBlob = f;
      state.mediaName = f.name;
      state.mediaMime = f.type || 'video/mp4';
      state.mediaSha256 = f.size <= 15 * 1024 * 1024 ? await computeSha256(f) : 'ready';
      const pv = $('previewVideoEl');
      if (pv) {
        if (pv.src && pv.src.startsWith('blob:')) URL.revokeObjectURL(pv.src);
        pv.src = URL.createObjectURL(f);
      }
      const kb = f.size >= 1024 * 1024
        ? `${(f.size / (1024 * 1024)).toFixed(1)} MB`
        : `${Math.max(1, Math.round(f.size / 1024))} KB`;
      $('previewDurationTxt').textContent = `${f.name} (${kb})`;
      $('previewHashTxt').textContent = state.mediaSha256 === 'ready' ? 'Ready to post' : `SHA-256: ${state.mediaSha256.slice(0, 16)}...`;
      e.target.value = '';
      showScreen('screen-video-preview');
    });
    $('previewUploadBtn').addEventListener('click', executeUpload);
    $('upDoneBtn').addEventListener('click', () => {
      closeSheet('sheet-upload');
      showScreen('app-main');
      switchTab('home');
      updateFeedOverlay();
    });

    // Inbox
    $('inboxRefreshBtn').addEventListener('click', loadInbox);
    $('inboxModePills').addEventListener('click', (e) => {
      const pill = e.target.closest('[data-inbox-mode]');
      if (!pill) return;
      state.inboxMode = pill.dataset.inboxMode;
      document.querySelectorAll('[data-inbox-mode]').forEach((b) => b.classList.toggle('active', b === pill));
      loadInbox();
    });
    $('inboxListContainer').addEventListener('click', (e) => {
      const noteCard = e.target.closest('[data-note-reel]');
      if (noteCard) { playReelById(noteCard.dataset.noteReel); return; }
      const subCard = e.target.closest('[data-sub-id]');
      if (subCard) inspectSubmissionSheet(subCard.dataset.subId, false);
      const qaCard = e.target.closest('[data-qa-id]');
      if (qaCard) inspectSubmissionSheet(qaCard.dataset.qaId, true);
    });

    // Profile Tabs & Reference Settings Screen (Screen 2 & 3)
    $('meSettingsOpenBtn')?.addEventListener('click', () => showScreen('screen-settings'));
    $('settingsBackBtn')?.addEventListener('click', () => {
      showScreen('app-main');
      switchTab('profile');
    });
    const exportMotionBundle = () => {
      window.open(`${API_BASE}/reels/motion/export`, '_blank', 'noopener');
      toast('Downloading LeRobot Motion Dataset JSON...');
    };
    $('meExportMotionBtn')?.addEventListener('click', exportMotionBundle);
    $('meQuickExportBtn')?.addEventListener('click', exportMotionBundle);
    $('setExportMotionBtn')?.addEventListener('click', exportMotionBundle);

    $('profileReelsTabs').addEventListener('click', (e) => {
      const pill = e.target.closest('[data-profile-tab]');
      if (!pill) return;
      state.profileTab = pill.dataset.profileTab;
      document.querySelectorAll('[data-profile-tab]').forEach((b) => b.classList.toggle('active', b === pill));
      renderProfileTab();
    });
    $('meBookmarkBtn')?.addEventListener('click', () => {
      state.profileTab = 'saved';
      document.querySelectorAll('[data-profile-tab]').forEach((b) => b.classList.toggle('active', b.dataset.profileTab === 'saved'));
      renderProfileTab();
    });
    $('meReelsGrid').addEventListener('click', (e) => {
      const emptyBtn = e.target.closest('#meEmptyUploadBtn');
      if (emptyBtn) { startCameraStudio(currentFeedTask()); return; }
      const card = e.target.closest('[data-prof-reel]');
      if (card) playReelById(card.dataset.profReel);
    });

    // TikTok Studio: Filters, Sounds, Countdown, Cover, Quick Hashtags/@Mentions
    const STUDIO_FILTERS = [
      { id: 'original', label: 'Original' },
      { id: 'vivid', label: 'Vivid' },
      { id: 'warm', label: 'Warm' },
      { id: 'coral', label: 'Cyber Coral' },
      { id: 'mono', label: 'B&W Mono' },
      { id: 'cinema', label: 'Cinema' },
      { id: 'cool', label: 'Cool' },
      { id: 'glow', label: 'Beauty Glow' },
    ];
    const STUDIO_TRACKS = [
      { title: 'Original Sound · ROBOLENS', artist: 'Mic / Video Audio', bpm: 0 },
      { title: 'Neon Pulse Beat', artist: 'ROBOLENS Studio', bpm: 122 },
      { title: 'Lo-Fi Chill Groove', artist: 'Midnight Vibes', bpm: 88 },
      { title: 'Cyber Synth Drive', artist: 'Future Bass', bpm: 132 },
      { title: 'Acoustic Sunbeam', artist: 'Indie Guitar', bpm: 102 },
      { title: 'Trap Bass Drop', artist: 'Trending Reels', bpm: 140 },
    ];

    const applyStudioFilter = (filterId) => {
      state.studioFilter = filterId || 'original';
      const camV = $('camVideoEl');
      const prevV = $('previewVideoEl');
      if (camV) camV.style.filter = '';
      if (camV) camV.className = `filter-${state.studioFilter}`;
      if (prevV) prevV.className = `filter-${state.studioFilter}`;
      const match = STUDIO_FILTERS.find((f) => f.id === state.studioFilter);
      if ($('previewFilterBadge')) $('previewFilterBadge').textContent = match ? match.label : 'Original';
      document.querySelectorAll('[data-filter-id]').forEach((b) => {
        b.classList.toggle('active', b.dataset.filterId === state.studioFilter);
      });
    };

    const renderStudioFilters = () => {
      const html = STUDIO_FILTERS.map((f) =>
        `<button type="button" class="filter-chip ${f.id === state.studioFilter ? 'active' : ''}" data-filter-id="${f.id}">${f.label}</button>`
      ).join('');
      if ($('camFilterStrip')) $('camFilterStrip').innerHTML = html;
      if ($('previewFilterStrip')) $('previewFilterStrip').innerHTML = html;
    };
    renderStudioFilters();

    document.addEventListener('click', (e) => {
      const fBtn = e.target.closest('[data-filter-id]');
      if (fBtn) applyStudioFilter(fBtn.dataset.filterId);
    });

    const previewBeatAudio = (bpm) => {
      if (!bpm) { toast('Using Original Video Audio'); return; }
      try {
        const AudioCtor = window.AudioContext || window.webkitAudioContext;
        if (!AudioCtor) return;
        state.audioCtx = state.audioCtx || new AudioCtor();
        const ctx = state.audioCtx;
        const now = ctx.currentTime;
        const step = 60 / bpm;
        for (let i = 0; i < 4; i++) {
          const osc = ctx.createOscillator();
          const gain = ctx.createGain();
          osc.type = i % 2 === 0 ? 'triangle' : 'sine';
          osc.frequency.setValueAtTime(i % 2 === 0 ? 180 : 340, now + i * step);
          gain.gain.setValueAtTime(0.14, now + i * step);
          gain.gain.exponentialRampToValueAtTime(0.001, now + i * step + 0.16);
          osc.connect(gain);
          gain.connect(ctx.destination);
          osc.start(now + i * step);
          osc.stop(now + i * step + 0.18);
        }
      } catch {}
    };

    const renderSoundTracks = () => {
      const q = ($('soundSearchInput')?.value || '').trim().toLowerCase();
      const filtered = STUDIO_TRACKS.filter((t) =>
        !q || t.title.toLowerCase().includes(q) || t.artist.toLowerCase().includes(q)
      );
      if (!$('soundTracksList')) return;
      $('soundTracksList').innerHTML = filtered.map((t) => {
        const active = state.studioMusicTitle === t.title;
        return `
          <div class="sound-row">
            <button type="button" class="back-btn" data-play-bpm="${t.bpm}" title="Preview Sound" style="width:36px; height:36px; flex-shrink:0;">▶</button>
            <div style="flex:1; min-width:0;">
              <div style="font-weight:700; font-size:0.86rem;">${escapeHtml(t.title)}</div>
              <div style="font-size:0.72rem; color:var(--text-muted);">${escapeHtml(t.artist)}${t.bpm ? ` · ${t.bpm} BPM` : ''}</div>
            </div>
            <button type="button" class="${active ? 'btn-coral' : 'follow-mini-btn'}" style="width:auto; height:32px; padding:0 14px; font-size:0.74rem;" data-pick-sound="${escapeHtml(t.title)}" data-pick-bpm="${t.bpm}">${active ? 'Selected' : 'Use'}</button>
          </div>
        `;
      }).join('');
    };

    const openSoundSheet = () => {
      renderSoundTracks();
      openSheet('sheet-sounds');
    };
    $('camSoundPill')?.addEventListener('click', openSoundSheet);
    $('previewSongBtn')?.addEventListener('click', openSoundSheet);
    $('previewSongTopBtn')?.addEventListener('click', openSoundSheet);
    $('soundSearchInput')?.addEventListener('input', renderSoundTracks);
    $('soundTracksList')?.addEventListener('click', (e) => {
      const playBtn = e.target.closest('[data-play-bpm]');
      if (playBtn) { previewBeatAudio(Number(playBtn.dataset.playBpm || 0)); return; }
      const pickBtn = e.target.closest('[data-pick-sound]');
      if (pickBtn) {
        state.studioMusicTitle = pickBtn.dataset.pickSound;
        previewBeatAudio(Number(pickBtn.dataset.pickBpm || 0));
        if ($('camSoundPill')) $('camSoundPill').textContent = `🎵 ${state.studioMusicTitle.slice(0, 22)}`;
        if ($('previewSongName')) $('previewSongName').textContent = `${state.studioMusicTitle} ›`;
        closeSheet('sheet-sounds');
        toast(`Selected sound: ${state.studioMusicTitle}`);
      }
    });

    $('camFlipBtn')?.addEventListener('click', () => {
      state.studioFlipped = !state.studioFlipped;
      if ($('camVideoEl')) $('camVideoEl').style.transform = state.studioFlipped ? 'scaleX(-1)' : '';
      toast(state.studioFlipped ? 'Mirror mode ON' : 'Mirror mode OFF');
    });
    $('camSpeedBtn')?.addEventListener('click', () => {
      const speeds = ['0.5x', '1x', '1.5x', '2x'];
      const next = speeds[(speeds.indexOf(state.studioSpeed) + 1) % speeds.length];
      state.studioSpeed = next;
      if ($('camSpeedLbl')) $('camSpeedLbl').textContent = next;
      if ($('previewVideoEl')) $('previewVideoEl').playbackRate = parseFloat(next) || 1;
      toast(`Speed set to ${next}`);
    });
    $('camFilterToolBtn')?.addEventListener('click', () => $('camFilterStrip')?.classList.toggle('hidden'));
    $('camEffectsBtn')?.addEventListener('click', () => {
      applyStudioFilter(state.studioFilter === 'glow' ? 'original' : 'glow');
      toast(state.studioFilter === 'glow' ? 'Beauty Glow filter ON' : 'Beauty Glow OFF');
    });
    $('camCountdownBtn')?.addEventListener('click', () => {
      const opts = [0, 3, 10];
      const next = opts[(opts.indexOf(state.studioCountdownSec) + 1) % opts.length];
      state.studioCountdownSec = next;
      if ($('camCountdownLbl')) $('camCountdownLbl').textContent = next ? `${next}s` : 'Timer';
      toast(next ? `Countdown timer: ${next}s` : 'Countdown timer OFF');
    });
    $('camReticleBtn')?.addEventListener('click', () => $('camReticleBox')?.classList.toggle('hidden'));
    $('camModeUploadLink')?.addEventListener('click', () => $('camFilePicker')?.click());
    $('camDurationRow')?.addEventListener('click', (e) => {
      const pill = e.target.closest('[data-cam-dur]');
      if (!pill) return;
      document.querySelectorAll('[data-cam-dur]').forEach((b) => b.classList.toggle('active', b === pill));
      toast(`Max reel duration set to ${pill.textContent}`);
    });

    $('previewCoverRange')?.addEventListener('input', (e) => {
      const pct = Number(e.target.value || 0);
      const pv = $('previewVideoEl');
      const dur = pv && pv.duration && Number.isFinite(pv.duration) ? pv.duration : 4;
      const targetSec = (pct / 100) * dur;
      state.studioCoverMs = Math.round(targetSec * 1000);
      if (pv && Number.isFinite(targetSec)) {
        try { pv.currentTime = targetSec; } catch {}
      }
      if ($('previewCoverTimeLbl')) $('previewCoverTimeLbl').textContent = `${targetSec.toFixed(1)}s`;
    });

    $('quickTagChips')?.addEventListener('click', (e) => {
      const tagBtn = e.target.closest('[data-add-tag], [data-add-mention]');
      if (!tagBtn) return;
      const token = tagBtn.dataset.addTag || tagBtn.dataset.addMention;
      const cap = $('reelCaptionInput');
      if (cap && !cap.value.includes(token)) {
        cap.value = `${cap.value.trim()} ${token}`.trim();
      }
      if (tagBtn.dataset.addTag && $('reelTagsInput')) {
        const ti = $('reelTagsInput');
        if (!ti.value.includes(token)) ti.value = `${ti.value.trim()} ${token}`.trim();
      }
    });

    // Profile & Settings Actions
    const openEditProf = () => {
      state.standaloneEdit = true;
      prefillProfileForm();
      showScreen('screen-fill-profile');
    };
    $('meEditProfileBtn').addEventListener('click', openEditProf);
    $('setManageAccBtn')?.addEventListener('click', openEditProf);
    $('setPinBtn')?.addEventListener('click', () => {
      state.standaloneEdit = true;
      state.pin = '';
      renderCodeBoxes('pinBoxesRow', '', true);
      showScreen('screen-create-pin');
    });
    $('setShareProfileBtn')?.addEventListener('click', async () => {
      if (navigator.clipboard) await navigator.clipboard.writeText(window.location.origin).catch(() => {});
      toast('Profile link copied!');
    });
    $('setNotifBtn')?.addEventListener('click', () => {
      showScreen('app-main');
      switchTab('inbox');
    });
    $('setWatchHistoryBtn')?.addEventListener('click', () => {
      state.inboxMode = 'mine';
      document.querySelectorAll('[data-inbox-mode]').forEach((b) => b.classList.toggle('active', b.dataset.inboxMode === 'mine'));
      showScreen('app-main');
      switchTab('inbox');
    });
    $('meEditInterestsBtn').addEventListener('click', () => {
      state.standaloneEdit = true;
      renderInterests();
      showScreen('screen-interests');
    });
    $('meReplayTourBtn').addEventListener('click', () => {
      state.onbIndex = 0;
      renderOnboardingSlide();
      showScreen('screen-onboarding');
    });
    $('meDatasetsBtn').addEventListener('click', async () => {
      $('detailSheetTitle').textContent = 'Robotics Datasets & Exports';
      openSheet('sheet-detail');
      if (!state.user || !['ENTERPRISE', 'ADMIN'].includes(state.user.role)) {
        $('detailSheetBody').innerHTML = `<p class="sub-copy" style="color:var(--amber);">Requires ENTERPRISE or ADMIN role.</p>`;
        return;
      }
      try {
        const res = await apiRequest('/datasets');
        const list = res.data || [];
        $('detailSheetBody').innerHTML = list.map((d) => `
          <div class="m-card">
            <div style="font-weight:800;">${escapeHtml(d.name)}</div>
            <div style="font-size:0.76rem; color:var(--text-muted); margin:4px 0 10px 0;">${escapeHtml(d.license)}</div>
            <button class="btn-coral" style="height:40px; font-size:0.82rem;" data-export-ds="${escapeHtml(d.id)}">Export LeRobot Archive</button>
          </div>
        `).join('');
        $('detailSheetBody').querySelectorAll('[data-export-ds]').forEach((b) => {
          b.onclick = async () => {
            try {
              const exp = await apiRequest(`/datasets/${b.dataset.exportDs}/exports`, {
                method: 'POST',
                body: JSON.stringify({ format: 'LEROBOT' }),
              });
              const data = exp.data || {};
              const url = data.download_url ? escapeHtml(data.download_url) : '';
              const resultEl = document.createElement('div');
              resultEl.style.marginTop = '10px';
              resultEl.innerHTML = url
                ? `<a href="${url}" target="_blank" rel="noopener noreferrer" class="btn-dark" style="display:flex; height:38px; font-size:0.78rem; text-decoration:none;">Download Export (${data.total_episodes ?? 0} episodes)</a>`
                : `<span style="font-size:0.76rem; color:var(--emerald);">Export READY (${data.total_episodes ?? 0} episodes)</span>`;
              b.parentElement.appendChild(resultEl);
              toast(`Export READY (${data.total_episodes ?? 0} episodes)`);
            } catch (err) {
              toast(err.message);
            }
          };
        });
      } catch (e) {
        $('detailSheetBody').innerHTML = `<p class="sub-copy" style="color:var(--coral);">${escapeHtml(e.message)}</p>`;
      }
    });
    $('profileLogoutBtn').addEventListener('click', async () => {
      try {
        await apiRequest('/auth/logout', {
          method: 'POST',
          body: JSON.stringify({ refresh_token: localStorage.getItem(KEYS.refresh) }),
        }, false);
      } catch {
        // Ignore
      }
      clearTokens();
      state.user = null;
      showScreen('screen-lets-in');
      toast('Signed out.');
    });
  }

  window.addEventListener('DOMContentLoaded', async () => {
    renderOnboardingSlide();
    renderInterests();
    initBirthdayWheel();
    buildKeypads();
    bindEvents();

    const authed = await hydrateUser();
    setTimeout(() => {
      // Launch straight into the TikTok-style Reels Feed so anyone can watch & upload immediately
      showScreen('app-main');
      switchTab('home');
      if (!authed) {
        $('feedSignInBtn')?.classList.remove('hidden');
      }
    }, 850);
  });
})();
