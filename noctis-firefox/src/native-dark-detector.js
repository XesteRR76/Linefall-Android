(() => {
  'use strict';

  const Noctis = (globalThis.Noctis = globalThis.Noctis || {});

  const DARK_TOKEN_RE = /(?:^|[-_\s])(dark|night|midnight|dim|obsidian|dracula|nord|slate-dark|theme-dark)(?:$|[-_\s])/i;
  const LIGHT_TOKEN_RE = /(?:^|[-_\s])(light|day|bright|paper|white|theme-light)(?:$|[-_\s])/i;
  const THEME_ATTRS = ['data-theme', 'data-color-mode', 'data-bs-theme', 'data-mode', 'theme', 'color-mode', 'data-ui-theme', 'data-appearance'];

  function resolveEffectiveBgForElement(el) {
    const { parseColor, compositeOver } = Noctis.color;
    const layers = [];
    let cur = el;
    while (cur && cur.nodeType === 1) {
      let cs;
      try {
        cs = getComputedStyle(cur);
      } catch {
        break;
      }
      const bg = parseColor(cs.backgroundColor);
      if (bg && bg.a > 0.01) {
        layers.push(bg);
        if (bg.a >= 0.99) break;
      }
      cur = cur.parentElement;
    }
    // Browser default canvas is white unless color-scheme: dark
    let base = { r: 255, g: 255, b: 255, a: 1 };
    const root = document.documentElement;
    if (root) {
      try {
        const rootCs = getComputedStyle(root);
        if (/\bdark\b/.test(rootCs.colorScheme || '')) {
          base = { r: 18, g: 18, b: 20, a: 1 };
        }
      } catch {
        // ignore
      }
    }
    let result = base;
    for (let i = layers.length - 1; i >= 0; i--) {
      result = compositeOver(layers[i], result);
    }
    return result;
  }

  function hasDarkAttribute(el) {
    if (!el || !el.getAttribute) return { dark: false, light: false };
    const cls = typeof el.className === 'string' ? el.className : '';
    let dark = false;
    let light = false;

    if (DARK_TOKEN_RE.test(cls) && !LIGHT_TOKEN_RE.test(cls)) dark = true;
    else if (LIGHT_TOKEN_RE.test(cls) && !DARK_TOKEN_RE.test(cls)) light = true;

    for (const attr of THEME_ATTRS) {
      const val = el.getAttribute(attr);
      if (!val) continue;
      if (DARK_TOKEN_RE.test(val) && !LIGHT_TOKEN_RE.test(val)) dark = true;
      else if (LIGHT_TOKEN_RE.test(val) && !DARK_TOKEN_RE.test(val)) light = true;
    }
    return { dark, light };
  }

  function sampleViewportLuminance() {
    const { parseColor, relativeLuminance, compositeOver } = Noctis.color;
    const vw = window.innerWidth || 1280;
    const vh = window.innerHeight || 720;

    // Default fallback base luminance (white unless root color-scheme is strictly dark)
    let rootColorSchemeDark = false;
    const root = document.documentElement;
    const body = document.body;
    if (!root || !body) {
      return { ready: false, confidence: 0, isDark: false, reason: 'no-body' };
    }

    const rootCs = getComputedStyle(root);
    const bodyCs = getComputedStyle(body);
    rootColorSchemeDark = (rootCs.colorScheme || '').trim() === 'dark' ||
      ((rootCs.colorScheme || '').includes('dark') && window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches);

    const baseBg = rootColorSchemeDark
      ? { r: 18, g: 18, b: 18, a: 1 }
      : { r: 255, g: 255, b: 255, a: 1 };

    // Collect real visible samples on a stratified 5x5 grid avoiding tiny badges/images
    const bgSamples = [];
    const textSamples = [];
    const xCoords = [0.06, 0.25, 0.50, 0.75, 0.94];
    const yCoords = [0.08, 0.26, 0.50, 0.74, 0.92];

    for (const fx of xCoords) {
      for (const fy of yCoords) {
        const x = Math.min(vw - 1, Math.max(0, Math.round(vw * fx)));
        const y = Math.min(vh - 1, Math.max(0, Math.round(vh * fy)));
        let stack = [];
        try {
          stack = document.elementsFromPoint(x, y);
        } catch {
          continue;
        }
        // Skip our own UI or media elements when finding surface background
        let bgLayer = baseBg;
        const colorStack = [];
        for (const node of stack) {
          if (!node || node.nodeType !== 1) continue;
          if (node.hasAttribute('data-noctis-ui')) continue;
          const tag = node.tagName;
          if (tag === 'IMG' || tag === 'VIDEO' || tag === 'CANVAS' || tag === 'SVG' || tag === 'PATH') {
            break;
          }
          const cs = getComputedStyle(node);
          const bg = parseColor(cs.backgroundColor);
          if (bg && bg.a > 0.02) {
            colorStack.push(bg);
            if (bg.a >= 0.99) break;
          }
        }
        if (colorStack.length > 0) {
          const topIsOpaque = colorStack[colorStack.length - 1].a >= 0.99;
          bgLayer = topIsOpaque ? colorStack[colorStack.length - 1] : baseBg;
          const startIdx = topIsOpaque ? colorStack.length - 2 : colorStack.length - 1;
          for (let i = startIdx; i >= 0; i--) {
            bgLayer = compositeOver(colorStack[i], bgLayer);
          }
          bgSamples.push(relativeLuminance(bgLayer));
        } else {
          bgSamples.push(relativeLuminance(baseBg));
        }
      }
    }

    // Also inspect key structural shells (handles transparent body with dark <main>/#__next like ChatGPT!)
    const shellSelectors = ['html', 'body', 'main', '[role="main"]', '#__next', '#app', '#root', 'article', 'header', 'nav', 'aside'];
    const shellLums = [];
    for (const sel of shellSelectors) {
      const el = document.querySelector(sel);
      if (!el) continue;
      const rect = el.getBoundingClientRect();
      if (rect.width < 120 || rect.height < 60) continue;
      const area = Math.min(rect.width, vw) * Math.min(rect.height, vh);
      const cs = getComputedStyle(el);
      const bg = parseColor(cs.backgroundColor);
      if (bg && bg.a > 0.5) {
        const comp = bg.a >= 0.99 ? bg : compositeOver(bg, baseBg);
        shellLums.push({ lum: relativeLuminance(comp), weight: Math.max(1, area / (vw * vh)) });
      }
      const fg = parseColor(cs.color);
      if (fg && fg.a > 0.5) {
        textSamples.push(relativeLuminance(fg));
      }
    }

    // Sample text luminance from visible paragraphs/headings/buttons/links
    const textEls = document.querySelectorAll('h1, h2, h3, p, a, li, td, button, span');
    let count = 0;
    for (const el of textEls) {
      if (count >= 40) break;
      if (el.hasAttribute('data-noctis-ui')) continue;
      const text = el.textContent;
      if (!text || text.trim().length < 2) continue;
      const rect = el.getBoundingClientRect();
      if (rect.width === 0 || rect.height === 0 || rect.bottom < 0 || rect.top > vh) continue;
      const fg = parseColor(getComputedStyle(el).color);
      if (fg && fg.a > 0.5) {
        textSamples.push(relativeLuminance(fg));
        count++;
      }
    }

    const avgGridLum = bgSamples.length ? bgSamples.reduce((a, b) => a + b, 0) / bgSamples.length : 1;
    const darkFraction = bgSamples.length ? bgSamples.filter((l) => l < 0.14).length / bgSamples.length : 0;
    const brightFraction = bgSamples.length ? bgSamples.filter((l) => l > 0.65).length / bgSamples.length : 0;

    let shellWeightedLum = avgGridLum;
    if (shellLums.length) {
      const totalW = shellLums.reduce((s, x) => s + x.weight, 0);
      shellWeightedLum = shellLums.reduce((s, x) => s + x.lum * x.weight, 0) / totalW;
    }

    const lightTextFraction = textSamples.length
      ? textSamples.filter((l) => l > 0.45).length / textSamples.length
      : 0;

    // Signals from html/body metadata
    const metaScheme = document.querySelector('meta[name="color-scheme"]')?.getAttribute('content') || '';
    const metaOnlyDark = /^\s*dark\s*$/i.test(metaScheme);
    const cssOnlyDark = (rootCs.colorScheme || '').trim() === 'dark' || (bodyCs.colorScheme || '').trim() === 'dark';
    const rootAttr = hasDarkAttribute(root);
    const bodyAttr = hasDarkAttribute(body);
    const hasDarkMarker = rootAttr.dark || bodyAttr.dark || metaOnlyDark || cssOnlyDark;
    const hasLightMarker = (rootAttr.light || bodyAttr.light) && !rootAttr.dark && !bodyAttr.dark;

    // Compute final verdict: visual reality ALWAYS overrides false markers!
    // Example 1: ChatGPT dark mode -> darkFraction >= 0.70, avgGridLum < 0.08, lightTextFraction > 0.60 -> NATIVE DARK!
    // Example 2: Hybrid false-positive -> class="dark" or color-scheme meta on white canvas -> brightFraction >= 0.55 -> LIGHT!
    let isDark = false;
    let reason = 'light-canvas';
    let confidence = 0.8;

    if (brightFraction >= 0.55 && avgGridLum > 0.55) {
      // Unambiguously bright page — NEVER fooled by false meta/class markers!
      isDark = false;
      reason = 'bright-visual-canvas';
      confidence = 0.96;
    } else if (darkFraction >= 0.64 && avgGridLum < 0.14) {
      // Unambiguously dark visual canvas
      isDark = true;
      reason = hasDarkMarker ? 'dark-canvas-and-marker' : 'dark-visual-canvas';
      confidence = 0.97;
    } else if (shellWeightedLum < 0.12 && darkFraction >= 0.48 && lightTextFraction >= 0.45) {
      // Dark shell (e.g., ChatGPT with large light media cards or chat images)
      isDark = true;
      reason = 'dark-shell-light-text';
      confidence = 0.92;
    } else if (hasDarkMarker && !hasLightMarker && avgGridLum < 0.24 && lightTextFraction >= 0.40) {
      isDark = true;
      reason = 'marker-plus-low-lum';
      confidence = 0.88;
    } else if (avgGridLum < 0.10 && lightTextFraction >= 0.35) {
      isDark = true;
      reason = 'very-low-lum-canvas';
      confidence = 0.90;
    } else {
      isDark = false;
      reason = 'light-or-mixed';
      confidence = 0.75;
    }

    return {
      ready: true,
      isDark,
      reason,
      confidence,
      metrics: {
        avgGridLum: Math.round(avgGridLum * 1000) / 1000,
        shellWeightedLum: Math.round(shellWeightedLum * 1000) / 1000,
        darkFraction: Math.round(darkFraction * 1000) / 1000,
        brightFraction: Math.round(brightFraction * 1000) / 1000,
        lightTextFraction: Math.round(lightTextFraction * 1000) / 1000,
        hasDarkMarker,
        hasLightMarker
      }
    };
  }

  Noctis.detector = {
    sampleViewportLuminance,
    resolveEffectiveBgForElement,
    hasDarkAttribute
  };
})();
