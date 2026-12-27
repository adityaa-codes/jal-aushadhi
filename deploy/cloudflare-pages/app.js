(function () {
  'use strict';

  const TARGET_ML = 2500;
  const BASE_WATER_ML = 1250;
  const STEP_ML = 250;

  let waterMl = BASE_WATER_ML;
  let eveningDone = false;
  let refilled = false;
  let toastTimer = null;

  const els = {
    addWaterBtn: document.getElementById('demoAddWaterBtn'),
    takeAllBtn: document.getElementById('demoTakeAllBtn'),
    takeAllLabel: document.getElementById('demoTakeAllLabel'),
    takeAllMirrors: Array.from(document.querySelectorAll('.js-take-all-mirror')),
    doseRatios: Array.from(document.querySelectorAll('.js-dose-ratio')),
    waterShorts: Array.from(document.querySelectorAll('.js-water-short')),
    waterCaptions: Array.from(document.querySelectorAll('.js-water-caption')),
    waterPcts: Array.from(document.querySelectorAll('.js-water-pct')),
    waterNow: document.getElementById('demoWaterNow'),
    waterNote: document.getElementById('demoWaterNote'),
    vesselLiquid: document.getElementById('demoVesselLiquid'),
    refillBadge: document.getElementById('demoRefillBadge'),
    refillRow: document.getElementById('demoRefillRow'),
    refillStock: document.getElementById('demoRefillStock'),
    refillBtn: document.getElementById('demoRefillBtn'),
    resetBtn: document.getElementById('demoResetBtn'),
    openBuildsBtn: document.getElementById('openBuildsBtn'),
    closeBuildsBtn: document.getElementById('closeBuildsBtn'),
    doneBuildsBtn: document.getElementById('doneBuildsBtn'),
    buildsModal: document.getElementById('buildsModal'),
    toast: document.getElementById('lpToast'),
  };

  function formatNumber(n) {
    return n.toLocaleString('en-US');
  }

  function showToast(msg) {
    if (!els.toast) return;
    if (toastTimer) window.clearTimeout(toastTimer);
    if (els.toast.textContent === msg) {
      els.toast.textContent = '';
      window.requestAnimationFrame(() => {
        els.toast.textContent = msg;
        els.toast.classList.add('is-visible');
      });
    } else {
      els.toast.textContent = msg;
      els.toast.classList.add('is-visible');
    }
    toastTimer = window.setTimeout(() => {
      els.toast.classList.remove('is-visible');
    }, 2400);
  }

  function updateVesselLevel(pct) {
    if (!els.vesselLiquid) return;
    const snapped = Math.min(100, Math.max(0, Math.round(pct / 10) * 10));
    els.vesselLiquid.className = `lp-vessel-liquid vessel-level-${snapped}`;
  }

  function render() {
    const pct = Math.min(100, Math.round((waterMl / TARGET_ML) * 100));
    const shortLabel = `${formatNumber(waterMl)} ml`;
    for (const el of els.waterShorts) el.textContent = shortLabel;
    for (const el of els.waterCaptions) {
      el.textContent = pct >= 100 ? 'goal reached' : `${pct}% of goal`;
    }
    for (const el of els.waterPcts) el.textContent = `${pct}%`;
    if (els.waterNow) els.waterNow.textContent = formatNumber(waterMl);
    if (els.waterNote) {
      els.waterNote.textContent =
        pct >= 100 ? 'daily goal reached' : 'gentle sips between meals';
    }
    updateVesselLevel(pct);

    const ratio = eveningDone ? '4/4' : '3/4';
    for (const el of els.doseRatios) el.textContent = ratio;
    if (els.takeAllLabel) {
      els.takeAllLabel.textContent = eveningDone ? 'all done' : 'take all 2';
    }
    if (els.takeAllBtn) {
      els.takeAllBtn.classList.toggle('lp-mini-btn--sage', !eveningDone);
      els.takeAllBtn.classList.toggle('lp-mini-btn--done', eveningDone);
    }
    for (const el of els.takeAllMirrors) {
      el.textContent = eveningDone ? 'all done' : 'take all 2';
      el.classList.toggle('lp-mini-btn--sage', !eveningDone);
      el.classList.toggle('lp-mini-btn--done', eveningDone);
    }

    if (els.refillBadge) {
      els.refillBadge.textContent = refilled ? 'stocked' : '1 low';
      els.refillBadge.classList.toggle('lp-tone-amber', !refilled);
      els.refillBadge.classList.toggle('lp-tone-sage', refilled);
    }
    if (els.refillRow) {
      els.refillRow.classList.toggle('lp-refill-item--amber', !refilled);
      els.refillRow.classList.toggle('lp-refill-item--done', refilled);
    }
    if (els.refillStock) {
      els.refillStock.textContent = refilled ? '19 left · strip' : '4 left · strip';
      els.refillStock.classList.toggle('lp-tone-amber', !refilled);
      els.refillStock.classList.toggle('lp-tone-sage', refilled);
    }
    if (els.refillBtn) {
      els.refillBtn.textContent = refilled ? 'refilled' : '+15 strip';
      els.refillBtn.classList.toggle('lp-mini-pill--amber', !refilled);
      els.refillBtn.classList.toggle('lp-mini-pill--done', refilled);
    }

    if (els.resetBtn) {
      const dirty = waterMl !== BASE_WATER_ML || eveningDone || refilled;
      els.resetBtn.classList.toggle('is-inactive', !dirty);
      els.resetBtn.setAttribute('aria-hidden', dirty ? 'false' : 'true');
      els.resetBtn.tabIndex = dirty ? 0 : -1;
    }
  }

  function wireScrollRevealFallback() {
    if (
      CSS.supports('(animation-timeline: view()) and (animation-range: entry)') ||
      !window.matchMedia('(prefers-reduced-motion: no-preference)').matches ||
      typeof IntersectionObserver !== 'function'
    ) {
      return;
    }
    const items = Array.from(document.querySelectorAll('.lp-reveal'));
    if (!items.length) return;
    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            entry.target.classList.remove('is-revealed-pending');
            entry.target.classList.add('is-revealed');
            observer.unobserve(entry.target);
          }
        }
      },
      { threshold: 0.12 }
    );
    for (const item of items) {
      const rect = item.getBoundingClientRect();
      if (rect.top > window.innerHeight * 0.92) {
        item.classList.add('is-revealed-pending');
      }
      observer.observe(item);
    }
  }

  function wireEvents() {
    if (els.addWaterBtn) {
      els.addWaterBtn.addEventListener('click', () => {
        if (waterMl >= TARGET_ML) {
          waterMl = BASE_WATER_ML;
          render();
          showToast('water preview reset to 1,250 ml');
          return;
        }
        waterMl = Math.min(TARGET_ML, waterMl + STEP_ML);
        render();
        showToast(`+${STEP_ML} ml logged · ${formatNumber(waterMl)} ml today`);
      });
    }

    if (els.takeAllBtn) {
      els.takeAllBtn.addEventListener('click', () => {
        eveningDone = !eveningDone;
        render();
        showToast(eveningDone ? 'took omega 3 and magnesium' : 'evening doses restored');
      });
    }

    if (els.refillBtn) {
      els.refillBtn.addEventListener('click', () => {
        refilled = !refilled;
        render();
        showToast(refilled ? 'refilled metformin +15 strip' : 'refill preview reset');
      });
    }

    if (els.resetBtn) {
      els.resetBtn.addEventListener('click', () => {
        waterMl = BASE_WATER_ML;
        eveningDone = false;
        refilled = false;
        render();
        showToast('preview reset');
      });
    }

    const modal = els.buildsModal;
    if (modal && els.openBuildsBtn) {
      els.openBuildsBtn.addEventListener('click', () => {
        if (typeof modal.showModal === 'function') {
          modal.showModal();
        }
      });
    }
    if (modal && els.closeBuildsBtn) {
      els.closeBuildsBtn.addEventListener('click', () => modal.close());
    }
    if (modal && els.doneBuildsBtn) {
      els.doneBuildsBtn.addEventListener('click', () => modal.close());
    }
    // Fallback for browsers without native dialog closedby="any"
    if (modal && !('closedBy' in modal)) {
      modal.addEventListener('click', (event) => {
        if (event.target === modal) modal.close();
      });
    }
  }

  if (els.addWaterBtn || els.buildsModal) {
    render();
    wireEvents();
    wireScrollRevealFallback();
  }
})();
