(function () {
  'use strict';

  const DEFAULT_TARGET_ML = 2900; // 68 kg * 35 + 2100/100*15 + 200 moderate -> 2,900 ml

  const INITIAL_STATE = {
    waterTargetMl: DEFAULT_TARGET_ML,
    waterLogs: [
      { time: '14:45', amountMl: 500, context: 'afternoon hydrate' },
      { time: '12:30', amountMl: 400, context: 'before lunch' },
      { time: '10:30', amountMl: 250, context: 'morning interval' },
      { time: '08:00', amountMl: 300, context: 'before breakfast' },
    ],
    medicines: [
      {
        id: 'metformin',
        name: 'metformin',
        dosage: '500 mg',
        format: 'pill',
        scheduledTime: '08:30',
        foodTiming: 'after breakfast',
        frequency: 'daily',
        isCritical: true,
        stock: 14,
        refillThreshold: 7,
        totalQuantity: 30,
        status: 'taken',
      },
      {
        id: 'bcomplex',
        name: 'vitamin b-complex',
        dosage: '1 capsule',
        format: 'capsule',
        scheduledTime: '08:00',
        foodTiming: 'before breakfast',
        frequency: 'weekdays',
        isCritical: false,
        stock: 45,
        refillThreshold: 10,
        totalQuantity: 60,
        status: 'pending',
      },
      {
        id: 'vitamind3',
        name: 'vitamin d3',
        dosage: '1000 iu',
        format: 'drops',
        scheduledTime: '13:00',
        foodTiming: 'with lunch',
        frequency: 'mon, wed, fri',
        isCritical: false,
        stock: 28,
        refillThreshold: 5,
        totalQuantity: 30,
        status: 'pending',
      },
      {
        id: 'omega3',
        name: 'omega 3',
        dosage: '1000 mg',
        format: 'capsule',
        scheduledTime: '20:30',
        foodTiming: 'after dinner',
        frequency: 'daily',
        isCritical: false,
        stock: 7,
        refillThreshold: 7,
        totalQuantity: 30,
        status: 'pending',
      },
    ],
  };

  function cloneInitialState() {
    return {
      waterTargetMl: INITIAL_STATE.waterTargetMl,
      waterLogs: INITIAL_STATE.waterLogs.map((l) => Object.assign({}, l)),
      medicines: INITIAL_STATE.medicines.map((m) => Object.assign({}, m)),
    };
  }

  let state = cloneInitialState();
  let activeTab = 'today';
  let toastTimer = null;

  const elements = {
    tabs: Array.from(document.querySelectorAll('[data-tab]')),
    panels: Array.from(document.querySelectorAll('[data-panel]')),
    waterAddButtons: Array.from(document.querySelectorAll('[data-water-add]')),
    resetDemoBtn: document.getElementById('resetDemoBtn'),
    todayWaterReadout: document.getElementById('todayWaterReadout'),
    todayWaterPct: document.getElementById('todayWaterPct'),
    todayWaterBar: document.getElementById('todayWaterBar'),
    todayWaterRemaining: document.getElementById('todayWaterRemaining'),
    todayDoseCount: document.getElementById('todayDoseCount'),
    todayDoseList: document.getElementById('todayDoseList'),
    medStockBadge: document.getElementById('medStockBadge'),
    medLockerList: document.getElementById('medLockerList'),
    waterHubReadout: document.getElementById('waterHubReadout'),
    waterHubPct: document.getElementById('waterHubPct'),
    waterHubBar: document.getElementById('waterHubBar'),
    waterLogsCount: document.getElementById('waterLogsCount'),
    waterLogList: document.getElementById('waterLogList'),
    openReportBtn: document.getElementById('openReportBtn'),
    reportModal: document.getElementById('reportModal'),
    closeReportBtn: document.getElementById('closeReportBtn'),
    closeReportFooterBtn: document.getElementById('closeReportFooterBtn'),
    reportAdherence: document.getElementById('reportAdherence'),
    reportHydration: document.getElementById('reportHydration'),
    reportMedCount: document.getElementById('reportMedCount'),
    reportLowStock: document.getElementById('reportLowStock'),
    toast: document.getElementById('simToast'),
  };

  function formatNumber(n) {
    return n.toLocaleString('en-US');
  }

  function showToast(message) {
    const toast = elements.toast;
    if (!toast) return;
    toast.textContent = message;
    toast.hidden = false;
    if (toastTimer) {
      window.clearTimeout(toastTimer);
    }
    toastTimer = window.setTimeout(() => {
      toast.hidden = true;
    }, 2600);
  }

  function getTotalWaterMl() {
    return state.waterLogs.reduce((sum, item) => sum + item.amountMl, 0);
  }

  function getAdherenceSummary() {
    let taken = 0;
    let skipped = 0;
    let snoozed = 0;
    for (const med of state.medicines) {
      if (med.status === 'taken') taken++;
      else if (med.status === 'skipped') skipped++;
      else if (med.status === 'snoozed') snoozed++;
    }
    const decided = taken + skipped;
    const score = decided === 0 ? null : Math.round((taken / decided) * 100);
    return { taken, skipped, snoozed, total: state.medicines.length, score };
  }

  function createEl(tag, className, text) {
    const el = document.createElement(tag);
    if (className) el.className = className;
    if (typeof text === 'string') el.textContent = text;
    return el;
  }

  function renderWaterState() {
    const total = getTotalWaterMl();
    const target = state.waterTargetMl;
    const rawPct = Math.round((total / target) * 100);
    const clampedPct = Math.min(100, Math.max(0, rawPct));
    const remaining = Math.max(0, target - total);

    const readoutText = `${formatNumber(total)} / ${formatNumber(target)} ml`;
    if (elements.todayWaterReadout) elements.todayWaterReadout.textContent = readoutText;
    if (elements.waterHubReadout) elements.waterHubReadout.textContent = readoutText;
    if (elements.todayWaterPct) elements.todayWaterPct.textContent = `${rawPct}%`;
    if (elements.waterHubPct) elements.waterHubPct.textContent = `${rawPct}%`;
    if (elements.todayWaterBar) {
      elements.todayWaterBar.max = target;
      elements.todayWaterBar.value = Math.min(target, total);
    }
    if (elements.waterHubBar) {
      elements.waterHubBar.max = target;
      elements.waterHubBar.value = Math.min(target, total);
    }

    if (elements.todayWaterRemaining) {
      elements.todayWaterRemaining.textContent =
        remaining === 0
          ? 'daily target met (2,900 ml default formula)'
          : `${formatNumber(remaining)} ml remaining · default 2,900 ml formula`;
    }

    if (elements.waterLogsCount) {
      elements.waterLogsCount.textContent = `${state.waterLogs.length} logs today`;
    }

    if (elements.waterLogList) {
      elements.waterLogList.replaceChildren();
      for (const entry of state.waterLogs.slice(0, 5)) {
        const row = createEl('div', 'dose-item');
        const left = createEl('div');
        left.appendChild(createEl('strong', 'accent-water', `+${entry.amountMl} ml`));
        left.appendChild(createEl('div', 'device-subtitle', entry.context));
        const right = createEl('span', 'device-subtitle', entry.time);
        row.append(left, right);
        elements.waterLogList.appendChild(row);
      }
    }
  }

  function toggleMedicineAction(medId, targetStatus) {
    const med = state.medicines.find((m) => m.id === medId);
    if (!med) return;

    const prevStatus = med.status;
    if (prevStatus === targetStatus && targetStatus !== 'snooze') {
      med.status = 'pending';
      if (prevStatus === 'taken') {
        med.stock += 1;
      }
      showToast(`reverted ${med.name} dose log`);
    } else {
      if (prevStatus === 'taken' && targetStatus !== 'taken') {
        med.stock += 1;
      } else if (prevStatus !== 'taken' && targetStatus === 'taken' && med.stock > 0) {
        med.stock -= 1;
      }
      med.status = targetStatus;
      if (targetStatus === 'snooze') {
        showToast(`snoozed ${med.name} (+30m reminder)`);
      } else if (targetStatus === 'taken') {
        showToast(`logged ${med.name} ${med.dosage} taken`);
      } else {
        showToast(`marked ${med.name} skipped`);
      }
    }

    renderAll();
  }

  function refillMedicine(medId) {
    const med = state.medicines.find((m) => m.id === medId);
    if (!med) return;
    med.stock += med.totalQuantity;
    showToast(`refilled ${med.name} (+${med.totalQuantity} ${med.format}s)`);
    renderAll();
  }

  function renderTodayDoses() {
    if (!elements.todayDoseList) return;
    const summary = getAdherenceSummary();
    if (elements.todayDoseCount) {
      elements.todayDoseCount.textContent = `${summary.taken} of ${summary.total} taken`;
    }

    elements.todayDoseList.replaceChildren();
    for (const med of state.medicines) {
      const cardClass =
        med.status === 'taken'
          ? 'dose-item dose-item--taken'
          : med.status === 'snooze'
          ? 'dose-item dose-item--snoozed'
          : med.status === 'skip'
          ? 'dose-item dose-item--skipped'
          : 'dose-item';

      const item = createEl('div', cardClass);
      const info = createEl('div');
      const titleRow = createEl('div', 'quick-add-row');
      titleRow.appendChild(createEl('strong', '', `${med.name} ${med.dosage}`));
      if (med.isCritical) {
        titleRow.appendChild(createEl('span', 'pill-badge pill-badge--critical', 'critical'));
      }
      const meta = createEl(
        'div',
        'device-subtitle',
        `${med.scheduledTime} · ${med.foodTiming} · stock ${med.stock}`
      );
      info.append(titleRow, meta);

      const actions = createEl('div', 'dose-actions');
      const defs = [
        { key: 'taken', label: 'take', cls: 'is-taken' },
        { key: 'snooze', label: 'snooze', cls: 'is-snooze' },
        { key: 'skip', label: 'skip', cls: 'is-skip' },
      ];
      for (const def of defs) {
        const btn = createEl('button', `action-btn ${def.cls}`, def.label);
        btn.type = 'button';
        btn.setAttribute('aria-pressed', med.status === def.key ? 'true' : 'false');
        btn.setAttribute('aria-label', `${def.label} ${med.name}`);
        btn.addEventListener('click', () => toggleMedicineAction(med.id, def.key));
        actions.appendChild(btn);
      }

      item.append(info, actions);
      elements.todayDoseList.appendChild(item);
    }
  }

  function renderMedsLocker() {
    if (!elements.medLockerList) return;
    const lowStockMeds = state.medicines.filter((m) => m.stock <= m.refillThreshold);
    if (elements.medStockBadge) {
      elements.medStockBadge.textContent =
        lowStockMeds.length > 0
          ? `${lowStockMeds.length} low stock alert`
          : 'all stock healthy';
      elements.medStockBadge.className =
        lowStockMeds.length > 0 ? 'pill-badge pill-badge--amber' : 'pill-badge pill-badge--sage';
    }

    elements.medLockerList.replaceChildren();
    for (const med of state.medicines) {
      const isLow = med.stock <= med.refillThreshold;
      const card = createEl('div', 'sim-card');
      const top = createEl('div', 'sim-row-between');
      const left = createEl('div');
      left.appendChild(createEl('strong', '', `${med.name} ${med.dosage}`));
      left.appendChild(
        createEl(
          'div',
          'device-subtitle',
          `${med.scheduledTime} · ${med.foodTiming} · ${med.frequency}`
        )
      );

      const unitLabel = med.format === 'drops' ? 'drops' : `${med.format}s`;
      const stockPill = createEl(
        'span',
        isLow ? 'pill-badge pill-badge--amber' : 'pill-badge',
        `${med.stock}/${med.totalQuantity} ${unitLabel}`
      );
      top.append(left, stockPill);
      card.appendChild(top);

      if (isLow) {
        const refillRow = createEl('div', 'sim-row-between refill-row');
        refillRow.appendChild(
          createEl('span', 'device-subtitle accent-amber', `threshold <= ${med.refillThreshold}`)
        );
        const refillBtn = createEl('button', 'chip-btn', `refill +${med.totalQuantity}`);
        refillBtn.type = 'button';
        refillBtn.addEventListener('click', () => refillMedicine(med.id));
        refillRow.appendChild(refillBtn);
        card.appendChild(refillRow);
      }

      elements.medLockerList.appendChild(card);
    }
  }

  function renderReportPreview() {
    const adherence = getAdherenceSummary();
    const totalMl = getTotalWaterMl();
    const lowStock = state.medicines.filter((m) => m.stock <= m.refillThreshold).length;

    if (elements.reportAdherence) {
      elements.reportAdherence.textContent =
        adherence.score === null ? '--' : `${adherence.score}% (${adherence.taken} taken)`;
    }
    if (elements.reportHydration) {
      elements.reportHydration.textContent = `${formatNumber(totalMl)} / ${formatNumber(
        state.waterTargetMl
      )} ml`;
    }
    if (elements.reportMedCount) {
      elements.reportMedCount.textContent = `${state.medicines.length} active prescriptions`;
    }
    if (elements.reportLowStock) {
      elements.reportLowStock.textContent = `${lowStock} low stock`;
    }
  }

  function switchTab(nextTab) {
    activeTab = nextTab;
    for (const tab of elements.tabs) {
      const selected = tab.dataset.tab === activeTab;
      tab.setAttribute('aria-selected', selected ? 'true' : 'false');
    }
    for (const panel of elements.panels) {
      panel.hidden = panel.dataset.panel !== activeTab;
    }
  }

  function logWater(amountMl) {
    const now = new Date();
    const hh = String(now.getHours()).padStart(2, '0');
    const mm = String(now.getMinutes()).padStart(2, '0');
    state.waterLogs.unshift({
      time: `${hh}:${mm}`,
      amountMl: amountMl,
      context: 'quick log',
    });
    renderWaterState();
    renderReportPreview();
    showToast(`logged +${amountMl} ml water`);
  }

  function renderAll() {
    renderWaterState();
    renderTodayDoses();
    renderMedsLocker();
    renderReportPreview();
    switchTab(activeTab);
  }

  function wireEvents() {
    for (const tab of elements.tabs) {
      tab.addEventListener('click', () => {
        if (tab.dataset.tab) switchTab(tab.dataset.tab);
      });
    }

    for (const btn of elements.waterAddButtons) {
      btn.addEventListener('click', () => {
        const ml = Number(btn.dataset.waterAdd || '0');
        if (ml > 0 && ml <= 2000) logWater(ml);
      });
    }

    if (elements.resetDemoBtn) {
      elements.resetDemoBtn.addEventListener('click', () => {
        state = cloneInitialState();
        renderAll();
        showToast('demo vault state reset to starter seed');
      });
    }

    const modal = elements.reportModal;
    if (modal && elements.openReportBtn) {
      elements.openReportBtn.addEventListener('click', () => {
        renderReportPreview();
        if (typeof modal.showModal === 'function') {
          modal.showModal();
        }
      });
    }
    if (modal && elements.closeReportBtn) {
      elements.closeReportBtn.addEventListener('click', () => modal.close());
    }
    if (modal && elements.closeReportFooterBtn) {
      elements.closeReportFooterBtn.addEventListener('click', () => modal.close());
    }
    if (modal) {
      modal.addEventListener('click', (event) => {
        if (event.target === modal) {
          modal.close();
        }
      });
    }
  }

  if (elements.todayDoseList) {
    wireEvents();
    renderAll();
  }
})();
