(() => {
  'use strict';

  const Noctis = (globalThis.Noctis = globalThis.Noctis || {});

  // Complete CSS Color 4 named colors table (148 keywords)
  const NAMED_COLORS = {
    aliceblue: '#f0f8ff', antiquewhite: '#faebd7', aqua: '#00ffff', aquamarine: '#7fffd4',
    azure: '#f0ffff', beige: '#f5f5dc', bisque: '#ffe4c4', black: '#000000',
    blanchedalmond: '#ffebcd', blue: '#0000ff', blueviolet: '#8a2be2', brown: '#a52a2a',
    burlywood: '#deb887', cadetblue: '#5f9ea0', chartreuse: '#7fff00', chocolate: '#d2691e',
    coral: '#ff7f50', cornflowerblue: '#6495ed', cornsilk: '#fff8dc', crimson: '#dc143c',
    cyan: '#00ffff', darkblue: '#00008b', darkcyan: '#008b8b', darkgoldenrod: '#b8860b',
    darkgray: '#a9a9a9', darkgreen: '#006400', darkgrey: '#a9a9a9', darkkhaki: '#bdb76b',
    darkmagenta: '#8b008b', darkolivegreen: '#556b2f', darkorange: '#ff8c00', darkorchid: '#9932cc',
    darkred: '#8b0000', darksalmon: '#e9967a', darkseagreen: '#8fbc8f', darkslateblue: '#483d8b',
    darkslategray: '#2f4f4f', darkslategrey: '#2f4f4f', darkturquoise: '#00ced1', darkviolet: '#9400d3',
    deeppink: '#ff1493', deepskyblue: '#00bfff', dimgray: '#696969', dimgrey: '#696969',
    dodgerblue: '#1e90ff', firebrick: '#b22222', floralwhite: '#fffaf0', forestgreen: '#228b22',
    fuchsia: '#ff00ff', gainsboro: '#dcdcdc', ghostwhite: '#f8f8ff', gold: '#ffd700',
    goldenrod: '#daa520', gray: '#808080', green: '#008000', greenyellow: '#adff2f',
    grey: '#808080', honeydew: '#f0fff0', hotpink: '#ff69b4', indianred: '#cd5c5c',
    indigo: '#4b0082', ivory: '#fffff0', khaki: '#f0e68c', lavender: '#e6e6fa',
    lavenderblush: '#fff0f5', lawngreen: '#7cfc00', lemonchiffon: '#fffacd', lightblue: '#add8e6',
    lightcoral: '#f08080', lightcyan: '#e0ffff', lightgoldenrodyellow: '#fafad2', lightgray: '#d3d3d3',
    lightgreen: '#90ee90', lightgrey: '#d3d3d3', lightpink: '#ffb6c1', lightsalmon: '#ffa07a',
    lightseagreen: '#20b2aa', lightskyblue: '#87cefa', lightslategray: '#778899', lightslategrey: '#778899',
    lightsteelblue: '#b0c4de', lightyellow: '#ffffe0', lime: '#00ff00', limegreen: '#32cd32',
    linen: '#faf0e6', magenta: '#ff00ff', maroon: '#800000', mediumaquamarine: '#66cdaa',
    mediumblue: '#0000cd', mediumorchid: '#ba55d3', mediumpurple: '#9370db', mediumseagreen: '#3cb371',
    mediumslateblue: '#7b68ee', mediumspringgreen: '#00fa9a', mediumturquoise: '#48d1cc', mediumvioletred: '#c71585',
    midnightblue: '#191970', mintcream: '#f5fffa', mistyrose: '#ffe4e1', moccasin: '#ffe4b5',
    navajowhite: '#ffdead', navy: '#000080', oldlace: '#fdf5e6', olive: '#808000',
    olivedrab: '#6b8e23', orange: '#ffa500', orangered: '#ff4500', orchid: '#da70d6',
    palegoldenrod: '#eee8aa', palegreen: '#98fb98', paleturquoise: '#afeeee', palevioletred: '#db7093',
    papayawhip: '#ffefd5', peachpuff: '#ffdab9', peru: '#cd853f', pink: '#ffc0cb',
    plum: '#dda0dd', powderblue: '#b0e0e6', purple: '#800080', rebeccapurple: '#663399',
    red: '#ff0000', rosybrown: '#bc8f8f', royalblue: '#4169e1', saddlebrown: '#8b4513',
    salmon: '#fa8072', sandybrown: '#f4a460', seagreen: '#2e8b57', seashell: '#fff5ee',
    sienna: '#a0522d', silver: '#c0c0c0', skyblue: '#87ceeb', slateblue: '#6a5acd',
    slategray: '#708090', slategrey: '#708090', snow: '#fffafa', springgreen: '#00ff7f',
    steelblue: '#4682b4', tan: '#d2b48c', teal: '#008080', thistle: '#d8bfd8',
    tomato: '#ff6347', turquoise: '#40e0d0', violet: '#ee82ee', wheat: '#f5deb3',
    white: '#ffffff', whitesmoke: '#f5f5f5', yellow: '#ffff00', yellowgreen: '#9acd32'
  };

  function clamp01(v) {
    return v < 0 ? 0 : (v > 1 ? 1 : v);
  }

  function clamp(v, lo, hi) {
    return v < lo ? lo : (v > hi ? hi : v);
  }

  function srgbToLinear(c) {
    c = clamp01(c);
    return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  }

  function linearToSrgb(c) {
    c = clamp01(c);
    return c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
  }

  function relativeLuminance(rgb) {
    const r = srgbToLinear(rgb.r / 255);
    const g = srgbToLinear(rgb.g / 255);
    const b = srgbToLinear(rgb.b / 255);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  function contrastRatio(rgb1, rgb2) {
    const l1 = relativeLuminance(rgb1);
    const l2 = relativeLuminance(rgb2);
    const hi = Math.max(l1, l2);
    const lo = Math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }

  // Björn Ottosson OKLab conversions (sRGB D65)
  function linearSrgbToOklab(r, g, b) {
    const l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
    const m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
    const s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;

    const l_ = Math.cbrt(l);
    const m_ = Math.cbrt(m);
    const s_ = Math.cbrt(s);

    return {
      L: 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
      a: 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
      b: 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    };
  }

  function oklabToLinearSrgb(L, a, b) {
    const l_ = L + 0.3963377774 * a + 0.2158037573 * b;
    const m_ = L - 0.1055613458 * a - 0.0638541728 * b;
    const s_ = L - 0.0894841775 * a - 1.2914855480 * b;

    const l = l_ * l_ * l_;
    const m = m_ * m_ * m_;
    const s = s_ * s_ * s_;

    return {
      r: +4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      g: -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      b: -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    };
  }

  function rgbToOklch(rgb) {
    const ok = linearSrgbToOklab(
      srgbToLinear(rgb.r / 255),
      srgbToLinear(rgb.g / 255),
      srgbToLinear(rgb.b / 255)
    );
    const C = Math.hypot(ok.a, ok.b);
    let h = (Math.atan2(ok.b, ok.a) * 180) / Math.PI;
    if (h < 0) h += 360;
    return { L: ok.L, C, h: C < 1e-4 ? 0 : h, a: rgb.a ?? 1 };
  }

  function inSrgbGamut(lin) {
    const eps = -0.0005;
    const hi = 1.0005;
    return lin.r >= eps && lin.r <= hi && lin.g >= eps && lin.g <= hi && lin.b >= eps && lin.b <= hi;
  }

  // Hue- and lightness-preserving OKLCH -> sRGB gamut mapping via chroma binary search
  function oklchToRgb(L, C, h, alpha = 1) {
    L = clamp01(L);
    C = Math.max(0, C);
    if (L <= 0.001) return { r: 0, g: 0, b: 0, a: clamp01(alpha) };
    if (L >= 0.999) return { r: 255, g: 255, b: 255, a: clamp01(alpha) };

    const rad = (h * Math.PI) / 180;
    const cosH = Math.cos(rad);
    const sinH = Math.sin(rad);

    let lin = oklabToLinearSrgb(L, C * cosH, C * sinH);
    if (!inSrgbGamut(lin) && C > 0) {
      let lo = 0;
      let hi = C;
      for (let i = 0; i < 14; i++) {
        const mid = (lo + hi) * 0.5;
        const test = oklabToLinearSrgb(L, mid * cosH, mid * sinH);
        if (inSrgbGamut(test)) {
          lo = mid;
          lin = test;
        } else {
          hi = mid;
        }
      }
      if (!inSrgbGamut(lin)) {
        lin = oklabToLinearSrgb(L, lo * cosH, lo * sinH);
      }
    }

    return {
      r: Math.round(linearToSrgb(lin.r) * 255),
      g: Math.round(linearToSrgb(lin.g) * 255),
      b: Math.round(linearToSrgb(lin.b) * 255),
      a: clamp01(alpha)
    };
  }

  function hslToRgb(h, s, l, a = 1) {
    h = ((h % 360) + 360) % 360;
    s = clamp01(s);
    l = clamp01(l);
    const c = (1 - Math.abs(2 * l - 1)) * s;
    const x = c * (1 - Math.abs(((h / 60) % 2) - 1));
    const m = l - c / 2;
    let rp = 0, gp = 0, bp = 0;
    if (h < 60) { rp = c; gp = x; }
    else if (h < 120) { rp = x; gp = c; }
    else if (h < 180) { gp = c; bp = x; }
    else if (h < 240) { gp = x; bp = c; }
    else if (h < 300) { rp = x; bp = c; }
    else { rp = c; bp = x; }
    return {
      r: Math.round((rp + m) * 255),
      g: Math.round((gp + m) * 255),
      b: Math.round((bp + m) * 255),
      a: clamp01(a)
    };
  }

  function hwbToRgb(h, w, b, a = 1) {
    w = clamp01(w);
    b = clamp01(b);
    if (w + b >= 1) {
      const gray = Math.round((w / (w + b)) * 255);
      return { r: gray, g: gray, b: gray, a: clamp01(a) };
    }
    const base = hslToRgb(h, 1, 0.5, a);
    const f = 1 - w - b;
    return {
      r: Math.round(((base.r / 255) * f + w) * 255),
      g: Math.round(((base.g / 255) * f + w) * 255),
      b: Math.round(((base.b / 255) * f + w) * 255),
      a: clamp01(a)
    };
  }

  function parseAngle(token) {
    const t = token.trim().toLowerCase();
    if (t.endsWith('deg')) return parseFloat(t);
    if (t.endsWith('rad')) return (parseFloat(t) * 180) / Math.PI;
    if (t.endsWith('grad')) return parseFloat(t) * 0.9;
    if (t.endsWith('turn')) return parseFloat(t) * 360;
    return parseFloat(t);
  }

  function parseAlpha(token) {
    if (token === undefined || token === '') return 1;
    const t = token.trim();
    if (t.endsWith('%')) return clamp01(parseFloat(t) / 100);
    return clamp01(parseFloat(t));
  }

  function splitColorArgs(argStr) {
    const parts = argStr.trim().split('/');
    const main = parts[0].trim();
    const alpha = parts[1] !== undefined ? parts[1].trim() : undefined;
    const tokens = main.includes(',')
      ? main.split(',').map((s) => s.trim()).filter(Boolean)
      : main.split(/\s+/).map((s) => s.trim()).filter(Boolean);
    if (alpha !== undefined) return { tokens, alpha };
    if (tokens.length === 4) return { tokens: tokens.slice(0, 3), alpha: tokens[3] };
    return { tokens, alpha: undefined };
  }

  function parseHex(str) {
    const h = str.slice(1);
    if (h.length === 3) {
      return {
        r: parseInt(h[0] + h[0], 16),
        g: parseInt(h[1] + h[1], 16),
        b: parseInt(h[2] + h[2], 16),
        a: 1
      };
    }
    if (h.length === 4) {
      return {
        r: parseInt(h[0] + h[0], 16),
        g: parseInt(h[1] + h[1], 16),
        b: parseInt(h[2] + h[2], 16),
        a: parseInt(h[3] + h[3], 16) / 255
      };
    }
    if (h.length === 6) {
      return {
        r: parseInt(h.slice(0, 2), 16),
        g: parseInt(h.slice(2, 4), 16),
        b: parseInt(h.slice(4, 6), 16),
        a: 1
      };
    }
    if (h.length === 8) {
      return {
        r: parseInt(h.slice(0, 2), 16),
        g: parseInt(h.slice(2, 4), 16),
        b: parseInt(h.slice(4, 6), 16),
        a: parseInt(h.slice(6, 8), 16) / 255
      };
    }
    return null;
  }

  function parseColor(input) {
    if (!input || typeof input !== 'string') return null;
    const raw = input.trim().toLowerCase();
    if (!raw || raw === 'none' || raw === 'inherit' || raw === 'initial' || raw === 'unset' || raw === 'revert' || raw === 'currentcolor') {
      return null;
    }
    if (raw === 'transparent') return { r: 0, g: 0, b: 0, a: 0 };
    if (NAMED_COLORS[raw]) return parseHex(NAMED_COLORS[raw]);
    if (raw.startsWith('#')) {
      if (/^#[0-9a-f]{3,8}$/.test(raw)) return parseHex(raw);
      return null;
    }

    const fnMatch = raw.match(/^([a-z-]+)\((.*)\)$/);
    if (!fnMatch) return null;
    const fn = fnMatch[1];
    const body = fnMatch[2];

    if (fn === 'rgb' || fn === 'rgba') {
      const { tokens, alpha } = splitColorArgs(body);
      if (tokens.length < 3) return null;
      const chans = tokens.slice(0, 3).map((t) => (
        t.endsWith('%') ? clamp(parseFloat(t) * 2.55, 0, 255) : clamp(parseFloat(t), 0, 255)
      ));
      if (chans.some(Number.isNaN)) return null;
      return { r: Math.round(chans[0]), g: Math.round(chans[1]), b: Math.round(chans[2]), a: parseAlpha(alpha) };
    }

    if (fn === 'hsl' || fn === 'hsla') {
      const { tokens, alpha } = splitColorArgs(body);
      if (tokens.length < 3) return null;
      const h = parseAngle(tokens[0]);
      const s = parseFloat(tokens[1]) / 100;
      const l = parseFloat(tokens[2]) / 100;
      if ([h, s, l].some(Number.isNaN)) return null;
      return hslToRgb(h, s, l, parseAlpha(alpha));
    }

    if (fn === 'hwb') {
      const { tokens, alpha } = splitColorArgs(body);
      if (tokens.length < 3) return null;
      const h = parseAngle(tokens[0]);
      const w = parseFloat(tokens[1]) / 100;
      const b = parseFloat(tokens[2]) / 100;
      if ([h, w, b].some(Number.isNaN)) return null;
      return hwbToRgb(h, w, b, parseAlpha(alpha));
    }

    if (fn === 'oklch') {
      const { tokens, alpha } = splitColorArgs(body);
      if (tokens.length < 3) return null;
      const L = tokens[0].endsWith('%') ? parseFloat(tokens[0]) / 100 : parseFloat(tokens[0]);
      const C = tokens[1].endsWith('%') ? (parseFloat(tokens[1]) / 100) * 0.4 : parseFloat(tokens[1]);
      const h = tokens[2] === 'none' ? 0 : parseAngle(tokens[2]);
      if ([L, C, h].some(Number.isNaN)) return null;
      return oklchToRgb(L, C, h, parseAlpha(alpha));
    }

    if (fn === 'oklab') {
      const { tokens, alpha } = splitColorArgs(body);
      if (tokens.length < 3) return null;
      const L = tokens[0].endsWith('%') ? parseFloat(tokens[0]) / 100 : parseFloat(tokens[0]);
      const a = tokens[1].endsWith('%') ? (parseFloat(tokens[1]) / 100) * 0.4 : parseFloat(tokens[1]);
      const b = tokens[2].endsWith('%') ? (parseFloat(tokens[2]) / 100) * 0.4 : parseFloat(tokens[2]);
      if ([L, a, b].some(Number.isNaN)) return null;
      const C = Math.hypot(a, b);
      let h = (Math.atan2(b, a) * 180) / Math.PI;
      if (h < 0) h += 360;
      return oklchToRgb(L, C, h, parseAlpha(alpha));
    }

    if (fn === 'color') {
      const { tokens, alpha } = splitColorArgs(body);
      if (tokens.length >= 4 && tokens[0] === 'srgb') {
        const r = clamp01(parseFloat(tokens[1]));
        const g = clamp01(parseFloat(tokens[2]));
        const b = clamp01(parseFloat(tokens[3]));
        if ([r, g, b].some(Number.isNaN)) return null;
        return { r: Math.round(r * 255), g: Math.round(g * 255), b: Math.round(b * 255), a: parseAlpha(alpha) };
      }
      if (tokens.length >= 4 && tokens[0] === 'srgb-linear') {
        const r = linearToSrgb(parseFloat(tokens[1]));
        const g = linearToSrgb(parseFloat(tokens[2]));
        const b = linearToSrgb(parseFloat(tokens[3]));
        if ([r, g, b].some(Number.isNaN)) return null;
        return { r: Math.round(r * 255), g: Math.round(g * 255), b: Math.round(b * 255), a: parseAlpha(alpha) };
      }
    }

    return null;
  }

  function formatRgb(rgb) {
    const r = clamp(Math.round(rgb.r), 0, 255);
    const g = clamp(Math.round(rgb.g), 0, 255);
    const b = clamp(Math.round(rgb.b), 0, 255);
    const a = rgb.a === undefined ? 1 : clamp01(rgb.a);
    if (a >= 0.996) return `rgb(${r}, ${g}, ${b})`;
    return `rgba(${r}, ${g}, ${b}, ${Math.round(a * 1000) / 1000})`;
  }

  function formatHex(rgb) {
    const to2 = (n) => clamp(Math.round(n), 0, 255).toString(16).padStart(2, '0');
    return `#${to2(rgb.r)}${to2(rgb.g)}${to2(rgb.b)}`;
  }

  function compositeOver(fg, bg) {
    const fa = fg.a ?? 1;
    const ba = bg.a ?? 1;
    if (fa >= 0.999) return { r: fg.r, g: fg.g, b: fg.b, a: 1 };
    const outA = fa + ba * (1 - fa);
    if (outA <= 0.0001) return { r: 0, g: 0, b: 0, a: 0 };
    return {
      r: Math.round((fg.r * fa + bg.r * ba * (1 - fa)) / outA),
      g: Math.round((fg.g * fa + bg.g * ba * (1 - fa)) / outA),
      b: Math.round((fg.b * fa + bg.b * ba * (1 - fa)) / outA),
      a: outA
    };
  }

  function mixRgb(c1, c2, t) {
    t = clamp01(t);
    return {
      r: Math.round(c1.r + (c2.r - c1.r) * t),
      g: Math.round(c1.g + (c2.g - c1.g) * t),
      b: Math.round(c1.b + (c2.b - c1.b) * t),
      a: (c1.a ?? 1) + ((c2.a ?? 1) - (c1.a ?? 1)) * t
    };
  }

  function applyWarmthAndBrightness(ok, ctx, isBg) {
    const bFactor = (ctx.brightness ?? 100) / 100;
    const cFactor = (ctx.contrast ?? 100) / 100;
    const wAmt = (ctx.warmth ?? 0) / 100; // 0..0.5
    const sFactor = (ctx.saturation ?? 92) / 100;

    let L = ok.L;
    let C = ok.C;
    let h = ok.h;

    if (isBg) {
      L = clamp(L * (0.85 + 0.15 * bFactor) + (bFactor - 1) * 0.09, 0, 0.92);
      // Contrast slightly pulls dark backgrounds deeper
      if (cFactor > 1) L = Math.max(0, L - (cFactor - 1) * 0.055);
      else if (cFactor < 1) L = Math.min(0.45, L + (1 - cFactor) * 0.06);
    } else {
      L = clamp(L + (bFactor - 1) * 0.10, 0.15, 0.98);
      if (cFactor !== 1) {
        const pivot = 0.56;
        L = clamp(pivot + (L - pivot) * (1 + (cFactor - 1) * 0.42), 0.12, 0.99);
      }
    }

    // Scale chroma smoothly
    C = C * (isBg ? (0.88 + 0.12 * sFactor) : sFactor);

    // Subtle warmth shift in OKLab space (mix toward gentle amber, never muddy sepia)
    if (wAmt > 0.005) {
      const rad = (h * Math.PI) / 180;
      const a0 = C * Math.cos(rad);
      const b0 = C * Math.sin(rad);
      // Warm amber tint vector (hue ~70 deg)
      const shiftStrength = wAmt * (isBg ? 0.032 : 0.048);
      const a1 = a0 + shiftStrength * 0.34;
      const b1 = b0 + shiftStrength * 0.94;
      C = Math.hypot(a1, b1);
      h = (Math.atan2(b1, a1) * 180) / Math.PI;
      if (h < 0) h += 360;
      // Slightly soften peak blue channel glare on text/bg
      if (!isBg && h > 220 && h < 285) {
        C *= (1 - wAmt * 0.25);
      }
    }

    return { L, C, h };
  }

  function createThemeContext(config) {
    const preset = (config && config.preset) || (Noctis.PRESETS && Noctis.PRESETS.graphite) || {
      id: 'graphite',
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
    };

    const brightness = config?.brightness ?? 100;
    const contrast = config?.contrast ?? 100;
    const warmth = config?.warmth ?? 0;
    const saturation = config?.saturation ?? 92;
    const preserveAccents = config?.preserveAccents ?? true;

    const rawCtx = {
      preset,
      brightness,
      contrast,
      warmth,
      saturation,
      preserveAccents,
      minTextContrast: clamp(4.6 * (0.9 + 0.1 * (contrast / 100)), 4.5, 7.2),
      minMutedContrast: clamp(4.5, 4.5, 6.0),
      minBorderContrast: 1.35
    };

    const adjustToken = (hex, isBg) => {
      const rgb = parseColor(hex);
      const ok = rgbToOklch(rgb);
      const adj = applyWarmthAndBrightness(ok, rawCtx, isBg);
      return oklchToRgb(adj.L, adj.C, adj.h, 1);
    };

    rawCtx.tokens = {
      canvas: adjustToken(preset.canvas, true),
      surface: adjustToken(preset.surface, true),
      surfaceAlt: adjustToken(preset.surfaceAlt || preset.surface, true),
      elevated: adjustToken(preset.elevated, true),
      input: adjustToken(preset.input || preset.surface, true),
      border: adjustToken(preset.border, true),
      borderStrong: adjustToken(preset.borderStrong || preset.border, true),
      text: adjustToken(preset.text, false),
      textMuted: adjustToken(preset.textMuted, false),
      textSubtle: adjustToken(preset.textSubtle || preset.textMuted, false),
      accent: adjustToken(preset.accent, false),
      link: adjustToken(preset.link || preset.accent, false),
      scrollbarTrack: adjustToken(preset.scrollbarTrack || preset.canvas, true),
      scrollbarThumb: adjustToken(preset.scrollbarThumb || preset.borderStrong, true)
    };

    // Guarantee primary/muted/subtle text tokens always pass contrast over surface
    rawCtx.tokens.text = ensureContrast(rawCtx.tokens.text, rawCtx.tokens.surface, Math.max(8.5, rawCtx.minTextContrast));
    rawCtx.tokens.textMuted = ensureContrast(rawCtx.tokens.textMuted, rawCtx.tokens.elevated, 4.8);
    rawCtx.tokens.textSubtle = ensureContrast(rawCtx.tokens.textSubtle, rawCtx.tokens.surface, 4.5);
    rawCtx.tokens.link = ensureContrast(rawCtx.tokens.link, rawCtx.tokens.surface, 4.8);

    rawCtx.cssTokens = {};
    for (const [k, v] of Object.entries(rawCtx.tokens)) {
      rawCtx.cssTokens[k] = formatHex(v);
    }
    return rawCtx;
  }

  function ensureContrast(fgRgb, bgRgb, minRatio = 4.5) {
    if (!fgRgb || !bgRgb) return fgRgb;
    const effectiveBg = (bgRgb.a ?? 1) < 0.99 ? compositeOver(bgRgb, { r: 14, g: 17, b: 22, a: 1 }) : bgRgb;
    if (contrastRatio(fgRgb, effectiveBg) >= minRatio) return fgRgb;

    const bgLum = relativeLuminance(effectiveBg);
    const goLighter = bgLum < 0.32;
    const ok = rgbToOklch(fgRgb);
    let lo = goLighter ? ok.L : 0.04;
    let hi = goLighter ? 0.985 : ok.L;
    let best = fgRgb;

    // First try preserving hue and gently tapering chroma at high lightness
    const dirTest = oklchToRgb(goLighter ? 0.985 : 0.04, Math.min(ok.C, 0.04), ok.h, fgRgb.a ?? 1);
    if (contrastRatio(dirTest, effectiveBg) < minRatio) {
      // Opposite direction achieves higher contrast (e.g. bright yellow button -> dark text!)
      const altLight = !goLighter;
      const candidate = altLight ? { r: 244, g: 247, b: 252, a: fgRgb.a ?? 1 } : { r: 14, g: 17, b: 22, a: fgRgb.a ?? 1 };
      return contrastRatio(candidate, effectiveBg) >= contrastRatio(dirTest, effectiveBg) ? candidate : dirTest;
    }

    for (let i = 0; i < 14; i++) {
      const mid = (lo + hi) * 0.5;
      // Gently taper chroma near extremes so text stays clean & crisp
      const taper = goLighter ? (mid > 0.85 ? (1 - (mid - 0.85) * 2.2) : 1) : 1;
      const test = oklchToRgb(mid, ok.C * Math.max(0.25, taper), ok.h, fgRgb.a ?? 1);
      if (contrastRatio(test, effectiveBg) >= minRatio) {
        best = test;
        if (goLighter) hi = mid;
        else lo = mid;
      } else {
        if (goLighter) lo = mid;
        else hi = mid;
      }
    }
    return best;
  }

  function pickReadableOnBg(bgRgb, preferredTextRgb, ctx, minRatio = 4.6) {
    const effectiveBg = (bgRgb.a ?? 1) < 0.99 ? compositeOver(bgRgb, ctx.tokens.surface) : bgRgb;
    const white = { r: 246, g: 248, b: 252, a: preferredTextRgb?.a ?? 1 };
    const dark = { r: 13, g: 17, b: 23, a: preferredTextRgb?.a ?? 1 };

    if (preferredTextRgb) {
      const okBg = rgbToOklch(effectiveBg);
      const okFg = rgbToOklch(preferredTextRgb);
      if (contrastRatio(preferredTextRgb, effectiveBg) >= minRatio) {
        // Keep legible colored or white label on button
        if (okBg.C >= 0.08 || okFg.L >= 0.7 || okFg.L <= 0.3) return preferredTextRgb;
      }
    }

    const cWhite = contrastRatio(white, effectiveBg);
    const cDark = contrastRatio(dark, effectiveBg);
    return cWhite >= cDark ? white : dark;
  }

  /**
   * Transform a background color preserving layer hierarchy and brand/semantic hues.
   * role: 'canvas' | 'surface' | 'surface-alt' | 'elevated' | 'input' | 'table-head' | 'table-alt' | 'accent' | 'hover' | 'badge'
   */
  function transformBg(color, role = 'surface', ctx) {
    if (!color) return null;
    const alpha = color.a ?? 1;
    if (alpha <= 0.01) return { r: 0, g: 0, b: 0, a: 0 };

    const ok = rgbToOklch(color);
    const isNeutral = ok.C < 0.042;
    const isStrongAccent = ok.C >= 0.09 || (ok.C >= 0.068 && ok.L < 0.76 && ok.L > 0.25);

    // Subtle translucent washes (hover rows, skeleton overlays, modal backdrops)
    if (alpha < 0.72) {
      if (ok.L < 0.25 && alpha <= 0.22) {
        // Light-mode hover wash rgba(0,0,0,0.05) -> subtle cool-white wash rgba(255,255,255,0.065)
        const lift = clamp(alpha * 1.15, 0.04, 0.20);
        return { r: 225, g: 234, b: 250, a: lift };
      }
      if (ok.L < 0.22 && alpha > 0.22) {
        // Modal backdrop scrim: keep dark and deepen slightly
        return { r: 4, g: 6, b: 10, a: clamp(alpha * 1.25, 0.45, 0.80) };
      }
      if (ok.L > 0.80 && isNeutral) {
        // Frosted white bar rgba(255,255,255,0.85) or subtle white tint
        const target = role === 'canvas' ? ctx.tokens.canvas : ctx.tokens.surface;
        return { r: target.r, g: target.g, b: target.b, a: clamp(alpha, 0.08, 0.96) };
      }
    }

    // Already dark background
    if (ok.L <= 0.29) {
      if (isNeutral && ok.L < 0.09 && ctx.preset.id !== 'oled' && role !== 'canvas') {
        // Slightly lift harsh #000 cards on non-OLED presets
        const t = ctx.tokens.surface;
        return { r: t.r, g: t.g, b: t.b, a: alpha };
      }
      if (isStrongAccent && ctx.preserveAccents) {
        const adj = applyWarmthAndBrightness(ok, ctx, true);
        return oklchToRgb(Math.max(adj.L, 0.22), Math.min(adj.C, 0.16), adj.h, alpha);
      }
      return { r: color.r, g: color.g, b: color.b, a: alpha };
    }

    // Explicit semantic accents / buttons / badges (e.g. Avito CTA, eSchool grade badges)
    if (ctx.preserveAccents && (role === 'accent' || role === 'badge' || isStrongAccent)) {
      if (role === 'badge' || role === 'accent' || ok.L < 0.88) {
        // Keep hue exact, map luminance to rich dark-mode-comfortable range
        let targetL;
        if (ok.h >= 55 && ok.h <= 115) {
          // Yellow / amber stays clear and readable (never muddy olive brown!)
          targetL = ok.L > 0.78 ? 0.68 : clamp(ok.L * 0.82, 0.44, 0.66);
        } else if (ok.L > 0.84) {
          // Very pale saturated tint -> refined dark tint
          targetL = 0.30;
        } else {
          targetL = clamp(ok.L * 0.78, 0.32, 0.62);
        }
        const chromaScale = role === 'canvas' || role === 'surface' ? 0.52 : 0.84;
        const targetC = Math.min(ok.C * chromaScale, ok.h >= 55 && ok.h <= 115 ? 0.17 : 0.19);
        const adj = applyWarmthAndBrightness({ L: targetL, C: targetC, h: ok.h }, ctx, true);
        return oklchToRgb(adj.L, adj.C, adj.h, alpha);
      }
    }

    // Pale tinted surface (e.g. soft green grade highlight, pale blue info banner, soft red warning)
    if (!isNeutral && ok.L >= 0.72) {
      const tL = role === 'canvas'
        ? 0.19
        : clamp(0.22 + (1 - ok.L) * 0.36, 0.21, 0.33);
      const tC = clamp(ok.C * 0.65, 0.032, 0.088);
      const adj = applyWarmthAndBrightness({ L: tL, C: tC, h: ok.h }, ctx, true);
      return oklchToRgb(adj.L, adj.C, adj.h, alpha);
    }

    // Neutral light & mid-light surfaces: map carefully onto layered dark graphite depth!
    if (isNeutral) {
      const canvasTok = ctx.tokens.canvas;
      const surfaceTok = ctx.tokens.surface;
      const surfaceAltTok = ctx.tokens.surfaceAlt;
      const elevatedTok = ctx.tokens.elevated;
      const inputTok = ctx.tokens.input;

      let mapped;
      if (role === 'canvas') {
        if (ok.L >= 0.90) mapped = canvasTok;
        else if (ok.L >= 0.78) mapped = mixRgb(canvasTok, surfaceTok, 0.35);
        else mapped = mixRgb(surfaceTok, elevatedTok, clamp01((0.78 - ok.L) / 0.45));
      } else if (role === 'input') {
        mapped = ok.L >= 0.85 ? inputTok : mixRgb(inputTok, elevatedTok, 0.55);
      } else if (role === 'table-head') {
        mapped = ok.L >= 0.75 ? elevatedTok : mixRgb(surfaceAltTok, elevatedTok, 0.7);
      } else if (role === 'table-alt') {
        mapped = surfaceAltTok;
      } else if (role === 'hover') {
        mapped = mixRgb(elevatedTok, { r: 225, g: 234, b: 250, a: 1 }, 0.06);
      } else if (role === 'elevated') {
        if (ok.L >= 0.90) mapped = elevatedTok;
        else mapped = mixRgb(elevatedTok, ctx.tokens.borderStrong, clamp01((0.90 - ok.L) / 0.60) * 0.45);
      } else {
        // Default 'surface' role: pure white cards sit cleanly ABOVE canvas!
        if (ok.L >= 0.975) mapped = surfaceTok;
        else if (ok.L >= 0.93) mapped = surfaceAltTok;
        else if (ok.L >= 0.85) mapped = elevatedTok;
        else mapped = mixRgb(elevatedTok, ctx.tokens.borderStrong, clamp01((0.85 - ok.L) / 0.50) * 0.48);
      }
      return { r: mapped.r, g: mapped.g, b: mapped.b, a: alpha };
    }

    // Mid-tone muted non-neutral backgrounds (e.g., muted blue-grey headers, slate chips)
    const targetL = clamp(0.24 + (1 - ok.L) * 0.24, 0.22, 0.44);
    const targetC = clamp(ok.C * 0.72, 0.025, 0.13);
    const adj = applyWarmthAndBrightness({ L: targetL, C: targetC, h: ok.h }, ctx, true);
    return oklchToRgb(adj.L, adj.C, adj.h, alpha);
  }

  /**
   * Transform a text color against its effective (already transformed) dark background.
   */
  function transformText(color, effectiveBg, role = 'text', ctx) {
    if (!color) return null;
    const alpha = color.a ?? 1;
    if (alpha <= 0.01) return { r: 0, g: 0, b: 0, a: 0 };

    const bg = effectiveBg ? ((effectiveBg.a ?? 1) < 0.99 ? compositeOver(effectiveBg, ctx.tokens.canvas) : effectiveBg) : ctx.tokens.surface;
    const bgLum = relativeLuminance(bg);
    const okBg = rgbToOklch(bg);
    const okFg = rgbToOklch(color);
    const isNeutralFg = okFg.C < 0.04;

    // Text inside a bright/saturated colored button or grade badge (e.g., Avito CTA, eSchool 5/4/3/2 badge)
    if (bgLum > 0.24 || (okBg.C >= 0.095 && bgLum > 0.10)) {
      const picked = pickReadableOnBg(bg, color, ctx, 4.5);
      return { r: picked.r, g: picked.g, b: picked.b, a: Math.max(alpha, 0.96) };
    }

    // Already readable colored/light text on dark bg
    if (okFg.L >= 0.68 && contrastRatio(color, bg) >= ctx.minTextContrast) {
      if (isNeutralFg) {
        // Gently soften harsh #FFFFFF body text to calm off-white preset text
        const t = okFg.L >= 0.95 ? ctx.tokens.text : color;
        return { r: t.r, g: t.g, b: t.b, a: alpha };
      }
      const adj = applyWarmthAndBrightness(okFg, ctx, false);
      const out = ensureContrast(oklchToRgb(adj.L, Math.min(adj.C, 0.18), adj.h, alpha), bg, 4.6);
      return { ...out, a: alpha };
    }

    // Neutral dark/grey text -> crisp off-white primary / legible secondary / subtle
    if (isNeutralFg) {
      let target;
      if (role === 'link') {
        target = ctx.tokens.link;
      } else if (okFg.L <= 0.34) {
        target = ctx.tokens.text;
      } else if (okFg.L <= 0.56) {
        target = ctx.tokens.textMuted;
      } else {
        target = ctx.tokens.textSubtle;
      }
      const minR = role === 'placeholder' ? 4.5 : (okFg.L <= 0.34 ? Math.max(7.2, ctx.minTextContrast) : 4.6);
      const out = ensureContrast(target, bg, minR);
      return { ...out, a: alpha };
    }

    // Colored text (links, prices, green discount, red error, amber rating)
    let targetL = clamp(0.76 + (0.45 - Math.min(okFg.L, 0.45)) * 0.14, 0.72, 0.86);
    if (okFg.h >= 215 && okFg.h <= 285) {
      // Blues/purples need slightly higher OKLCH L to be crisp on dark graphite
      targetL = Math.max(targetL, 0.76);
    }
    const targetC = clamp(okFg.C * 0.86, 0.06, 0.175);
    const adj = applyWarmthAndBrightness({ L: targetL, C: targetC, h: okFg.h }, ctx, false);
    let out = oklchToRgb(adj.L, adj.C, adj.h, alpha);
    out = ensureContrast(out, bg, role === 'link' ? 4.8 : 4.6);
    return { ...out, a: alpha };
  }

  /**
   * Transform border/divider/outline colors to calm hairlines or readable accent strokes.
   */
  function transformBorder(color, effectiveBg, ctx, isAccentFocus = false) {
    if (!color) return null;
    const alpha = color.a ?? 1;
    if (alpha <= 0.01) return { r: 0, g: 0, b: 0, a: 0 };

    const bg = effectiveBg ? ((effectiveBg.a ?? 1) < 0.99 ? compositeOver(effectiveBg, ctx.tokens.canvas) : effectiveBg) : ctx.tokens.surface;
    const ok = rgbToOklch(color);
    const isNeutral = ok.C < 0.045;

    if (!isNeutral && ctx.preserveAccents) {
      const targetL = isAccentFocus ? 0.68 : clamp(0.46 + (1 - ok.L) * 0.2, 0.40, 0.66);
      const targetC = clamp(ok.C * 0.82, 0.045, 0.17);
      const adj = applyWarmthAndBrightness({ L: targetL, C: targetC, h: ok.h }, ctx, false);
      const rgb = oklchToRgb(adj.L, adj.C, adj.h, alpha);
      return isAccentFocus ? ensureContrast(rgb, bg, 3.0) : rgb;
    }

    // Translucent dark border rgba(0,0,0,0.12) -> soft translucent cool hairline
    if (ok.L < 0.25 && alpha < 0.5) {
      return { r: 175, g: 194, b: 224, a: clamp(alpha * 1.15, 0.09, 0.28) };
    }

    // Solid light/grey border (#eee, #ddd, #ccc, #e5e7eb)
    if (ok.L >= 0.72) {
      const target = ok.L >= 0.88 ? ctx.tokens.border : ctx.tokens.borderStrong;
      return { r: target.r, g: target.g, b: target.b, a: alpha };
    }

    // Already dark border: make sure it doesn't vanish completely on dark canvas
    if (contrastRatio(color, bg) < 1.25) {
      const target = ctx.tokens.border;
      return { r: target.r, g: target.g, b: target.b, a: alpha };
    }
    return color;
  }

  /**
   * Balanced top-level comma splitter for CSS value lists (gradients, shadows).
   */
  function splitTopLevelCommas(str) {
    const out = [];
    let depth = 0;
    let start = 0;
    let quote = null;
    for (let i = 0; i < str.length; i++) {
      const ch = str[i];
      if (quote) {
        if (ch === '\\') i++;
        else if (ch === quote) quote = null;
        continue;
      }
      if (ch === '"' || ch === "'") quote = ch;
      else if (ch === '(') depth++;
      else if (ch === ')') depth = Math.max(0, depth - 1);
      else if (ch === ',' && depth === 0) {
        out.push(str.slice(start, i));
        start = i + 1;
      }
    }
    out.push(str.slice(start));
    return out;
  }

  /**
   * Replace all color tokens inside a string segment (non-url parts).
   */
  const COLOR_TOKEN_RE = /(?:oklch|oklab|lch|lab|hwb|hsla?|rgba?|color)\([^()]*(?:\([^()]*\)[^()]*)*\)|#[0-9a-fA-F]{3,8}\b|\b[a-zA-Z]+\b/g;

  function isColorKeyword(word) {
    const low = word.toLowerCase();
    return low === 'transparent' || Object.prototype.hasOwnProperty.call(NAMED_COLORS, low);
  }

  function transformGradient(bgImageValue, role, ctx) {
    if (!bgImageValue || !/gradient\(/i.test(bgImageValue)) return bgImageValue;
    const layers = splitTopLevelCommas(bgImageValue);
    return layers.map((layer) => {
      const trimmed = layer.trim();
      const gradMatch = trimmed.match(/^((?:repeating-)?(?:linear|radial|conic)-gradient)\(([\s\S]*)\)$/i);
      if (!gradMatch) return layer;
      const fnName = gradMatch[1];
      const args = splitTopLevelCommas(gradMatch[2]);

      // Transform each stop while remembering opaque anchor RGB for transparent fade edges
      const parsedStops = args.map((arg) => {
        let found = null;
        const replaced = arg.replace(COLOR_TOKEN_RE, (tok) => {
          if (tok.includes('(') || tok.startsWith('#') || isColorKeyword(tok)) {
            const c = parseColor(tok);
            if (c) {
              const t = transformBg(c, role, ctx);
              found = { orig: c, transformed: t };
              return t ? formatRgb(t) : tok;
            }
          }
          return tok;
        });
        return { raw: arg, replaced, found };
      });

      // Fix fade-to-white masks: rgba(255,255,255,0) -> transparent matching nearest transformed stop RGB
      const solidAnchor = parsedStops.find((s) => s.found && (s.found.transformed?.a ?? 0) > 0.7)?.found?.transformed || ctx.tokens.surface;
      const finalArgs = parsedStops.map((s) => {
        if (s.found && s.found.orig.a <= 0.02 && relativeLuminance(s.found.orig) > 0.8) {
          return s.raw.replace(COLOR_TOKEN_RE, (tok) => {
            if (tok.includes('(') || tok.startsWith('#') || isColorKeyword(tok)) {
              const c = parseColor(tok);
              if (c && c.a <= 0.02) {
                return `rgba(${solidAnchor.r}, ${solidAnchor.g}, ${solidAnchor.b}, 0)`;
              }
            }
            return tok;
          });
        }
        return s.replaced;
      });

      return `${fnName}(${finalArgs.join(', ')})`;
    }).join(', ');
  }

  function transformShadow(shadowValue, ctx) {
    if (!shadowValue || shadowValue === 'none') return shadowValue;
    const layers = splitTopLevelCommas(shadowValue);
    return layers.map((layer) => {
      const isInset = /\binset\b/i.test(layer);
      return layer.replace(COLOR_TOKEN_RE, (tok) => {
        if (tok.includes('(') || tok.startsWith('#') || isColorKeyword(tok)) {
          const c = parseColor(tok);
          if (!c || c.a <= 0.01) return tok;
          if (isInset) {
            const b = transformBorder(c, ctx.tokens.surface, ctx, false);
            return b ? formatRgb(b) : tok;
          }
          const ok = rgbToOklch(c);
          if (ok.L > 0.65) {
            // Light outer glow / white card separator halo -> subtle dark border shadow
            return `rgba(0, 0, 0, ${clamp(c.a * 0.45, 0.16, 0.42)})`;
          }
          // Deepen normal dark drop shadows slightly so elevation stays visible on dark surfaces
          return `rgba(0, 0, 0, ${clamp(c.a * 1.65 + 0.12, 0.22, 0.72)})`;
        }
        return tok;
      });
    }).join(', ');
  }

  function isColorLight(color) {
    if (!color || (color.a ?? 1) <= 0.05) return false;
    return relativeLuminance(color) > 0.42;
  }

  function isColorDark(color) {
    if (!color || (color.a ?? 1) <= 0.05) return false;
    return relativeLuminance(color) < 0.22;
  }

  Noctis.color = {
    NAMED_COLORS,
    parseColor,
    formatRgb,
    formatHex,
    relativeLuminance,
    contrastRatio,
    rgbToOklch,
    oklchToRgb,
    compositeOver,
    mixRgb,
    createThemeContext,
    ensureContrast,
    pickReadableOnBg,
    transformBg,
    transformText,
    transformBorder,
    transformGradient,
    transformShadow,
    splitTopLevelCommas,
    isColorLight,
    isColorDark
  };
})();
