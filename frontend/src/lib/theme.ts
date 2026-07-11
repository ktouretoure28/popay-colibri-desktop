// ────────────────────────────────────────────────────────────────────────
//  Runtime personalisation (Client Zone) — colour, font, text size
// ────────────────────────────────────────────────────────────────────────
// The design system keys off CSS variables: `--blue`/`--blue-dark` (accent),
// `--font-display`/`--font-body` (fonts). We override those on <html> from the
// company's saved settings. Text size uses a zoom variable scoped to `.cz`.
// Semantic colours (green/red/amber) are never touched. Safe presets only.

const DEFAULT_BLUE_DARK = "#0070C0";

export type Theme = { accent?: string | null; font?: string | null; textsize?: string | null };

// Curated, locally-available font stacks (no external download / CDN).
export const FONT_STACKS: Record<string, string> = {
  poppins: "",                                                    // "" = keep DS default (Poppins/Calibri)
  system: 'system-ui, -apple-system, "Segoe UI", Roboto, Helvetica, Arial, sans-serif',
  grotesque: '"Helvetica Neue", Arial, "Liberation Sans", sans-serif',
  serif: 'Georgia, "Times New Roman", Times, serif',
};
export const FONT_LABELS: Record<string, string> = {
  poppins: "Popay (Poppins)", system: "Système", grotesque: "Grotesque", serif: "Serif",
};
// Text size presets -> zoom factor (safe bounds).
export const TEXTSIZE_ZOOM: Record<string, number> = { compact: 0.92, normal: 1, large: 1.08 };
export const TEXTSIZE_LABELS: Record<string, string> = { compact: "Compact", normal: "Normal", large: "Grand" };

function darken(hex: string, factor = 0.82): string {
  const m = /^#?([0-9a-f]{6})$/i.exec(hex.trim());
  if (!m) return DEFAULT_BLUE_DARK;
  const n = parseInt(m[1], 16);
  const r = Math.round(((n >> 16) & 255) * factor);
  const g = Math.round(((n >> 8) & 255) * factor);
  const b = Math.round((n & 255) * factor);
  return "#" + [r, g, b].map((v) => v.toString(16).padStart(2, "0")).join("");
}
function relLum(r: number, g: number, b: number): number {
  const f = (c: number) => { c /= 255; return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); };
  return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
}
// Contrast guardrail: white text must stay readable on the accent. If the colour
// is too light, darken it until contrast with white >= 3.0.
export function safeAccent(hex: string): string {
  const m = /^#?([0-9a-f]{6})$/i.exec((hex || "").trim());
  if (!m) return "#009DC5";
  let n = parseInt(m[1], 16);
  let r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255;
  let guard = 0;
  while (guard++ < 20) {
    const contrast = 1.05 / (relLum(r, g, b) + 0.05); // (Lwhite+0.05)/(L+0.05)
    if (contrast >= 3.0) break;
    r = Math.round(r * 0.9); g = Math.round(g * 0.9); b = Math.round(b * 0.9);
  }
  return "#" + [r, g, b].map((v) => v.toString(16).padStart(2, "0")).join("");
}

export function applyTheme(t: Theme) {
  const root = document.documentElement;
  // Accent
  if (t.accent && /^#?[0-9a-f]{6}$/i.test(t.accent.trim())) {
    const c = safeAccent(t.accent);
    root.style.setProperty("--blue", c);
    root.style.setProperty("--blue-dark", darken(c));
  } else {
    root.style.removeProperty("--blue");
    root.style.removeProperty("--blue-dark");
  }
  // Font family
  const stack = t.font ? FONT_STACKS[t.font] : "";
  if (stack) {
    root.style.setProperty("--font-display", stack);
    root.style.setProperty("--font-body", stack);
  } else {
    root.style.removeProperty("--font-display");
    root.style.removeProperty("--font-body");
  }
  // Text size (zoom on .cz via --ui-zoom)
  const zoom = t.textsize ? TEXTSIZE_ZOOM[t.textsize] : undefined;
  if (zoom && zoom !== 1) root.style.setProperty("--ui-zoom", String(zoom));
  else root.style.removeProperty("--ui-zoom");
}

export function resetTheme() {
  const root = document.documentElement;
  ["--blue", "--blue-dark", "--font-display", "--font-body", "--ui-zoom"].forEach((v) => root.style.removeProperty(v));
}

// Backward-compatible helpers.
export function applyAccent(hex?: string | null) { applyTheme({ accent: hex }); }
export function resetAccent() { resetTheme(); }
