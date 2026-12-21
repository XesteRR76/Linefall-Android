(() => {
  'use strict';

  const Noctis = (globalThis.Noctis = globalThis.Noctis || {});

  const PRESETS = {
    graphite: {
      id: 'graphite',
      label: 'Графит',
      subtitle: 'Спокойный слейт',
      canvas: '#0E1116',
      surface: '#151921',
      surfaceAlt: '#191E28',
      elevated: '#1E2430',
      input: '#171C26',
      border: '#2C3444',
      borderStrong: '#3E495F',
      text: '#E6EAF2',
      textMuted: '#9BA5B6',
      textSubtle: '#7E899B',
      accent: '#68A4FF',
      accentBg: '#1D3354',
      link: '#7CB2FF',
      selection: '#264470',
      scrollbarTrack: '#11151C',
      scrollbarThumb: '#3C4659',
      hueShift: 222,
      baseChroma: 0.012
    },
    oled: {
      id: 'oled',
      label: 'OLED',
      subtitle: 'Глубокий чёрный',
      canvas: '#000000',
      surface: '#0B0D11',
      surfaceAlt: '#101319',
      elevated: '#161A22',
      input: '#12151C',
      border: '#262C37',
      borderStrong: '#3A4354',
      text: '#ECEFF5',
      textMuted: '#9DA7B8',
      textSubtle: '#828C9E',
      accent: '#6CA8FF',
      accentBg: '#162947',
      link: '#82B8FF',
      selection: '#203C66',
      scrollbarTrack: '#050608',
      scrollbarThumb: '#373F4E',
      hueShift: 220,
      baseChroma: 0.008
    },
    charcoal: {
      id: 'charcoal',
      label: 'Уголь',
      subtitle: 'Нейтральный серый',
      canvas: '#121214',
      surface: '#19191C',
      surfaceAlt: '#1E1E22',
      elevated: '#252529',
      input: '#1C1C20',
      border: '#323238',
      borderStrong: '#46464F',
      text: '#EBEBEE',
      textMuted: '#A4A4AE',
      textSubtle: '#878791',
      accent: '#7AA8F8',
      accentBg: '#23304A',
      link: '#8CB4FA',
      selection: '#2D3E5E',
      scrollbarTrack: '#141416',
      scrollbarThumb: '#43434B',
      hueShift: 240,
      baseChroma: 0.003
    },
    'slate-warm': {
      id: 'slate-warm',
      label: 'Тёплый',
      subtitle: 'Мягкая ночь',
      canvas: '#141210',
      surface: '#1C1916',
      surfaceAlt: '#211E1A',
      elevated: '#282420',
      input: '#1F1B18',
      border: '#38322C',
      borderStrong: '#4E463E',
      text: '#EDE7DF',
      textMuted: '#AEA498',
      textSubtle: '#91877B',
      accent: '#E0A365',
      accentBg: '#3B2B1C',
      link: '#E6B27A',
      selection: '#4A3623',
      scrollbarTrack: '#161411',
      scrollbarThumb: '#4A4239',
      hueShift: 65,
      baseChroma: 0.01
    },
    midnight: {
      id: 'midnight',
      label: 'Полночь',
      subtitle: 'Индиго-графит',
      canvas: '#0C0F19',
      surface: '#121726',
      surfaceAlt: '#161C2E',
      elevated: '#1C243A',
      input: '#151B2B',
      border: '#2A3550',
      borderStrong: '#3C4B70',
      text: '#E6ECFA',
      textMuted: '#99A7C8',
      textSubtle: '#7E8CAD',
      accent: '#83A8FF',
      accentBg: '#1F2F57',
      link: '#92B4FF',
      selection: '#283F73',
      scrollbarTrack: '#0E121E',
      scrollbarThumb: '#3A476A',
      hueShift: 262,
      baseChroma: 0.022
    }
  };

  const DEFAULT_SETTINGS = {
    version: 1,
    enabled: true,
    followSystem: false,
    preset: 'graphite',
    brightness: 100,    // 70..130
    contrast: 100,      // 80..135
    warmth: 0,          // 0..50
    saturation: 92,     // 50..120
    imageDim: 92,       // 65..100
    lightenMonoIcons: true,
    preserveAccents: true,
    autoSkipNativeDark: true,
    styleIframes: true,
    siteRules: {}
    // siteRules[hostname] = {
    //   mode: 'auto' | 'force' | 'filter' | 'off',
    //   preset?: string,
    //   brightness?: number,
    //   contrast?: number,
    //   warmth?: number,
    //   saturation?: number,
    //   imageDim?: number,
    //   selectors?: { [cssSelector]: 'protect' | 'invert' | 'dim' | 'clear-bg' },
    //   customCss?: string
    // }
  };

  const MAX_DOMAIN_CACHE = 500;
  const DOMAIN_CACHE_TTL_MS = 1000 * 60 * 60 * 24 * 14; // 14 days

  const STORAGE_KEYS = {
    settings: 'noctis_settings_v1',
    domainCache: 'noctis_domain_cache_v1'
  };

  const VALID_MODES = new Set(['auto', 'force', 'filter', 'off']);
  const VALID_SELECTOR_ACTIONS = new Set(['protect', 'invert', 'dim', 'clear-bg']);

  function clampNumber(val, min, max, fallback) {
    const n = Number(val);
    if (!Number.isFinite(n)) return fallback;
    return Math.min(max, Math.max(min, Math.round(n)));
  }

  function normalizeHostname(raw) {
    if (!raw || typeof raw !== 'string') return '';
    let host = raw.trim().toLowerCase();
    try {
      if (host.includes('://')) {
        host = new URL(host).hostname.toLowerCase();
      }
    } catch {
      // Keep raw fallback
    }
    host = host.replace(/^\*\./, '').replace(/\.$/, '').split('/')[0].split(':')[0];
    return host;
  }

  function getPreset(id) {
    return PRESETS[id] || PRESETS.graphite;
  }

  function sanitizeSiteRule(rule) {
    if (!rule || typeof rule !== 'object') return null;
    const out = {};
    if (VALID_MODES.has(rule.mode)) out.mode = rule.mode;
    if (rule.preset && PRESETS[rule.preset]) out.preset = rule.preset;
    if (rule.brightness !== undefined) out.brightness = clampNumber(rule.brightness, 70, 130, 100);
    if (rule.contrast !== undefined) out.contrast = clampNumber(rule.contrast, 80, 135, 100);
    if (rule.warmth !== undefined) out.warmth = clampNumber(rule.warmth, 0, 50, 0);
    if (rule.saturation !== undefined) out.saturation = clampNumber(rule.saturation, 50, 120, 92);
    if (rule.imageDim !== undefined) out.imageDim = clampNumber(rule.imageDim, 65, 100, 92);
    if (rule.selectors && typeof rule.selectors === 'object') {
      const cleanSelectors = {};
      for (const [sel, action] of Object.entries(rule.selectors)) {
        if (typeof sel === 'string' && sel.trim() && sel.length <= 400 && VALID_SELECTOR_ACTIONS.has(action)) {
          cleanSelectors[sel.trim()] = action;
        }
      }
      if (Object.keys(cleanSelectors).length > 0) {
        out.selectors = cleanSelectors;
      }
    }
    if (typeof rule.customCss === 'string' && rule.customCss.trim()) {
      out.customCss = rule.customCss.slice(0, 20000);
    }
    return Object.keys(out).length > 0 ? out : null;
  }

  function sanitizeSettings(raw) {
    const base = { ...DEFAULT_SETTINGS, siteRules: {} };
    if (!raw || typeof raw !== 'object') return base;
    base.enabled = typeof raw.enabled === 'boolean' ? raw.enabled : DEFAULT_SETTINGS.enabled;
    base.followSystem = typeof raw.followSystem === 'boolean' ? raw.followSystem : DEFAULT_SETTINGS.followSystem;
    base.preset = PRESETS[raw.preset] ? raw.preset : DEFAULT_SETTINGS.preset;
    base.brightness = clampNumber(raw.brightness, 70, 130, DEFAULT_SETTINGS.brightness);
    base.contrast = clampNumber(raw.contrast, 80, 135, DEFAULT_SETTINGS.contrast);
    base.warmth = clampNumber(raw.warmth, 0, 50, DEFAULT_SETTINGS.warmth);
    base.saturation = clampNumber(raw.saturation, 50, 120, DEFAULT_SETTINGS.saturation);
    base.imageDim = clampNumber(raw.imageDim, 65, 100, DEFAULT_SETTINGS.imageDim);
    base.lightenMonoIcons = typeof raw.lightenMonoIcons === 'boolean' ? raw.lightenMonoIcons : DEFAULT_SETTINGS.lightenMonoIcons;
    base.preserveAccents = typeof raw.preserveAccents === 'boolean' ? raw.preserveAccents : DEFAULT_SETTINGS.preserveAccents;
    base.autoSkipNativeDark = typeof raw.autoSkipNativeDark === 'boolean' ? raw.autoSkipNativeDark : DEFAULT_SETTINGS.autoSkipNativeDark;
    base.styleIframes = typeof raw.styleIframes === 'boolean' ? raw.styleIframes : DEFAULT_SETTINGS.styleIframes;

    if (raw.siteRules && typeof raw.siteRules === 'object') {
      for (const [hostKey, rule] of Object.entries(raw.siteRules)) {
        const host = normalizeHostname(hostKey);
        if (!host) continue;
        const clean = sanitizeSiteRule(rule);
        if (clean) base.siteRules[host] = clean;
      }
    }
    return base;
  }

  function matchSiteRule(settings, hostname) {
    const host = normalizeHostname(hostname);
    if (!host || !settings || !settings.siteRules) {
      return { host, rule: null, matchedKey: null };
    }
    if (settings.siteRules[host]) {
      return { host, rule: settings.siteRules[host], matchedKey: host };
    }
    // Check parent domains: sub.avito.ru -> avito.ru
    const parts = host.split('.');
    for (let i = 1; i < parts.length - 1; i++) {
      const parent = parts.slice(i).join('.');
      if (settings.siteRules[parent]) {
        return { host, rule: settings.siteRules[parent], matchedKey: parent };
      }
    }
    return { host, rule: null, matchedKey: null };
  }

  function resolveEffectiveConfig(settings, hostname, systemPrefersDark = true) {
    const clean = sanitizeSettings(settings);
    const { host, rule, matchedKey } = matchSiteRule(clean, hostname);
    const mode = rule?.mode || 'auto';
    const globalActive = clean.enabled && (!clean.followSystem || systemPrefersDark);

    const effective = {
      host,
      matchedKey,
      globalEnabled: clean.enabled,
      globalActive,
      mode,
      active: mode === 'force' ? true : (mode === 'off' ? false : globalActive),
      presetId: rule?.preset || clean.preset,
      preset: getPreset(rule?.preset || clean.preset),
      brightness: rule?.brightness ?? clean.brightness,
      contrast: rule?.contrast ?? clean.contrast,
      warmth: rule?.warmth ?? clean.warmth,
      saturation: rule?.saturation ?? clean.saturation,
      imageDim: rule?.imageDim ?? clean.imageDim,
      lightenMonoIcons: clean.lightenMonoIcons,
      preserveAccents: clean.preserveAccents,
      autoSkipNativeDark: mode === 'force' ? false : clean.autoSkipNativeDark,
      styleIframes: clean.styleIframes,
      selectors: rule?.selectors || {},
      customCss: rule?.customCss || '',
      hasSiteOverrides: Boolean(rule)
    };
    return effective;
  }

  function isSpecialUrl(url) {
    if (!url || typeof url !== 'string') return true;
    return /^(about|moz-extension|chrome|resource|view-source|data|javascript|blob):/i.test(url) ||
      /^https:\/\/(addons\.mozilla\.org|accounts\.firefox\.com)/i.test(url);
  }

  function pruneDomainCache(cache, now = Date.now()) {
    if (!cache || typeof cache !== 'object') return {};
    const entries = Object.entries(cache).filter(([, entry]) => (
      entry &&
      typeof entry === 'object' &&
      (entry.state === 'native-dark' || entry.state === 'light') &&
      typeof entry.ts === 'number' &&
      (now - entry.ts) < DOMAIN_CACHE_TTL_MS
    ));
    entries.sort((a, b) => b[1].ts - a[1].ts);
    const pruned = {};
    for (const [k, v] of entries.slice(0, MAX_DOMAIN_CACHE)) {
      pruned[k] = v;
    }
    return pruned;
  }

  Noctis.PRESETS = PRESETS;
  Noctis.DEFAULT_SETTINGS = DEFAULT_SETTINGS;
  Noctis.STORAGE_KEYS = STORAGE_KEYS;
  Noctis.MAX_DOMAIN_CACHE = MAX_DOMAIN_CACHE;
  Noctis.clampNumber = clampNumber;
  Noctis.normalizeHostname = normalizeHostname;
  Noctis.getPreset = getPreset;
  Noctis.sanitizeSiteRule = sanitizeSiteRule;
  Noctis.sanitizeSettings = sanitizeSettings;
  Noctis.matchSiteRule = matchSiteRule;
  Noctis.resolveEffectiveConfig = resolveEffectiveConfig;
  Noctis.isSpecialUrl = isSpecialUrl;
  Noctis.pruneDomainCache = pruneDomainCache;
})();
