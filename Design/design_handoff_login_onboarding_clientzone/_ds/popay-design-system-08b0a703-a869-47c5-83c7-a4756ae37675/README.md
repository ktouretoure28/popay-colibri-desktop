# Popay Design System

Popay is an HR & Payroll SaaS platform — **Boost HR** is the official tagline. The vision: become the European HiBOB and the #1 pan-African payroll provider. The brand voice is confident, clear, human-first, empowering, direct. Markets: Europe (primary) and Africa (growth).

## Sources

This design system was built from official brand materials supplied by the user:
- `Popay_Design_System ppt.md` — primary brand rulebook (colors, type, tone, slide layouts, Claude rules)
- `POPAY_WORD_DESIGN_SYSTEM.md` — Word document specifications
- Real Popay logo files (color and white variants)
- Reference imagery (bean bag photo, wave motif assets)

## Surfaces represented

1. **Marketing website** (`ui_kits/marketing/`) — popay.com-style hero, sections, footer
2. **Popay HR app** (`ui_kits/app/`) — dashboard, employee directory, leave, payroll modules
3. **Document Center landing** (`Popay Document Center.html`) — feature landing page

---

## CONTENT FUNDAMENTALS

**Voice:** Confident HR expert who is also a good human being. Clear, direct, empowering.

**Tagline:** Always **"Boost HR"** — never "Empower HR" or any other variant.

**Company name:** **Popay** (capital P, lowercase opay) — never POPAY or popay.

**Product naming:** Modules use the **POPAY** prefix in formal contexts: POPAY Recruit, POPAY Perform, POPAY Learn, POPAY Payroll, POPAY Core, POPAY Time, POPAY Leave, POPAY Docs.

**Headline writing:**
- Lead with the answer, not the explanation
- One idea per sentence
- Specific, verifiable claims (cite "**>70.000** active users · **>170** customers · **>40** active countries · **>20** years in HR")
- No corporate filler ("synergies", "holistic", "end-to-end")
- No hedging ("perhaps", "it could be argued")

**Casing:**
- **Mixed case** for headings (Poppins Bold, Popay Blue) — the default
- **No ALL CAPS** for emphasis in body — use **bold** instead
- Section labels can use letter-spaced uppercase (small, accent color) sparingly

**Punctuation:**
- Em-dashes for asides
- Short paragraphs (3–4 lines max)
- Bullet lists fine; numbered lists for sequential steps only
- No emoji in formal contexts

**Stats format:** Always prefixed with `>` and use European thousands separator: `>70.000`, `>170`, `>40`.

---

## VISUAL FOUNDATIONS

### Colors

The Popay palette is **Blue-dominant**. Popay Blue `#009DC5` carries 60–70% of every layout. Purple `#7D326D` is the complementary secondary. Accents (coral, green, amber, teal) used sparingly — max 3 accents per slide/page.

#### Primary palette

| Role | Hex | Usage |
|---|---|---|
| **Popay Blue** | `#009DC5` | Dominant brand color — buttons, links, headings, key UI |
| **Deep Blue** | `#0070C0` | Dark variant — data viz, hover states, dark UI |
| **Popay Purple** | `#7D326D` | Section dividers, decorative accents, complementary |
| **Near Black** | `#1D171A` | Primary body text on light backgrounds |
| **White** | `#FFFFFF` | Base background, text on dark |

#### Accent palette (max 3 per slide/page)

| Role | Hex |
|---|---|
| **Coral** | `#E57146` — CTAs, warnings, energy moments |
| **Pink** | `#D13F59` — Alerts, errors, high-energy accents |
| **Lime Green** | `#93C544` — Success, positive outcomes |
| **Amber** | `#EFA742` — Tips, informational callouts |
| **Light Teal** | `#AAD9E1` — Soft accent, secondary data viz |
| **Light Gray** | `#F2F2F2` — Card fills, section backgrounds |

#### Color rules

**DO:**
- Pair Blue + White for primary layouts
- Use Light Gray `#F2F2F2` for card fills and section backgrounds
- Maintain 4.5:1 minimum contrast (WCAG AA)

**DON'T:**
- Never combine Purple background with Blue text (fails contrast)
- Never use Coral or Pink as a dominant background
- Never put white text on Amber `#EFA742`
- **No gradients** — flat, solid Popay palette colors only
- Never invent colors outside this palette

#### Slide background modes

| Mode | Background | Wave asset | Logo |
|---|---|---|---|
| **Light** | `#FFFFFF` | White wave (pink/blue lines) | Color logo |
| **Dark** | `#0A0A0A` | Dark wave (pink/blue lines) | White logo |
| **Brand Blue** | `#009DC5` | Blue wave (pink lines on Popay Blue) | White logo |

### Typography

| Role | Font | Weight | Use for |
|---|---|---|---|
| **Display / Headings** | **Poppins** | Bold (700) | Slide titles, hero, callouts, logo wordmark |
| **Body / Secondary** | **Calibri** | Regular (400) | Body, bullets, captions, tables, footers |
| **Word documents** | **Calibri only** | All | All `.docx` outputs — no Poppins in Word |
| **Code / Hex** | Courier New | Regular | Hex codes, technical strings |

#### Type scale (presentations)

| Size | Role | Font |
|---|---|---|
| 42pt | Display / Hero | Poppins Bold |
| 32pt | Slide Title | Poppins Bold |
| 22pt | Section Header | Poppins Bold |
| 14pt | Body | Calibri Regular |
| 11pt | Caption / Label | Calibri Regular |
| 8pt | Footer | Calibri Regular |

#### Type rules

- Titles: left-aligned (never centered for body content)
- Slide titles: 36–44pt bold minimum
- Body: 14–16pt, never below 11pt in slides
- Line height: 1.4–1.6 body, 1.1–1.2 display
- Letter spacing on all-caps labels: +2–3pt

### Layout & rhythm

- **Two-column** is the default content pattern: text left, visual right
- **Card grids** 2×2 or 3×2, consistent borders, no shadows in hero contexts
- **Stat callouts**: large number (24–32pt bold) + small label below + 5px color accent bar
- **Section labels**: small letter-spaced uppercase, brand color, top of slide
- **0.5"** minimum margins; **0.3–0.5"** between content blocks
- **Every slide must have a visual element** (wave, image, chart, icon, shape) — never text-only

### Wave motif

The signature flowing pink/blue/magenta wave ribbon is Popay's brand asset. It sits in the **right half** or **full background**; content goes on the **left side** or **center**, never over the densest part of the wave.

Three variants live in `assets/`:
- `popay-wave-white.jpeg` — pink/blue lines on white
- `popay-wave-blue.jpeg` — pink lines on Popay Blue
- (Dark variant — generate or request from brand team if needed)

### Photography style

- Real people in real work moments — energetic, authentic, human
- Diverse representation — global workforce
- Person cutouts (transparent BG) layered over wave/color backgrounds
- The **orange bean bag chair** is a signature Popay prop (`assets/popay-bean-bag-hero.png`)
- Color grade: vibrant, high contrast — not desaturated

### Borders, radii, shadows

- **Border radius**: subtle (4–8px) for cards and inputs; 999px (pill) only for tag-style chips
- **Shadows**: minimal — `0 1px 3px rgba(0,0,0,0.06)` for cards on white if any; none on dark
- **Borders**: 1px Light Teal `#AAD8E1` for tabular lines; 1px Light Gray for cards

### Animation

Subtle. Hover transitions 180–240ms. No bounces, no springs, no parallax. Scroll fade-ins (200–300ms) acceptable but understated.

---

## ICONOGRAPHY

The brand spec doesn't pin a specific icon family. We use **Lucide** monoline icons (CDN) as a clean, consistent default — 2px stroke, rounded caps. Tint icons in Popay Blue or White on dark backgrounds.

For module icons (Recruit, Perform, Learn, etc.), tint Lucide pictograms in Popay Blue and place them in Light Teal `#AAD8E1` or White circles depending on background.

### Logo

The Popay logo is the **person-in-circle mark** + lowercase **"popay"** wordmark + **"Boost HR"** tagline below.

Variants in `assets/`:
- `popay-logo-color.png` — color (light backgrounds)
- `popay-logo-white-on-black.png` — white (dark backgrounds)

**Logo rules:**
- Clear space: minimum equal to height of the 'o' in 'popay' on all four sides
- Min digital size: 80px wide
- "Boost HR" tagline must always appear in brand contexts
- Never stretch, skew, rotate, recolour, or apply effects
- Never recreate or approximate — always use the original files

---

## Index

| File / folder | What it is |
|---|---|
| `README.md` | This file — brand overview, content + visual fundamentals, iconography |
| `SKILL.md` | Agent skill manifest |
| `colors_and_type.css` | All design tokens as CSS vars + semantic styles |
| `assets/` | Real Popay logos, wave motifs, hero imagery |
| `preview/` | Design-system review cards |
| `ui_kits/marketing/` | Marketing site recreation |
| `ui_kits/app/` | HR product app |
| `Popay Document Center.html` | Feature landing page (note: uses earlier amber palette — pending update to official Blue) |

---

## Caveats

1. The earlier `Popay Document Center.html` was built before the official brand spec arrived; it uses an amber/teal palette that **does not match** the official Popay Blue + Purple system. Update to use `--blue` and Poppins/Calibri before customer-facing use.
2. Wave assets are JPEG (from PPT export); request native PNG/SVG from the brand team for production.
3. UI kits for marketing and app are pending; this README + token file is the foundation.
