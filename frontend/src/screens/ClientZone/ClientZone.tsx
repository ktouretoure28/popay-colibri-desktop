import { useEffect, useState, useRef, type ReactNode } from "react";
import { useNavigate } from "react-router-dom";
import { useI18n } from "../../i18n";
import { useAuth } from "../../lib/session";
import { useToast } from "../../components/Toast";
import * as api from "../../lib/api";
import { applyTheme, resetTheme, FONT_STACKS, FONT_LABELS, TEXTSIZE_ZOOM, TEXTSIZE_LABELS } from "../../lib/theme";

const SECROLES: Record<string, string[]> = {
  overview: ["*"], contacts: ["*"],
  company: ["appadmin", "finance"],
  invoices: ["finance"], contract: ["finance"], plan: ["finance"],
  options: ["appadmin"], settings: ["appadmin"], admins: ["appadmin"],
  tickets: ["support"], data: ["data"],
};
const GROUP_ACCOUNT = ["overview", "company", "invoices", "contract", "plan", "options"];
const GROUP_MANAGE = ["admins", "tickets", "contacts", "settings", "data"];
const NAV_ICON: Record<string, string> = {
  overview: "fa-gauge-high", company: "fa-building", invoices: "fa-file-invoice-dollar",
  contract: "fa-file-contract", plan: "fa-layer-group", options: "fa-puzzle-piece",
  admins: "fa-user-shield", tickets: "fa-headset", contacts: "fa-address-book",
  settings: "fa-sliders", data: "fa-shield-halved",
};

// Static catalogues (from the design prototype) — the backend supplies the
// current selection / enabled state; these give the rich card layouts.
const TIERS = [
  { code: "STARTER", name: "Starter", price: "39 € / mois", self: true, feats: ["Paies guidées", "Self-service employé", "Support email"] },
  { code: "SCALEUP", name: "Scale-up", price: "89 € / mois", self: true, feats: ["Tout Starter inclus", "Validations & rôles", "Support prioritaire"] },
  { code: "GROW", name: "Grow", price: "Sur mesure", self: false, feats: ["Multi-sociétés", "SSO & SAML", "Account manager dédié"] },
  { code: "ENTERPRISE", name: "Enterprise", price: "Sur mesure", self: false, feats: ["SLA garanti", "Intégrations sur mesure", "Sécurité avancée"] },
];
// Modules & account options now come from the backend catalogue
// (KLB_MODULE_T + per-legislation pricing/exclusions in KLB_MODULE_LEG_T).
const ROLE_DEFS = [
  { code: "appadmin", name: "Admin application", icon: "fa-sliders", color: "#7D326D", bg: "#F4EAF2", desc: "Configuration, options, paramètres et administrateurs." },
  { code: "finance", name: "Facturation", icon: "fa-file-invoice-dollar", color: "#009DC5", bg: "#EAF6F9", desc: "Factures, paiements, contrat et changements d'offre." },
  { code: "support", name: "Support", icon: "fa-headset", color: "#2A7D8C", bg: "#E8F5F8", desc: "Crée et suit les tickets de support." },
  { code: "data", name: "Données", icon: "fa-shield-halved", color: "#B26A16", bg: "#FBEEDD", desc: "Export RGPD et suppression du compte." },
];

export function ClientZone() {
  const { t, lang, setLang } = useI18n();
  const { signOut, user } = useAuth();
  const toast = useToast();
  const nav = useNavigate();
  const Z = t.cz;

  const [roles, setRoles] = useState<string[]>([]);
  const [company, setCompany] = useState("");
  const [compCount, setCompCount] = useState(1);
  const [companyList, setCompanyList] = useState<api.CompanyItem[]>([]);
  const [switcherOpen, setSwitcherOpen] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const [companyLogo, setCompanyLogo] = useState<string | null>(null);
  const [themeVals, setThemeVals] = useState<{ accent?: string; font?: string; textsize?: string; lang?: string }>({});
  const [themeOpen, setThemeOpen] = useState(false);
  const [tdraft, setTdraft] = useState<{ accent?: string; font?: string; textsize?: string; lang?: string }>({});
  const [ready, setReady] = useState(false);
  const initialSection = (() => {
    try { return new URLSearchParams(window.location.hash.split("?")[1] || "").get("sec") || "overview"; }
    catch { return "overview"; }
  })();
  const [section, setSection] = useState(initialSection);

  async function loadSession(): Promise<number> {
    const r = await api.execute("CZ_SESSION");
    if (r.status === 200) {
      setRoles(r.data?.roles || []);
      setCompany(r.data?.company || "");
      setCompCount(r.data?.companies_count || 1);
      const tv = { accent: r.data?.accent, font: r.data?.font, textsize: r.data?.textsize };
      setThemeVals(tv);
      applyTheme(tv); // effective theme (company defaults overlaid by the user's own override)
      // Company logo (any [COLIBRI] user) -> used as the app logo in the sidebar.
      const lg = await api.execute("CZ_LOGO_GET");
      if (lg.status === 200 && lg.data?.has_logo) {
        const b64 = String(lg.data.content_b64 || "").replace(/\s/g, "");
        setCompanyLogo(`data:${lg.data.mime};base64,${b64}`);
      } else setCompanyLogo(null);
    }
    return r.status;
  }
  useEffect(() => { (async () => {
    const st = await loadSession();
    // No active company yet (multi-company user, no default) -> pick one first.
    if (st === 409) { nav("/choose-company", { replace: true }); return; }
    setReady(true);
  })(); }, []);
  // Reset to Popay defaults when leaving the client zone.
  useEffect(() => () => resetTheme(), []);
  // Load the company list only when the user actually has several.
  useEffect(() => {
    if (compCount > 1 && companyList.length === 0) {
      api.companies().then((r) => { if (r.status === 200) setCompanyList(r.data?.companies || []); });
    }
  }, [compCount]);

  // Switch the active company: persist + reload roles/menus/section data.
  async function switchTo(id: number) {
    const r = await api.switchCompany(id);
    if (r.status !== 200) { toast.show(r.data?.message || t.err5xx, "error"); return; }
    setSwitcherOpen(false);
    await loadSession();
    setReloadKey((k) => k + 1);   // force the content (and its data hooks) to reload
    toast.show(Z.companySwitched || "Société changée", "success");
  }

  // Per-user personalisation (overrides the company; any role).
  function openTheme() { setTdraft({ ...themeVals, lang }); setThemeOpen(true); }
  function tset(k: "accent" | "font" | "textsize", v: string) {
    const next = { ...tdraft, [k]: v }; setTdraft(next); applyTheme(next); // live preview
  }
  async function saveTheme() {
    const r = await api.execute("CZ_MYTHEME_SET", tdraft);
    if (r.status !== 200) { toast.show(r.data?.message || t.err5xx, "error"); return; }
    setThemeOpen(false);
    await loadSession(); // re-resolve effective theme + re-apply
    toast.show(Z.saved, "success");
  }
  async function resetMyTheme() {
    const r = await api.execute("CZ_MYTHEME_SET", { reset: true });
    if (r.status !== 200) { toast.show(r.data?.message || t.err5xx, "error"); return; }
    setThemeOpen(false);
    await loadSession();
    toast.show(Z.saved, "success");
  }
  function cancelTheme() { setThemeOpen(false); applyTheme(themeVals); } // revert live preview

  const can = (sec: string) => {
    const allowed = SECROLES[sec] || [];
    return allowed.includes("*") || allowed.some((rr) => roles.includes(rr));
  };
  async function doSignOut() { await signOut(); nav("/login", { replace: true }); }

  if (!ready) return null;

  const navItem = (sec: string) => can(sec) && (
    <button key={sec} className={"cz-nav" + (section === sec ? " active" : "")} onClick={() => setSection(sec)}>
      <i className={"fa-solid " + NAV_ICON[sec]} style={{ width: 18, textAlign: "center" }} /> {Z.nav[sec]}
    </button>
  );
  const roleLabel = (r: string) => (Z as any)["role" + r.charAt(0).toUpperCase() + r.slice(1)] || r;

  const workspace = company.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "") + ".popay.hr";
  const viewerInit = (company || "?").split(" ").map((x) => x[0]).slice(0, 2).join("").toUpperCase();
  const roleIcon: Record<string, string> = { appadmin: "fa-sliders", finance: "fa-file-invoice-dollar", support: "fa-headset", data: "fa-shield-halved" };

  return (
    <div className="cz">
      <aside className="cz-side">
        <div className={"logo" + (companyLogo ? " logo--company" : "")}><img src={companyLogo || "./assets/popay-logo-color.png"} alt={company || "Popay"} /></div>
        <a className="cz-back" href="#/app"><i className="fa-solid fa-arrow-left" style={{ fontSize: 10 }} /> {Z.backToPayroll}</a>
        {compCount > 1 ? (
          <div className="cz-compwrap">
            <button className="cz-compcard cz-compcard--btn" onClick={() => setSwitcherOpen((o) => !o)}>
              <span className="ic"><i className="fa-solid fa-building" /></span>
              <div style={{ minWidth: 0, flex: 1 }}><b>{company}</b><span>{workspace}</span></div>
              <i className={"fa-solid fa-chevron-down cz-compchev" + (switcherOpen ? " open" : "")} />
            </button>
            {switcherOpen && (
              <div className="cz-compmenu">
                <div className="cz-compmenu-h">{Z.switchCompany || "Changer de société"}</div>
                {companyList.map((c) => (
                  <button key={c.comp_id} className={"cz-compitem" + (c.comp_name === company ? " on" : "")} onClick={() => switchTo(c.comp_id)}>
                    <span className="ic"><i className="fa-solid fa-building" /></span>
                    <div style={{ minWidth: 0, flex: 1 }}>
                      <b>{c.comp_name}</b>
                      <span>{(c.roles || []).map(roleLabel).join(" · ") || "—"}</span>
                    </div>
                    {c.comp_name === company && <i className="fa-solid fa-check" />}
                  </button>
                ))}
              </div>
            )}
          </div>
        ) : (
          <div className="cz-compcard">
            <span className="ic"><i className="fa-solid fa-building" /></span>
            <div style={{ minWidth: 0 }}><b>{company}</b><span>{workspace}</span></div>
          </div>
        )}
        <div className="cz-navzone">
          <div className="cz-grp">{Z.groupAccount}</div>
          {GROUP_ACCOUNT.map(navItem)}
          <div className="cz-grp" style={{ marginTop: 18 }}>{Z.groupManage}</div>
          {GROUP_MANAGE.map(navItem)}
        </div>
        <div className="cz-sidefoot">
          <span className="av">{viewerInit}</span>
          <div style={{ minWidth: 0 }}>
            <b>{company}</b>
            <span className="who-email">{user?.email || ""}</span>
          </div>
        </div>
      </aside>

      <main className="cz-main">
        <div className="cz-topbar">
          <div className="cz-crumb">
            <span className="root">Espace client</span>
            <i className="fa-solid fa-chevron-right chev" />
            <span className="title">{(Z as any).titles?.[section] || Z.nav[section]}</span>
          </div>
          <div className="cz-topright">
            <div className="cz-chips">
              {roles.map((r) => (
                <span className="chip-role" key={r}><i className={"fa-solid " + (roleIcon[r] || "fa-user")} style={{ fontSize: 10 }} /> {roleLabel(r)}</span>
              ))}
            </div>
            <button className="cz-iconbtn" title={Z.display || "Affichage"} aria-label={Z.display || "Affichage"} onClick={openTheme}><i className="fa-solid fa-palette" /></button>
            <button className="cz-langtoggle" title="Langue" onClick={() => setLang(lang === "fr" ? "en" : "fr")}>{lang === "fr" ? "FR" : "EN"}</button>
            <button className="cz-iconbtn" title={t.logout} aria-label={t.logout} onClick={doSignOut}><i className="fa-solid fa-right-from-bracket" /></button>
          </div>
        </div>
        <div className="cz-content" key={section + "-" + reloadKey}>
          {!can(section) ? <p className="cz-empty">{Z.noAccess}</p> : (
            <Section section={section} onNav={(s) => can(s) && setSection(s)} />
          )}
        </div>
      </main>

      {themeOpen && (
        <div className="ovl" onClick={cancelTheme}>
          <div className="modal" onClick={(e) => e.stopPropagation()}>
            <h3 className="big">{Z.display || "Affichage"}</h3>
            <p className="msub">Vos préférences d'affichage — elles priment sur les réglages de la société, pour vous uniquement.</p>
            <div className="field"><label>Couleur d'accent</label>
              <div className="accents">
                {ACCENTS.map((c) => {
                  const on = (tdraft.accent || "").toLowerCase() === c.toLowerCase();
                  return <div key={c} className="accent-sw" style={{ background: c, borderColor: on ? "var(--near-black)" : "transparent" }} onClick={() => tset("accent", c)}>{on && <i className="fa-solid fa-check" />}</div>;
                })}
                <label className="accent-pick" title="Couleur personnalisée">
                  <i className="fa-solid fa-eye-dropper" />
                  <input type="color" value={tdraft.accent || "#009DC5"} onChange={(e) => tset("accent", e.target.value)} />
                </label>
              </div>
            </div>
            <div className="field"><label>Police d'interface</label>
              <select className="wz-select" value={tdraft.font || "poppins"} onChange={(e) => tset("font", e.target.value)}>
                {Object.keys(FONT_STACKS).map((k) => <option key={k} value={k}>{FONT_LABELS[k]}</option>)}
              </select></div>
            <div className="field"><label>Taille du texte</label>
              <div className="seg">
                {Object.keys(TEXTSIZE_ZOOM).map((k) => (
                  <button key={k} type="button" className={"seg-btn" + ((tdraft.textsize || "normal") === k ? " on" : "")} onClick={() => tset("textsize", k)}>{TEXTSIZE_LABELS[k]}</button>
                ))}
              </div></div>
            <div className="field"><label>Langue par défaut</label>
              <select className="wz-select" value={(tdraft as any).lang || lang}
                onChange={(e) => { setTdraft({ ...tdraft, lang: e.target.value }); setLang(e.target.value as "fr" | "en"); }}>
                <option value="fr">Français</option><option value="en">English</option>
              </select></div>
            <div className="foot" style={{ justifyContent: "space-between" }}>
              <button className="btn-sm" onClick={resetMyTheme}><i className="fa-solid fa-rotate-left" /> Réglages société</button>
              <span style={{ display: "flex", gap: 10 }}>
                <button className="btn-sm" onClick={cancelTheme}>{Z.cancel}</button>
                <button className="btn-sm primary" onClick={saveTheme}>{Z.saveChanges || "Enregistrer"}</button>
              </span>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function useSectionData(procedure: string | null) {
  const [data, setData] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const reload = async () => {
    if (!procedure) { setLoading(false); return; }
    setLoading(true);
    const r = await api.execute(procedure);
    setData(r.status === 200 ? r.data : null);
    setLoading(false);
  };
  useEffect(() => { reload(); /* eslint-disable-next-line */ }, [procedure]);
  return { data, loading, reload };
}

function Section({ section, onNav }: { section: string; onNav: (s: string) => void }) {
  const { t } = useI18n();
  const Z = t.cz;

  if (section === "overview") return <Overview onNav={onNav} />;
  if (section === "company") return <Company />;
  if (section === "invoices") return <Invoices />;
  if (section === "contract") return <Contract onNav={onNav} />;
  if (section === "plan") return <PlanTier />;
  if (section === "options") return <Options />;
  if (section === "admins") return <Admins />;
  if (section === "tickets") return <Tickets />;
  if (section === "contacts") return <Contacts />;
  if (section === "data") return <DataPrivacy />;
  if (section === "settings") return <Settings onNav={onNav} />;
  return <h1>{Z.nav[section]}</h1>;
}

// The page title lives in the topbar (like the prototype) — sections don't
// repeat it as a big content heading.
function H({ children }: { children: ReactNode }) { void children; return null; }

/* ── Overview ─────────────────────────────────────────────────────────── */
function Overview({ onNav }: { onNav: (s: string) => void }) {
  const { t } = useI18n(); const Z = t.cz;
  const { user } = useAuth();
  const { data } = useSectionData("CZ_OVERVIEW");
  const tiles = data?.tiles || {};
  const first = (user?.email || "").split("@")[0];
  const tile = (icon: string, chip: string, lab: string, val: ReactNode, s?: string) => (
    <div className="cz-tile">
      <div className="trow"><span className={"chip " + chip}><i className={"fa-solid " + icon} /></span><span className="lab">{lab}</span></div>
      <div className="val">{val ?? Z.none}</div>{s && <div className="s">{s}</div>}
    </div>
  );
  return (<>
    <div className="cz-head">
      <div style={{ flex: 1, minWidth: 280 }}>
        <h1>{Z.welcomeBack}{first ? `, ${first}` : ""}.</h1>
        <p className="sub" style={{ margin: 0 }}>Voici l'état de votre compte Popay.</p>
      </div>
      <div className="cz-qa">
        <button className="btn-sm" onClick={() => onNav("invoices")}><i className="fa-solid fa-file-invoice-dollar" /> {Z.nav.invoices}</button>
        <button className="btn-sm primary" onClick={() => onNav("tickets")}><i className="fa-solid fa-plus" /> {Z.newTicket}</button>
      </div>
    </div>
    <div className="cz-tiles">
      {tile("fa-circle-check", "chip-green", Z.tiles.account, tiles.account_status === "ACTIVE" ? Z.active : tiles.account_status)}
      {tile("fa-file-invoice-dollar", "chip-amber", Z.tiles.nextInvoice, tiles.next_invoice?.amount ? tiles.next_invoice.amount + " €" : Z.none, tiles.next_invoice?.due_date || "")}
      {tile("fa-layer-group", "chip-blue", Z.tiles.plan, tiles.plan)}
      {tile("fa-user-shield", "chip-purple", Z.tiles.licences, tiles.licences)}
      {tile("fa-cubes", "chip-blue", Z.tiles.modules, tiles.active_modules)}
      {tile("fa-headset", "chip-blue", Z.tiles.tickets, tiles.open_tickets)}
    </div>
    <div className="cz-2col">
      <div className="cz-card" style={{ padding: 0, overflow: "hidden" }}>
        <h3 style={{ margin: 0, padding: "18px 20px", borderBottom: "1px solid var(--gray-200)" }}>
          {Z.recentTickets}
          <button className="cz-linkblue" onClick={() => onNav("tickets")}>{Z.seeAll} →</button>
        </h3>
        {(data?.recent_tickets || []).length === 0 ? <p className="cz-empty" style={{ padding: "14px 20px" }}>—</p> :
          (data.recent_tickets).map((tk: any) => (
            <div key={tk.ticket_id} style={{ display: "flex", alignItems: "center", gap: 14, padding: "15px 20px", borderBottom: "1px solid var(--gray-100)" }}>
              <span className="tkt-ic"><i className="fa-solid fa-ticket" /></span>
              <div style={{ flex: 1, minWidth: 0 }}>
                <div style={{ font: "600 14px var(--font-display)", color: "var(--near-black)" }}>{tk.subject}</div>
                <div style={{ font: "400 12px var(--font-body)", color: "var(--gray-500)" }}>#{tk.ticket_id} · {tk.date}</div>
              </div>
              <span className={"pill-status " + (tk.status === "CLOSED" ? "ps-ready" : "ps-prog")}>{tk.status}</span>
            </div>
          ))}
      </div>
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        <div className="cz-card cz-am" style={{ marginBottom: 0 }}>
          <div className="cz-eyebrow">Votre account manager</div>
          <div style={{ display: "flex", alignItems: "center", gap: 13, marginBottom: 14 }}>
            <span className="avatar">JV</span>
            <div>
              <div style={{ font: "700 15px var(--font-display)", color: "var(--near-black)" }}>Julie Vermeulen</div>
              <div style={{ font: "400 12.5px var(--font-body)", color: "var(--gray-500)" }}>Account manager</div>
            </div>
          </div>
          <button className="cz-linkblue" onClick={() => onNav("contacts")}><i className="fa-solid fa-envelope" /> Coordonnées</button>
        </div>
        <div className="cz-offer">
          <div className="eyebrow">Offre actuelle</div>
          <div className="big">{tiles.plan || "—"}</div>
          <div className="price">{tiles.licences} {Z.licencesLabel}</div>
          <button onClick={() => onNav("plan")}>Gérer l'offre</button>
        </div>
      </div>
    </div>
  </>);
}

/* ── Company ──────────────────────────────────────────────────────────── */
function Company() {
  const { t } = useI18n(); const Z = t.cz;
  const toast = useToast();
  const { data, reload } = useSectionData("CZ_COMPANY_GET");
  const [edit, setEdit] = useState(false);
  const [form, setForm] = useState<any>({});
  useEffect(() => { if (data) setForm(data); }, [data]);
  const row = (k: string, v: ReactNode) => (<><div className="k">{k}</div><div>{v || "—"}</div></>);

  async function save() {
    const r = await api.execute("CZ_COMPANY_SAVE", { sector: form.sector, headcount: form.headcount, address: form.address, registration_no: form.registration_no, phone: form.phone });
    if (r.status === 200) { toast.show(Z.saved, "success"); setEdit(false); reload(); }
    else toast.show(r.data?.message || t.err5xx, "error");
  }

  const { user } = useAuth();
  const workspace = (user?.comp_name || "").toString().toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");
  const clientUrl = `https://${workspace || "votre-espace"}.colibri.popay.hr`;
  // proto ui.metaLabel / ui.metaVal pairs in a 2-column grid
  const meta = (label: string, value: ReactNode) => (
    <div><div className="meta-label">{label}</div><div className="meta-val">{value || "—"}</div></div>
  );
  void row;
  return (<>
    <H>{Z.nav.company}</H>
    <div className="cz-2col">
      <div style={{ background: "#fff", border: "1px solid var(--gray-200)", borderRadius: 16, padding: 24 }}>
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 18 }}>
          <span style={{ font: "700 16px var(--font-display)", color: "var(--near-black)" }}>{Z.companyProfile}</span>
          <button className="cz-linkblue" style={{ fontSize: 12.5 }} onClick={() => setEdit(true)}><i className="fa-solid fa-pen" /> {Z.edit}</button>
        </div>
        <div className="meta-grid">
          {meta("Raison sociale", user?.comp_name)}
          {meta(Z.fields.regNo, data?.registration_no)}
          {meta(Z.fields.legislation, data?.legislation)}
          {meta(Z.fields.sector, data?.sector)}
          {meta(Z.fields.headcount, data?.headcount)}
          {meta(Z.fields.address, data?.address)}
          {meta(Z.fields.phone, data?.phone)}
          {meta(Z.fields.email, data?.email)}
        </div>
      </div>
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        <div className="cz-urlwave">
          <div className="eyebrow">URL de votre espace client</div>
          <div className="url">{clientUrl}</div>
          <div style={{ display: "flex", gap: 10 }}>
            <button className="btn-white" onClick={() => { navigator.clipboard?.writeText(clientUrl); toast.show(Z.saved, "success"); }}>
              <i className="fa-regular fa-copy" /> Copier
            </button>
            <button className="btn-out" onClick={() => toast.show(t.soon, "info")}>Demander un changement</button>
          </div>
        </div>
        <div className="cz-note">
          <i className="fa-solid fa-circle-info" /> C'est ici que votre équipe se connecte. Le changement de sous-domaine se fait avec votre account manager.
        </div>
      </div>
    </div>
    {edit && (
      <Modal title={Z.companyProfile} onClose={() => setEdit(false)} onSave={save}>
        {["sector", "headcount", "address", "registration_no", "phone"].map((k) => (
          <div className="field" key={k}><label>{(Z.fields as any)[k] || k}</label>
            <input className="wz-input" value={form[k] || ""} onChange={(e) => setForm({ ...form, [k]: e.target.value })} /></div>
        ))}
      </Modal>
    )}
  </>);
}

/* ── Invoices ─────────────────────────────────────────────────────────── */
const PAY_TYPES = [
  { code: "CARD", name: "Carte bancaire", icon: "fa-credit-card", desc: "Visa, Mastercard & Verve · 3-D Secure" },
  { code: "SEPA", name: "Prélèvement SEPA", icon: "fa-building-columns", desc: "Mandat récurrent sur votre IBAN" },
  { code: "MOMO", name: "Mobile money", icon: "fa-mobile-screen-button", desc: "Orange Money, Wave, M-Pesa…" },
  { code: "WIRE", name: "Virement bancaire", icon: "fa-file-invoice", desc: "Sur facture, sous 14 jours" },
];
const MOMO_PROVIDERS = ["Orange Money", "Wave", "MTN MoMo", "M-Pesa", "Airtel Money"];

function Invoices() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data, reload } = useSectionData("CZ_INVOICE_LIST");
  const invoices = data?.invoices || [];
  const pill = (s: string) => s === "PAID" ? "pp-paid" : s === "OVERDUE" ? "pp-overdue" : "pp-due";
  const overdue = invoices.find((iv: any) => iv.status === "OVERDUE");
  const nextDue = invoices.find((iv: any) => iv.status === "DUE" || iv.status === "OVERDUE");

  const [detail, setDetail] = useState<any>(null);        // invoice details popup
  const [payInv, setPayInv] = useState<any>(null);        // payment popup target
  const [payType, setPayType] = useState("CARD");
  const [pf, setPf] = useState({ holder: "", card: "", exp: "", cvc: "", iban: "", provider: MOMO_PROVIDERS[0], phone: "" });
  const [busy, setBusy] = useState(false);

  async function pdf(id: number) {
    const r = await api.execute("CZ_INVOICE_PDF", { invoice_id: id });
    if (r.status === 200 && r.data?.content_b64) {
      const a = document.createElement("a"); a.href = "data:" + r.data.mime + ";base64," + r.data.content_b64;
      a.download = r.data.filename || "invoice.txt"; a.click();
    } else toast.show(r.data?.message || t.err5xx, "error");
  }
  async function openDetail(iv: any) {
    const r = await api.execute("CZ_INVOICE_GET", { invoice_id: iv.invoice_id });
    setDetail(r.status === 200 ? { ...iv, ...r.data } : iv);
  }
  function openPay(iv: any) {
    setPayType("CARD");
    setPf({ holder: "", card: "", exp: "", cvc: "", iban: "", provider: MOMO_PROVIDERS[0], phone: "" });
    setPayInv(iv);
  }
  function payRef(): string {
    if (payType === "CARD") return "Carte •••• " + (pf.card.replace(/\s/g, "").slice(-4) || "????");
    if (payType === "SEPA") return "IBAN •••• " + (pf.iban.replace(/\s/g, "").slice(-4) || "????");
    if (payType === "MOMO") return pf.provider + " · " + (pf.phone || "—");
    return "Virement bancaire";
  }
  const payValid = payType === "WIRE" || (payType === "CARD" && pf.card.trim() !== "") ||
    (payType === "SEPA" && pf.iban.trim() !== "") || (payType === "MOMO" && pf.phone.trim() !== "");
  async function doPay() {
    setBusy(true);
    const r = await api.execute("CZ_INVOICE_PAY", { invoice_id: payInv.invoice_id, method: payType, reference: payRef() });
    setBusy(false);
    if (r.status === 200) { toast.show("Paiement enregistré.", "success"); setPayInv(null); reload(); }
    else toast.show(r.data?.message || t.err5xx, "error");
  }
  const methodName = (m: string) => PAY_TYPES.find((p) => p.code === m)?.name || m;

  return (<>
    <H>{Z.nav.invoices}</H>

    {/* Paiement en retard (proto l.208-214) */}
    {overdue && (
      <div className="inv-overdue">
        <span className="ic"><i className="fa-solid fa-triangle-exclamation" /></span>
        <div style={{ flex: 1 }}>
          <b>Paiement en retard</b>
          <span>La facture {overdue.invoice_number} de {overdue.amount} € était due le {overdue.due_date}. Réglez-la pour éviter une interruption.</span>
        </div>
        <button onClick={() => openPay(overdue)}>Payer maintenant</button>
      </div>
    )}

    {/* Prochain paiement (carte ambre, pleine largeur — pas de région Moyen de paiement) */}
    <div className="inv-next">
      <span className="ic"><i className="fa-solid fa-clock" /></span>
      <div style={{ flex: 1 }}>
        {nextDue ? <>
          <b>Prochain paiement · {nextDue.amount},00 €</b>
          <span>Échéance {nextDue.due_date} · {nextDue.invoice_number}</span>
        </> : <>
          <b>Prochain paiement</b>
          <span>Aucun paiement en attente.</span>
        </>}
      </div>
    </div>

    {/* Table des factures (bande d'en-têtes grise, proto l.230-248) */}
    <div className="inv-tbl">
      <div className="tophead"><b>Factures</b><span>Facturation mensuelle · TVA incl.</span></div>
      <div className="inv-cols">
        <div>{Z.invoiceNo}</div><div>{Z.period}</div><div>{Z.due}</div><div>{Z.amount}</div><div>{Z.status}</div><div style={{ textAlign: "right" }}>Actions</div>
      </div>
      {invoices.map((iv: any) => (
        <div className="inv-row" key={iv.invoice_id} onClick={() => openDetail(iv)}>
          <div className="id">{iv.invoice_number}</div>
          <div className="txt">{iv.period}</div>
          <div className="txt" style={iv.status === "OVERDUE" ? { color: "#B5303A", fontWeight: 600 } : undefined}>{iv.due_date}</div>
          <div className="amt">{iv.amount} {iv.currency}</div>
          <div><span className={"pill-pay " + pill(iv.status)}>{iv.status}</span></div>
          <div style={{ textAlign: "right", whiteSpace: "nowrap" }} onClick={(e) => e.stopPropagation()}>
            <button className="btn-pdf" onClick={() => pdf(iv.invoice_id)}><i className="fa-solid fa-download" /> PDF</button>
            {iv.status !== "PAID" && <button className="btn-pay" onClick={() => openPay(iv)}>Payer</button>}
          </div>
        </div>
      ))}
      {invoices.length === 0 && <p className="cz-empty" style={{ padding: "14px 20px" }}>—</p>}
    </div>

    {/* Popup détails facture + paiement */}
    {detail && (
      <div className="ovl" onClick={() => setDetail(null)}>
        <div className="modal" onClick={(e) => e.stopPropagation()}>
          <h3>Facture {detail.invoice_number} <span className={"pill-pay " + pill(detail.status)} style={{ marginLeft: 8 }}>{detail.status}</span></h3>
          <div className="meta-grid">
            <div><div className="meta-label">{Z.period}</div><div className="meta-val">{detail.period || "—"}</div></div>
            <div><div className="meta-label">{Z.amount}</div><div className="meta-val">{detail.amount} {detail.currency}</div></div>
            <div><div className="meta-label">Émission</div><div className="meta-val">{detail.issue_date || "—"}</div></div>
            <div><div className="meta-label">{Z.due}</div><div className="meta-val">{detail.due_date || "—"}</div></div>
          </div>
          <div className="cz-sec-label" style={{ margin: "18px 0 10px" }}>Paiement</div>
          {detail.status === "PAID" ? (
            <div className="meta-grid">
              <div><div className="meta-label">Payée le</div><div className="meta-val">{detail.paid_date || "—"}</div></div>
              <div><div className="meta-label">Méthode</div><div className="meta-val">{detail.pay_method ? methodName(detail.pay_method) : "—"}</div></div>
              <div style={{ gridColumn: "1 / -1" }}><div className="meta-label">Référence</div><div className="meta-val">{detail.pay_ref || "—"}</div></div>
            </div>
          ) : (
            <p className="cz-empty" style={{ padding: 0 }}>Aucun paiement enregistré pour cette facture.</p>
          )}
          <div className="foot">
            <button className="btn-sm" onClick={() => setDetail(null)}>{Z.cancel}</button>
            <button className="btn-pdf" onClick={() => pdf(detail.invoice_id)}><i className="fa-solid fa-download" /> PDF</button>
            {detail.status !== "PAID" && <button className="btn-sm primary" onClick={() => { setDetail(null); openPay(detail); }}>Payer</button>}
          </div>
        </div>
      </div>
    )}

    {/* Popup paiement (design du modal "moyen de paiement" du modèle) */}
    {payInv && (
      <div className="ovl" onClick={() => setPayInv(null)}>
        <div className="modal" onClick={(e) => e.stopPropagation()}>
          <h3 style={{ marginBottom: 6 }}>Payer la facture {payInv.invoice_number}</h3>
          <p style={{ font: "400 14px/1.55 var(--font-body)", color: "var(--gray-600)", margin: "0 0 18px" }}>
            {payInv.amount} {payInv.currency} · échéance {payInv.due_date}. Choisissez votre moyen de paiement.
          </p>
          <div className="paytypes">
            {PAY_TYPES.map((p) => (
              <div key={p.code} className={"paytype" + (payType === p.code ? " sel" : "")} onClick={() => setPayType(p.code)}>
                <i className={"fa-solid " + p.icon} />
                <b>{p.name}</b>
                <span>{p.desc}</span>
              </div>
            ))}
          </div>
          {payType === "CARD" && (<>
            <div className="field"><label>Titulaire de la carte</label><input className="wz-input" placeholder="Nom sur la carte" value={pf.holder} onChange={(e) => setPf({ ...pf, holder: e.target.value })} /></div>
            <div className="field"><label>Numéro de carte</label><input className="wz-input" placeholder="1234 5678 9012 3456" value={pf.card} onChange={(e) => setPf({ ...pf, card: e.target.value })} /></div>
            <div className="wz-row2">
              <div className="field"><label>Expiration</label><input className="wz-input" placeholder="MM / YY" value={pf.exp} onChange={(e) => setPf({ ...pf, exp: e.target.value })} /></div>
              <div className="field"><label>CVC</label><input className="wz-input" placeholder="123" value={pf.cvc} onChange={(e) => setPf({ ...pf, cvc: e.target.value })} /></div>
            </div>
            <div style={{ display: "flex", alignItems: "center", gap: 9, font: "400 12px var(--font-body)", color: "var(--gray-500)" }}>
              <i className="fa-solid fa-lock" style={{ fontSize: 11, color: "var(--green)" }} /> Visa, Mastercard &amp; Verve acceptées · sécurisé par 3-D Secure
            </div>
          </>)}
          {payType === "SEPA" && (<>
            <div className="field"><label>Titulaire du compte</label><input className="wz-input" placeholder="Nom du titulaire" value={pf.holder} onChange={(e) => setPf({ ...pf, holder: e.target.value })} /></div>
            <div className="field"><label>IBAN</label><input className="wz-input" placeholder="SN00 0000 0000 0000" value={pf.iban} onChange={(e) => setPf({ ...pf, iban: e.target.value })} /></div>
            <div className="pay-note"><i className="fa-solid fa-signature" /> En enregistrant, vous autorisez un mandat de prélèvement SEPA pour votre abonnement.</div>
          </>)}
          {payType === "MOMO" && (<>
            <div className="field"><label>Opérateur mobile money</label>
              <select className="wz-select" value={pf.provider} onChange={(e) => setPf({ ...pf, provider: e.target.value })}>
                {MOMO_PROVIDERS.map((m) => <option key={m}>{m}</option>)}
              </select></div>
            <div className="field"><label>Numéro mobile</label><input className="wz-input" placeholder="+221 7X XXX XX XX" value={pf.phone} onChange={(e) => setPf({ ...pf, phone: e.target.value })} /></div>
            <div className="pay-note"><i className="fa-solid fa-mobile-screen-button" /> Vous approuverez le paiement sur votre téléphone. Facturé dans votre devise locale.</div>
          </>)}
          {payType === "WIRE" && (
            <div className="pay-note" style={{ background: "var(--light-gray)", borderColor: "var(--gray-200)" }}>
              <i className="fa-solid fa-file-invoice" /> <span>Payez par virement sous 14 jours. Le paiement sera enregistré à réception.</span>
            </div>
          )}
          <div className="foot">
            <button className="btn-sm" onClick={() => setPayInv(null)}>{Z.cancel}</button>
            <button className="btn-sm primary" disabled={!payValid || busy} onClick={doPay}>Enregistrer le paiement</button>
          </div>
        </div>
      </div>
    )}
  </>);
}

/* ── Contract ─────────────────────────────────────────────────────────── */
const CONTRACT_DOCS: Record<string, { name: string; sub: string; icon: string }> = {
  SERVICE_CONTRACT: { name: "Contrat de service", sub: "Conditions de votre abonnement Popay", icon: "fa-file-contract" },
  GDPR_DPA: { name: "Accord de traitement des données", sub: "RGPD — sous-traitance des données", icon: "fa-shield-halved" },
  PAYROLL_MANDATE: { name: "Mandat de paie", sub: "Autorisation d'exécution de la paie", icon: "fa-file-signature" },
};

function Contract({ onNav }: { onNav: (s: string) => void }) {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data } = useSectionData("CZ_CONTRACT_GET");
  const [autoRenew, setAutoRenew] = useState(true);
  const cycle = data?.billing_cycle === "YEARLY" ? "Annuel" : data?.billing_cycle === "MONTHLY" ? "Mensuel" : (data?.billing_cycle || "—");
  const meta = (label: string, value: ReactNode, extra?: ReactNode) => (
    <div><div className="meta-label">{label}</div><div className="meta-val">{value || "—"}</div>{extra}</div>
  );
  return (<>
    <H>{Z.nav.contract}</H>
    <div className="cz-2col" style={{ gridTemplateColumns: "1fr 320px" }}>
      <div style={{ display: "flex", flexDirection: "column", gap: 20 }}>
        {/* Contrat d'abonnement (proto l.257-270) */}
        <div style={{ background: "#fff", border: "1px solid var(--gray-200)", borderRadius: 16, padding: 24 }}>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 18 }}>
            <span style={{ font: "700 16px var(--font-display)", color: "var(--near-black)" }}>Contrat d'abonnement</span>
            <span style={{ font: "600 11px var(--font-display)", padding: "4px 11px", borderRadius: 999, background: "#EAF7DE", color: "#5C8A1E" }}>{Z.active}</span>
          </div>
          <div className="meta-grid">
            {meta("Offre", data?.plan_code)}
            {meta("Modalité de facturation", cycle)}
            {meta("Date de début", data?.start_date)}
            {meta("Fin de la période en cours", data?.renewal_date)}
            {meta("Préavis", data?.notice)}
            {meta("Licences employés", data?.licences, (
              <button className="cz-linkblue" style={{ fontSize: 12, marginTop: 4 }} onClick={() => onNav("plan")}>
                <i className="fa-solid fa-sliders" style={{ fontSize: 10 }} /> Augmenter ou réduire les licences
              </button>
            ))}
          </div>
        </div>
        {/* Documents contractuels (proto l.271-280) */}
        <div style={{ background: "#fff", border: "1px solid var(--gray-200)", borderRadius: 16, overflow: "hidden" }}>
          <div style={{ padding: "16px 20px", borderBottom: "1px solid var(--gray-200)", font: "700 15px var(--font-display)", color: "var(--near-black)" }}>Documents contractuels</div>
          {(data?.documents || []).map((d: any) => {
            const doc = CONTRACT_DOCS[d.code] || { name: d.code, sub: "", icon: "fa-file-lines" };
            return (
              <div key={d.code} style={{ display: "flex", alignItems: "center", gap: 14, padding: "14px 20px", borderBottom: "1px solid var(--gray-100)" }}>
                <i className={"fa-solid " + doc.icon} style={{ fontSize: 19, color: "var(--blue)", width: 22, textAlign: "center" }} />
                <div style={{ flex: 1 }}>
                  <div style={{ font: "600 14px var(--font-display)", color: "var(--near-black)" }}>{doc.name}</div>
                  <div style={{ font: "400 12px var(--font-body)", color: "var(--gray-500)" }}>{doc.sub}</div>
                </div>
                <button className="btn-pdf" onClick={() => toast.show(t.soon, "info")}><i className="fa-solid fa-download" /> Télécharger</button>
              </div>
            );
          })}
        </div>
      </div>
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        {/* Renouvellement automatique (proto l.283-289) */}
        <div style={{ background: "#fff", border: "1px solid var(--gray-200)", borderRadius: 16, padding: 20 }}>
          <div style={{ display: "flex", alignItems: "flex-start", justifyContent: "space-between", gap: 14, marginBottom: 10 }}>
            <div>
              <div style={{ font: "700 15px var(--font-display)", color: "var(--near-black)", marginBottom: 3 }}>Renouvellement automatique</div>
              <div style={{ font: "400 12.5px/1.5 var(--font-body)", color: "var(--gray-500)" }}>
                {autoRenew ? "Votre abonnement se renouvelle sans interruption." : "Le renouvellement automatique est désactivé."}
              </div>
            </div>
            <span className={"sw" + (autoRenew ? " on" : "")} onClick={() => { setAutoRenew(!autoRenew); toast.show(Z.updated, "success"); }}><i /></span>
          </div>
          <div style={{ font: "400 12px/1.5 var(--font-body)", color: "var(--gray-500)", marginTop: 8, paddingTop: 12, borderTop: "1px solid var(--gray-100)" }}>
            Se renouvelle le {data?.renewal_date || "—"} pour 12 mois de plus, au tarif actuel.
          </div>
        </div>
        {/* Besoin d'un changement ? (proto l.290-294) */}
        <div style={{ background: "var(--light-gray)", border: "1px solid var(--gray-200)", borderRadius: 16, padding: 20 }}>
          <div style={{ font: "700 14px var(--font-display)", color: "var(--near-black)", marginBottom: 6 }}>Besoin d'un changement ?</div>
          <p style={{ font: "400 12.5px/1.55 var(--font-body)", color: "var(--gray-600)", margin: "0 0 12px" }}>
            La modification de la durée ou la résiliation se fait avec votre account manager.
          </p>
          <button className="cz-linkblue" onClick={() => onNav("contacts")}>Parler à Julie →</button>
        </div>
      </div>
    </div>
  </>);
}

/* ── Plan & tier ──────────────────────────────────────────────────────── */
function PlanTier() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data, reload } = useSectionData("CZ_PLAN_GET");
  const cur = data?.plan_code || "STARTER";
  const cycle = data?.billing_cycle || "MONTHLY";
  const licences = data?.licences || 0;
  const [seats, setSeats] = useState(licences);
  useEffect(() => { setSeats(data?.licences || 0); }, [data]);
  const curIdx = TIERS.findIndex((x) => x.code === cur);

  async function change(patch: any) {
    const r = await api.execute("CZ_PLAN_CHANGE", { plan_code: cur, billing_cycle: cycle, licences, ...patch });
    if (r.status === 200) { toast.show(Z.updated, "success"); reload(); } else toast.show(r.data?.message || t.err5xx, "error");
  }
  return (<>
    <H>{Z.nav.plan}</H>
    <p className="cz-intro">Starter et Scale-up sont en libre-service ; Grow et Enterprise sur mesure avec notre équipe.</p>
    <div className="cz-tiers">
      {TIERS.map((tr, i) => (
        <div className={"tier-card" + (tr.code === cur ? " cur" : "")} key={tr.code}>
          {tr.code === cur && <span className="tier-badge">Actuelle</span>}
          <div className="tier-name">{tr.name}</div>
          <div className="tier-price">{tr.price}</div>
          <ul className="tier-feats">{tr.feats.map((f) => <li key={f}>{f}</li>)}</ul>
          {tr.code === cur ? <button className="btn-sm" disabled>{Z.currentPlan}</button>
            : !tr.self ? <button className="btn-sm" onClick={() => toast.show(t.soon, "info")}>Contacter les ventes</button>
            : <button className="btn-sm primary" onClick={() => change({ plan_code: tr.code })}>{i < curIdx ? "Rétrograder" : "Upgrader"}</button>}
        </div>
      ))}
    </div>
    <div className="cz-card seats-panel" style={{ marginTop: 18 }}>
      <h3>{Z.licencesLabel}</h3>
      <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 16 }}>
        <div className="wz-stepper">
          <button onClick={() => setSeats(Math.max(1, seats - 1))}>−</button>
          <b>{seats}</b>
          <button onClick={() => setSeats(seats + 1)}>+</button>
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
          <span className="cz-empty" style={{ padding: 0 }}>{Z.billingCycle} : {cycle}</span>
          <button className="btn-sm primary" disabled={seats === licences} onClick={() => change({ licences: seats })}>Mettre à jour</button>
        </div>
      </div>
    </div>
  </>);
}

/* ── Options ──────────────────────────────────────────────────────────── */
function Options() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data, reload } = useSectionData("CZ_OPTION_LIST");
  const modules = data?.modules || [];
  const options = data?.options || [];
  async function toggle(code: string, enabled: boolean) {
    const r = await api.execute("CZ_OPTION_TOGGLE", { option_code: code, enabled: !enabled });
    if (r.status === 200) reload(); else toast.show(r.data?.message || t.err5xx, "error");
  }
  const priceLabel = (m: any) => (m.core || m.price == null) ? "Inclus dans l'offre" : `${m.price} € / mois`;

  // Module — one full-width card per line (exact prototype layout).
  const modCard = (m: any) => (
    <div className={"modrow" + (m.enabled ? " on" : "")} key={m.module_code}>
      <div className="head">
        <span className="mic"><i className={"fa-solid " + (m.icon || "fa-puzzle-piece")} /></span>
        <div style={{ flex: 1, minWidth: 0 }}>
          <div className="nrow">
            <span className="mname">{m.name}</span>
            {m.enabled && <span className="pill-active">Actif</span>}
            {m.core && <span className="pill-core">Core</span>}
          </div>
          <div className="mdesc">{m.description}</div>
          {(m.features || []).length > 0 && (<>
            <div className="featlab">Inclut par défaut</div>
            <div className="feats">
              {m.features.map((ft: string) => (
                <span className="feat-chip" key={ft}><i className="fa-solid fa-check" /> {ft}</span>
              ))}
            </div>
          </>)}
        </div>
        <div className="right">
          <span className="mprice">{priceLabel(m)}</span>
          {m.core
            ? <button className="btn-mod included">Inclus</button>
            : m.enabled
              ? <button className="btn-mod ghost" onClick={() => toggle(m.module_code, true)}>Désactiver</button>
              : <button className="btn-mod" onClick={() => toggle(m.module_code, false)}>Activer le module</button>}
        </div>
      </div>
    </div>
  );

  // Option du compte — small card, blue mini buttons.
  const optCard = (o: any) => (
    <div className={"optcard" + (o.enabled ? " on" : "")} key={o.module_code}>
      <span className="mic"><i className={"fa-solid " + (o.icon || "fa-puzzle-piece")} /></span>
      <div className="nrow">
        <span className="mname">{o.name}</span>
        {o.enabled && <span className="pill-on">On</span>}
      </div>
      <div className="mdesc">{o.description}</div>
      <div className="frow">
        <span className="mprice">{o.price != null ? `${o.price} € / mois` : "Inclus"}</span>
        {o.enabled
          ? <button className="btn-mini ghost" onClick={() => toggle(o.module_code, true)}>Mettre en pause</button>
          : <button className="btn-mini" onClick={() => toggle(o.module_code, false)}>Activer</button>}
      </div>
    </div>
  );

  return (<>
    <H>{Z.nav.options}</H>
    <p style={{ font: "400 15px/1.6 var(--font-body)", color: "var(--gray-600)", margin: "0 0 8px", maxWidth: 680 }}>
      Votre offre Popay se compose de <strong style={{ color: "var(--near-black)" }}>modules</strong>, chacun
      avec ses <strong style={{ color: "var(--near-black)" }}>options additionnelles</strong>. Les deux influencent
      le prix de votre abonnement. Activer un module allume ses fonctions par défaut et débloque ses options.
      {data?.legislation ? ` Tarifs affichés pour votre législation (${data.legislation}).` : ""}
    </p>
    <p style={{ font: "400 13px/1.5 var(--font-body)", color: "var(--gray-500)", margin: "0 0 20px", maxWidth: 680 }}>
      <i className="fa-solid fa-circle-info" style={{ color: "var(--blue)", marginRight: 6 }} />
      La configuration &amp; personnalisation de chaque module se trouve dans « Paramètres » — gérée par un admin Application.
    </p>

    <div className="cz-sec-label" style={{ margin: "4px 0 14px" }}>Modules</div>
    <div className="mod-list" style={{ marginBottom: 26 }}>
      {modules.length === 0 ? <p className="cz-empty">—</p> : modules.map(modCard)}
    </div>

    <div className="cz-sec-label" style={{ margin: "26px 0 14px" }}>Options du compte</div>
    <div className="opt-grid">
      {options.length === 0 ? <p className="cz-empty">—</p> : options.map(optCard)}
    </div>
  </>);
}

/* ── Admins ───────────────────────────────────────────────────────────── */
const ROLE_CODES = ["appadmin", "finance", "support", "data"];
function Admins() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data, reload } = useSectionData("CZ_ADMIN_LIST");
  const admins = data?.admins || [];
  const [invite, setInvite] = useState(false);
  const [editRoles, setEditRoles] = useState<string | null>(null);
  const [email, setEmail] = useState(""); const [sel, setSel] = useState<string[]>(["support"]);
  const roleLabel = (r: string) => (Z as any)["role" + r.charAt(0).toUpperCase() + r.slice(1)] || r;
  const toggleSel = (r: string) => setSel((s) => s.includes(r) ? s.filter((x) => x !== r) : [...s, r]);

  async function doInvite() {
    const r = await api.execute("CZ_ADMIN_INVITE", { email, roles: sel });
    if (r.status === 201) { toast.show(Z.saved, "success"); setInvite(false); setEmail(""); reload(); } else toast.show(r.data?.message || t.err5xx, "error");
  }
  async function doSaveRoles() {
    const r = await api.execute("CZ_ADMIN_ROLES", { email: editRoles, roles: sel });
    if (r.status === 200) { toast.show(Z.updated, "success"); setEditRoles(null); reload(); } else toast.show(r.data?.message || t.err5xx, "error");
  }
  async function doRevoke(em: string) {
    const r = await api.execute("CZ_ADMIN_REVOKE", { email: em });
    if (r.status === 200) { toast.show(Z.updated, "success"); reload(); } else toast.show(r.data?.message || t.err5xx, "error");
  }
  const initials = (em: string) => (em || "?").slice(0, 2).toUpperCase();
  return (<>
    <H>{Z.nav.admins}</H>
    <p className="cz-intro">Gérez qui accède à cet espace et avec quels rôles.</p>
    <div className="cz-roles">
      {ROLE_DEFS.map((r) => (
        <div className="role-card" key={r.code}>
          <div className="rh"><span className="ric" style={{ background: r.bg, color: r.color }}><i className={"fa-solid " + r.icon} /></span><span className="rname">{r.name}</span></div>
          <div className="rdesc">{r.desc}</div>
        </div>
      ))}
    </div>
    <div className="cz-card"><h3>{Z.nav.admins}<button className="btn-sm primary" onClick={() => { setSel(["support"]); setInvite(true); }}><i className="fa-solid fa-plus" /> {Z.invite}</button></h3>
      {admins.length === 0 ? <p className="cz-empty">—</p> : admins.map((a: any) => (
        <div className="admin-row" key={a.email}>
          <div className="who">
            <span className="contact-av" style={{ width: 40, height: 40, flex: "0 0 40px", background: "#EAF6F9", color: "var(--blue)", fontSize: 14 }}>{initials(a.email)}</span>
            <div><b style={{ font: "600 14px var(--font-display)" }}>{a.email}</b>
              <div style={{ marginTop: 5, display: "flex", gap: 5, flexWrap: "wrap" }}>
                {(a.roles || []).map((r: string) => {
                  const d = ROLE_DEFS.find((x) => x.code === r);
                  return <span key={r} style={{ display: "inline-flex", alignItems: "center", gap: 5, font: "700 10.5px var(--font-display)", padding: "3px 9px", borderRadius: 999, background: d?.bg || "#EAF6F9", color: d?.color || "var(--blue)" }}>{roleLabel(r)}</span>;
                })}
              </div>
            </div>
          </div>
          <div>
            <button className="btn-sm" onClick={() => { setSel(a.roles || []); setEditRoles(a.email); }}><i className="fa-solid fa-pen" /> {Z.editRoles}</button>
            <button className="btn-sm danger" style={{ marginLeft: 8 }} onClick={() => doRevoke(a.email)}>{Z.revoke}</button>
          </div>
        </div>
      ))}
    </div>
    {(invite || editRoles) && (
      <div className="ovl" onClick={() => { setInvite(false); setEditRoles(null); }}>
        <div className="modal" onClick={(e) => e.stopPropagation()}>
          <h3 className="big">{invite ? "Inviter un administrateur" : `Modifier les rôles — ${editRoles}`}</h3>
          <p className="msub">
            {invite
              ? "La personne recevra une invitation par email pour rejoindre votre espace."
              : "Attribuez un ou plusieurs rôles. Les quatre ensemble donnent l'accès complet."}
          </p>
          {invite && (
            <div className="field"><label>Email professionnel</label>
              <input className="wz-input" placeholder="nom@entreprise.com" value={email} onChange={(e) => setEmail(e.target.value)} autoFocus />
            </div>
          )}
          {invite && <label style={{ display: "block", fontWeight: 600, fontSize: 12, fontFamily: "var(--font-display)", color: "var(--gray-700)", marginBottom: 6 }}>Rôles — attribuez-en un ou plusieurs</label>}
          {ROLE_DEFS.map((r) => {
            const on = sel.includes(r.code);
            return (
              <div key={r.code} className={"rolerow" + (on ? " sel" : "")} onClick={() => toggleSel(r.code)}>
                <span className="box">{on && <i className="fa-solid fa-check" />}</span>
                <i className={"fa-solid " + r.icon + " ric"} style={{ color: r.color }} />
                <div style={{ flex: 1 }}><b>{r.name}</b><span>{r.desc}</span></div>
              </div>
            );
          })}
          <div className="foot">
            <button className="btn-sm" onClick={() => { setInvite(false); setEditRoles(null); }}>{Z.cancel}</button>
            <button className="btn-sm primary" disabled={sel.length === 0 || (invite && !email.trim())}
              onClick={invite ? doInvite : doSaveRoles}>
              {invite ? <><i className="fa-solid fa-paper-plane" /> Envoyer l'invitation</> : "Enregistrer les rôles"}
            </button>
          </div>
        </div>
      </div>
    )}
  </>);
}

/* ── Tickets ──────────────────────────────────────────────────────────── */
function Tickets() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data, reload } = useSectionData("CZ_TICKET_LIST");
  const tickets = data?.tickets || [];
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ subject: "", category: "account", priority: "NORMAL", body: "" });
  async function create() {
    const r = await api.execute("CZ_TICKET_CREATE", form);
    if (r.status === 201) { toast.show(Z.ticketCreated, "success"); setOpen(false); setForm({ subject: "", category: "account", priority: "NORMAL", body: "" }); reload(); } else toast.show(r.data?.message || t.err5xx, "error");
  }
  const [filter, setFilter] = useState("all");
  const shown = tickets.filter((tk: any) => filter === "all" || (filter === "account" ? tk.category === "account" : tk.category !== "account"));
  return (<>
    <H>{Z.nav.tickets}</H>
    <p className="cz-intro">Suivez vos demandes et ouvrez de nouveaux tickets auprès de Popay.</p>
    <div className="cz-tabs">
      {[["all", "Tous"], ["account", "Compte"], ["solution", "Solution de paie"]].map(([k, lab]) => (
        <button key={k} className={filter === k ? "on" : ""} onClick={() => setFilter(k)}>{lab}</button>
      ))}
    </div>
    <div className="cz-card"><h3>{Z.nav.tickets}<button className="btn-sm primary" onClick={() => setOpen(true)}><i className="fa-solid fa-plus" /> {Z.newTicket}</button></h3>
      {shown.length === 0 ? <p className="cz-empty">—</p> : shown.map((tk: any) => (
        <div className="tkt-row" key={tk.ticket_id}>
          <span className="tkt-ic"><i className="fa-solid fa-ticket" /></span>
          <div style={{ flex: 1 }}><b>{tk.subject}</b><div style={{ color: "var(--p-muted)", fontSize: "var(--fs-base)" }}>#{tk.ticket_id} · {tk.category} · {tk.priority} · {tk.date}</div></div>
          <span className={"pill-status " + (tk.status === "CLOSED" ? "ps-ready" : tk.status === "PENDING" ? "ps-prog" : "ps-todo")}>{tk.status}</span>
        </div>
      ))}
    </div>
    {open && (
      <Modal title={Z.newTicket} onClose={() => setOpen(false)} onSave={create}>
        <div className="field"><label>{Z.subject}</label><input className="wz-input" value={form.subject} onChange={(e) => setForm({ ...form, subject: e.target.value })} /></div>
        <div className="field"><label>{Z.priority}</label>
          <select className="wz-select" value={form.priority} onChange={(e) => setForm({ ...form, priority: e.target.value })}><option>LOW</option><option>NORMAL</option><option>HIGH</option></select></div>
        <div className="field"><label>{Z.message}</label><textarea className="wz-input" rows={4} value={form.body} onChange={(e) => setForm({ ...form, body: e.target.value })} /></div>
      </Modal>
    )}
  </>);
}

/* ── Contacts ─────────────────────────────────────────────────────────── */
const CONTACT_DEFS = [
  { code: "technical", label: "Contact technique", icon: "fa-laptop-code", desc: "Intégrations & questions techniques" },
  { code: "procurement", label: "Achats", icon: "fa-cart-shopping", desc: "Achats & gestion fournisseurs" },
  { code: "contract", label: "Titulaire du contrat", icon: "fa-file-signature", desc: "Signe & détient le contrat" },
  { code: "responsible", label: "Responsable", icon: "fa-user", desc: "Référent métier pour Popay" },
];
function Contacts() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data, reload } = useSectionData("CZ_CONTACT_LIST");
  const [popay, setPopay] = useState<any[]>([]);
  useEffect(() => {
    api.execute("CZ_POPAY_CONTACTS").then((r) => { if (r.status === 200) setPopay(r.data?.contacts || []); });
  }, []);
  const saved: Record<string, any> = {};
  (data?.contacts || []).forEach((c: any) => { saved[c.contact_code] = c; });
  const [edit, setEdit] = useState<string | null>(null);
  const [form, setForm] = useState({ contact_code: "", name: "", email: "", phone: "" });

  function openEdit(code: string) {
    const c = saved[code] || {};
    setForm({ contact_code: code, name: c.name || "", email: c.email || "", phone: c.phone || "" });
    setEdit(code);
  }
  async function save() {
    const r = await api.execute("CZ_CONTACT_SAVE", form);
    if (r.status === 200) { toast.show(Z.saved, "success"); setEdit(null); reload(); } else toast.show(r.data?.message || t.err5xx, "error");
  }
  const defLabel = (code: string) => CONTACT_DEFS.find((d) => d.code === code)?.label || code;

  return (<>
    <H>{Z.keyContacts}</H>

    {/* Popay contacts — driven by the company's legislation */}
    <div className="cz-sec-label">Vos contacts Popay</div>
    <div className="cz-cards2">
      {popay.map((c: any) => (
        <div className="contact-card" key={c.contact_type}>
          <div className="contact-head">
            {c.initials
              ? <span className="contact-av" style={{ background: c.accent || "#7D326D", color: "#fff" }}>{c.initials}</span>
              : <span className="contact-ic"><i className={"fa-solid " + (c.icon || "fa-headset")} /></span>}
            <div>
              <div className="contact-role" style={c.initials ? { color: c.accent || "#7D326D" } : undefined}>{c.role_label}</div>
              <div className="contact-name">{c.name}</div>
            </div>
          </div>
          {c.email && <div className="contact-row"><i className="fa-solid fa-envelope" /> {c.email}</div>}
          {c.phone && <div className="contact-row"><i className="fa-solid fa-phone" /> {c.phone}</div>}
          {c.action_label && <div className="contact-row"><i className={"fa-solid " + (c.action_icon || "fa-arrow-right")} /> {c.action_label}</div>}
        </div>
      ))}
    </div>

    {/* Customer key contacts (4 fixed roles, editable) */}
    <div className="cz-sec-head">
      <div className="cz-sec-label">{Z.keyContacts}</div>
      <div className="cz-sec-hint">Les personnes que Popay contacte chez vous</div>
    </div>
    <div className="cz-cards4">
      {CONTACT_DEFS.map((d) => {
        const c = saved[d.code] || {};
        return (
          <div className="contact-card" key={d.code}>
            <button className="edit" title={Z.edit} onClick={() => openEdit(d.code)}><i className="fa-solid fa-pen" /></button>
            <span className="contact-ic"><i className={"fa-solid " + d.icon} /></span>
            <div className="contact-role" style={{ marginTop: 14 }}>{d.label}</div>
            <div className="contact-name">{c.name || "—"}</div>
            <div className="contact-desc">{d.desc}</div>
            {c.email && <div className="contact-row"><i className="fa-solid fa-envelope" /> {c.email}</div>}
            {c.phone && <div className="contact-row"><i className="fa-solid fa-phone" /> {c.phone}</div>}
          </div>
        );
      })}
    </div>

    {edit && (
      <Modal title={defLabel(edit)} onClose={() => setEdit(null)} onSave={save}>
        <div className="field"><label>Nom</label><input className="wz-input" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} /></div>
        <div className="field"><label>Email</label><input className="wz-input" value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} /></div>
        <div className="field"><label>Téléphone</label><input className="wz-input" value={form.phone} onChange={(e) => setForm({ ...form, phone: e.target.value })} /></div>
      </Modal>
    )}
  </>);
}

/* ── Settings ─────────────────────────────────────────────────────────── */
// Accent swatches (Personnalisation) + module configuration tree (ported from
// the design prototype). Values persist inside the free-form settings JSON.
const ACCENTS = ["#009DC5", "#7D326D", "#E57146", "#5C8A1E", "#1D171A"];
type CfgOpt = { id: string; label: string; desc: string; type: "toggle" | "lov"; values?: string[]; def?: string | boolean; advanced?: boolean };
type CfgFeat = { key: string; label: string; options: CfgOpt[] };
type CfgMod = { key: string; name: string; icon: string; features: CfgFeat[] };
const CFGTREE: CfgMod[] = [
  { key: "payroll", name: "Paie", icon: "fa-money-check-dollar", features: [
    { key: "payslip", label: "Bulletins de paie", options: [
      { id: "lang", label: "Langue du bulletin", desc: "Langue de génération des bulletins.", type: "lov", values: ["Selon l'employé", "English", "Français", "Nederlands"], advanced: true },
      { id: "template", label: "Modèle de mise en page", desc: "Niveau de détail affiché sur chaque bulletin.", type: "lov", values: ["Standard", "Détaillé", "Compact"] },
      { id: "distribute", label: "Publication auto sur le portail", desc: "Diffuse automatiquement les bulletins dans le self-service employé.", type: "toggle", def: true } ] },
    { key: "runs", label: "Cycles de paie", options: [
      { id: "freq", label: "Fréquence de paie", desc: "Fréquence de génération d'un cycle de paie.", type: "lov", values: ["Mensuelle", "Toutes les 4 semaines", "Bimensuelle"] },
      { id: "payday", label: "Jour de paie", desc: "Quand les salaires nets sont versés.", type: "lov", values: ["Dernier jour ouvré", "Le 25", "Le 1er du mois suivant"], advanced: true },
      { id: "thirteenth", label: "13e mois", desc: "Inclure un 13e salaire de fin d'année.", type: "toggle", def: true } ] },
    { key: "comp", label: "Conformité", options: [
      { id: "secretariat", label: "Organisme social", desc: "Organisme qui traite vos déclarations légales.", type: "lov", values: ["CNSS", "IPRES", "CSS"], advanced: true },
      { id: "autofile", label: "Déclarations automatiques", desc: "Soumet automatiquement les déclarations légales.", type: "toggle", def: true } ] } ] },
  { key: "docs", name: "Documents", icon: "fa-folder", features: [
    { key: "storage", label: "Stockage & conservation", options: [
      { id: "retention", label: "Durée de conservation", desc: "Durée de conservation des documents avant effacement.", type: "lov", values: ["5 ans", "7 ans", "10 ans"], def: "7 ans", advanced: true },
      { id: "vault", label: "Coffre documentaire employé", desc: "Donne à chaque employé un espace documentaire personnel.", type: "toggle", def: true } ] },
    { key: "esign", label: "Signature électronique", options: [
      { id: "require", label: "Signature électronique requise", desc: "Les contrats doivent être signés électroniquement avant activation.", type: "toggle" },
      { id: "provider", label: "Fournisseur de signature", desc: "Service utilisé pour les signatures électroniques.", type: "lov", values: ["Popay Sign", "DocuSign", "Adobe Sign"], advanced: true } ] } ] },
  { key: "time", name: "Temps & présences", icon: "fa-business-time", features: [
    { key: "attendance", label: "Présences", options: [
      { id: "workweek", label: "Semaine de travail", desc: "Jours travaillés standard.", type: "lov", values: ["Lun–Ven", "Lun–Sam", "Personnalisé"] },
      { id: "ot", label: "Heures supp. au-delà de", desc: "Seuil hebdomadaire avant heures supplémentaires.", type: "lov", values: ["40 h / semaine", "44 h / semaine"] } ] } ] },
  { key: "leave", name: "Congés & absences", icon: "fa-umbrella-beach", features: [
    { key: "policy", label: "Politique de congés", options: [
      { id: "yearStart", label: "Début de l'année de congés", desc: "Début de l'année d'acquisition.", type: "lov", values: ["1er janvier", "Anniversaire de souscription"] },
      { id: "days", label: "Jours annuels par défaut", desc: "Jours légaux plus jours extra-légaux.", type: "lov", values: ["20", "25", "30"], def: "25" },
      { id: "approval", label: "Validation manager", desc: "Exige la validation des congés par un manager.", type: "toggle", def: true } ] } ] },
  { key: "recruit", name: "Recruit", icon: "fa-user-plus", features: [
    { key: "pipeline", label: "Pipeline", options: [
      { id: "careers", label: "Page carrières publique", desc: "Publie les postes sur une page publique.", type: "toggle", def: true },
      { id: "stages", label: "Étapes du pipeline", desc: "Profondeur du pipeline de recrutement.", type: "lov", values: ["Simple", "Standard", "Détaillé"], def: "Standard" } ] } ] },
  { key: "perform", name: "Perform", icon: "fa-arrow-trend-up", features: [
    { key: "reviews", label: "Entretiens", options: [
      { id: "cycle", label: "Cycle d'entretiens", desc: "Fréquence des entretiens.", type: "lov", values: ["Annuel", "Semestriel", "Trimestriel"] },
      { id: "self", label: "Auto-évaluation", desc: "Permet aux employés de s'auto-évaluer.", type: "toggle", def: true } ] } ] },
  { key: "reports", name: "Reporting & analytics", icon: "fa-chart-column", features: [
    { key: "defaults", label: "Valeurs par défaut", options: [
      { id: "currency", label: "Devise par défaut", desc: "Devise utilisée dans les rapports.", type: "lov", values: ["XOF", "EUR", "USD"] },
      { id: "fy", label: "Début d'exercice fiscal", desc: "Premier mois de l'exercice fiscal.", type: "lov", values: ["Janvier", "Avril", "Juillet"] } ] } ] },
];

function Settings({ onNav }: { onNav: (s: string) => void }) {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { data } = useSectionData("CZ_SETTINGS_GET");
  const [form, setForm] = useState<any>({});
  const [dirty, setDirty] = useState(false);
  const [saving, setSaving] = useState(false);
  const [expanded, setExpanded] = useState<Record<string, boolean>>({ payroll: true });
  const [selMod, setSelMod] = useState("payroll");
  const [selFeat, setSelFeat] = useState("payslip");
  const [logoSrc, setLogoSrc] = useState<string | null>(null);
  const [logoBusy, setLogoBusy] = useState(false);
  const logoInput = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (data?.settings) { try { setForm(JSON.parse(data.settings) || {}); setDirty(false); } catch { /* */ } }
  }, [data]);

  // Company logo lives in the real Popay store (ppy_doc_company_prefs).
  useEffect(() => {
    api.execute("CZ_LOGO_GET").then((r) => {
      if (r.status === 200 && r.data?.has_logo) {
        const b64 = String(r.data.content_b64 || "").replace(/\s/g, ""); // strip MIME line breaks
        setLogoSrc(`data:${r.data.mime};base64,${b64}`);
      }
    });
  }, []);

  // Resize client-side (keeps the base64 small) then persist to Popay.
  function onLogoFile(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (e.target) e.target.value = "";
    if (!file) return;
    const reader = new FileReader();
    reader.onload = () => {
      const img = new Image();
      img.onload = async () => {
        const max = 240;
        const scale = Math.min(1, max / Math.max(img.width, img.height));
        const w = Math.max(1, Math.round(img.width * scale));
        const h = Math.max(1, Math.round(img.height * scale));
        const canvas = document.createElement("canvas");
        canvas.width = w; canvas.height = h;
        canvas.getContext("2d")!.drawImage(img, 0, 0, w, h);
        const dataUrl = canvas.toDataURL("image/png");
        const b64 = dataUrl.split(",")[1] || "";
        setLogoBusy(true);
        const r = await api.execute("CZ_LOGO_SAVE", { content_b64: b64, mime: "image/png", filename: file.name });
        setLogoBusy(false);
        if (r.status === 200) { setLogoSrc(dataUrl); toast.show(Z.saved, "success"); }
        else toast.show(r.data?.message || t.err5xx, "error");
      };
      img.src = reader.result as string;
    };
    reader.readAsDataURL(file);
  }

  // Changes are staged locally; persisted explicitly via the Save button.
  function patch(next: any) { setForm(next); setDirty(true); }
  async function save() {
    setSaving(true);
    const r = await api.execute("CZ_SETTINGS_SAVE", form);
    setSaving(false);
    if (r.status === 200) { toast.show(Z.saved, "success"); setDirty(false); }
    else toast.show(r.data?.message || t.err5xx, "error");
  }
  const set = (k: string, v: any) => {
    const next = { ...form, [k]: v };
    patch(next);
    // Live preview for personalisation keys.
    if (k === "accent" || k === "font" || k === "textsize") {
      applyTheme({ accent: next.accent, font: next.font, textsize: next.textsize });
    }
  };
  const val = (k: string, dflt: any) => (form[k] === undefined ? dflt : form[k]);

  // module config values live under form.modcfg["mod.feat.opt"]
  const mc = form.modcfg || {};
  const cfgKey = (o: string) => `${selMod}.${selFeat}.${o}`;
  function setCfg(optId: string, v: any) { patch({ ...form, modcfg: { ...mc, [cfgKey(optId)]: v } }); }
  const cfgVal = (o: CfgOpt) => { const k = cfgKey(o.id); return mc[k] !== undefined ? mc[k] : o.def; };

  const curMod = CFGTREE.find((m) => m.key === selMod)!;
  const curFeat = curMod.features.find((f) => f.key === selFeat) || curMod.features[0];

  return (<>
    <H>{Z.settingsTitle}</H>
    <p className="cz-intro" style={{ maxWidth: 620 }}>
      Les paramètres de l'application et les personnalisations choisies lors de votre souscription. Modifiez puis enregistrez vos changements.
    </p>

    <div className="set-grid">
      {/* Localisation */}
      <div className="set-card">
        <div className="h"><i className="fa-solid fa-globe" />Localisation</div>
        <div className="field"><label>Langue de l'espace</label>
          <select className="wz-select" value={val("lang", "fr")} onChange={(e) => set("lang", e.target.value)}>
            <option value="en">English</option><option value="fr">Français</option><option value="nl">Nederlands</option><option value="de">Deutsch</option>
          </select></div>
        <div className="field"><label>Région &amp; formats</label>
          <select className="wz-select" value={val("locale", "sn")} onChange={(e) => set("locale", e.target.value)}>
            <option value="sn">Sénégal (XOF, jj/mm/aaaa)</option><option value="ma">Maroc (MAD)</option><option value="fr">France (€)</option>
          </select></div>
        <div><label style={{ display: "block", fontWeight: 600, fontSize: 12, fontFamily: "var(--font-display)", color: "var(--gray-700)", marginBottom: 6 }}>Pays fiscal</label>
          <div className="set-locked"><i className="fa-solid fa-lock" /> Sénégal — défini à la souscription, contactez-nous pour changer</div></div>
      </div>

      {/* Personnalisation */}
      <div className="set-card">
        <div className="h"><i className="fa-solid fa-palette" />Personnalisation</div>
        <div className="field"><label>Couleur d'accent</label>
          <div className="accents">
            {ACCENTS.map((c) => {
              const on = (val("accent", "#009DC5") || "").toLowerCase() === c.toLowerCase();
              return <div key={c} className="accent-sw" style={{ background: c, borderColor: on ? "var(--near-black)" : "transparent" }} onClick={() => set("accent", c)}>{on && <i className="fa-solid fa-check" />}</div>;
            })}
            <label className="accent-pick" title="Couleur personnalisée">
              <i className="fa-solid fa-eye-dropper" />
              <input type="color" value={val("accent", "#009DC5")} onChange={(e) => set("accent", e.target.value)} />
            </label>
          </div>
          <div className="set-hint">Le contraste est ajusté automatiquement pour rester lisible.</div>
        </div>
        <div className="field"><label>Police d'interface</label>
          <select className="wz-select" value={val("font", "poppins")} onChange={(e) => set("font", e.target.value)}>
            {Object.keys(FONT_STACKS).map((k) => <option key={k} value={k}>{FONT_LABELS[k]}</option>)}
          </select></div>
        <div className="field"><label>Taille du texte</label>
          <div className="seg">
            {Object.keys(TEXTSIZE_ZOOM).map((k) => (
              <button key={k} type="button" className={"seg-btn" + (val("textsize", "normal") === k ? " on" : "")} onClick={() => set("textsize", k)}>{TEXTSIZE_LABELS[k]}</button>
            ))}
          </div></div>
        <div className="field"><label>Modèle de bulletin</label>
          <select className="wz-select" value={val("payslip", "standard")} onChange={(e) => set("payslip", e.target.value)}>
            <option value="standard">Standard</option><option value="detailed">Détail complet</option><option value="compact">Compact</option>
          </select></div>
        <div><label style={{ display: "block", fontWeight: 600, fontSize: 12, fontFamily: "var(--font-display)", color: "var(--gray-700)", marginBottom: 6 }}>Logo de la société</label>
          <div className="set-dash">
            <img src={logoSrc || "./assets/popay-logo-color.png"} />
            <span>Affiché sur les bulletins &amp; le portail</span>
            <input ref={logoInput} type="file" accept="image/*" style={{ display: "none" }} onChange={onLogoFile} />
            <button disabled={logoBusy} onClick={() => logoInput.current?.click()}>{logoBusy ? "…" : "Remplacer"}</button>
          </div></div>
      </div>

      {/* Accès & notifications */}
      <div className="set-card">
        <div className="h"><i className="fa-solid fa-users" />Accès &amp; notifications</div>
        {[
          { k: "self_service", b: "Portail self-service employé", s: "Les employés consultent leurs bulletins & demandent des congés", d: true },
          { k: "twofa", b: "Double authentification (2FA)", s: "Obligatoire pour tous les administrateurs", d: false },
          { k: "notify_invoices", b: "Rappels de factures impayées", s: "Alertes email & in-app pour les factures dues et en retard", d: true },
        ].map((row) => (
          <div className="set-row" key={row.k}>
            <div style={{ flex: 1 }}><b>{row.b}</b><span>{row.s}</span></div>
            <span className={"sw" + (val(row.k, row.d) ? " on" : "")} onClick={() => set(row.k, !val(row.k, row.d))}><i /></span>
          </div>
        ))}
        <div style={{ paddingTop: 16 }}><label>Notifications de facturation</label>
          <select className="wz-select" value={val("notify", "all")} onChange={(e) => set("notify", e.target.value)}>
            <option value="all">Tous les administrateurs</option><option value="billing">Rôle Facturation uniquement</option><option value="me">Moi uniquement</option>
          </select></div>
      </div>
    </div>

    {/* Configuration des modules (master-detail) */}
    <div className="cfg-seclabel">Configuration des modules</div>
    <p className="cfg-intro">
      Configuration &amp; personnalisation de chaque module actif — en grande partie définie lors de votre souscription.
      Parcourez par module et fonction. Pour activer ou désactiver des modules, allez dans{" "}
      <button className="cz-linkblue" style={{ display: "inline", verticalAlign: "baseline" }} onClick={() => onNav("options")}>Options &amp; add-ons</button>.
    </p>
    <div className="cfg-wrap">
      <div className="cfg-tree">
        {CFGTREE.map((m) => (
          <div key={m.key}>
            <button className="cfg-mod" onClick={() => setExpanded({ ...expanded, [m.key]: !expanded[m.key] })}>
              <i className={"fa-solid caret " + (expanded[m.key] ? "fa-chevron-down" : "fa-chevron-right")} />
              <i className={"fa-solid mic " + m.icon} />
              <span className="nm">{m.name}</span>
            </button>
            {expanded[m.key] && m.features.map((f) => (
              <button key={f.key} className={"cfg-feat" + (selMod === m.key && selFeat === f.key ? " on" : "")}
                onClick={() => { setSelMod(m.key); setSelFeat(f.key); }}>{f.label}</button>
            ))}
          </div>
        ))}
      </div>
      <div className="cfg-detail">
        <div className="cfg-crumb">{curMod.name} <i className="fa-solid fa-chevron-right chev" /> <span className="cur">{curFeat.label}</span></div>
        {curFeat.options.map((o) => (
          <div className="cfg-frow" key={o.id}>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div className="lbl"><b>{o.label}</b>{o.advanced && <button className="adv" onClick={() => toast.show(t.soon, "info")}><i className="fa-solid fa-gear" style={{ fontSize: 10 }} /> Avancé</button>}</div>
              <div className="desc">{o.desc}</div>
            </div>
            <div className="ctl">
              {o.type === "toggle"
                ? <span className={"sw" + (cfgVal(o) ? " on" : "")} onClick={() => setCfg(o.id, !cfgVal(o))}><i /></span>
                : <select className="wz-select" value={String(cfgVal(o) ?? (o.values ? o.values[0] : ""))} onChange={(e) => setCfg(o.id, e.target.value)}>
                    {(o.values || []).map((v) => <option key={v} value={v}>{v}</option>)}
                  </select>}
            </div>
          </div>
        ))}
      </div>
    </div>

    {/* Explicit save */}
    <div className="set-savebar">
      {dirty && <span className="set-dirty"><i className="fa-solid fa-circle" /> {Z.unsaved || "Modifications non enregistrées"}</span>}
      <button className="btn-sm primary" disabled={!dirty || saving} onClick={save}>
        {saving
          ? <><i className="fa-solid fa-spinner fa-spin" /> {Z.saving || "Enregistrement…"}</>
          : <><i className="fa-solid fa-floppy-disk" /> {Z.saveChanges || "Enregistrer les modifications"}</>}
      </button>
    </div>
  </>);
}

/* ── Data & privacy ───────────────────────────────────────────────────── */
function DataPrivacy() {
  const { t } = useI18n(); const Z = t.cz; const toast = useToast();
  const { user } = useAuth();
  const [del, setDel] = useState(false); const [step, setStep] = useState(0);
  const [confirm, setConfirm] = useState(""); const [reason, setReason] = useState("");
  const [exportState, setExportState] = useState<"idle" | "working" | "ready">("idle");
  const [exportedAt, setExportedAt] = useState("");
  const [deletionRequested, setDeletionRequested] = useState(false);
  const space = (user?.comp_name || "").toString();

  async function exportData() {
    const r = await api.execute("CZ_DATA_EXPORT");
    if (r.status === 201) {
      setExportState("working");
      window.setTimeout(() => { setExportedAt(new Date().toLocaleString("fr-FR")); setExportState("ready"); }, 1900);
    } else toast.show(r.data?.message || t.err5xx, "error");
  }
  function downloadExport() {
    const payload = { exported_at: exportedAt, company: user?.comp_name, email: user?.email, comp_id: user?.comp_id, note: "Export RGPD Popay Colibri" };
    const b = new Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
    const a = document.createElement("a"); a.href = URL.createObjectURL(b); a.download = "export-rgpd.json"; a.click();
  }
  async function deleteData() {
    const r = await api.execute("CZ_DATA_DELETE", { confirm: true, reason });
    if (r.status === 201) { setDel(false); setDeletionRequested(true); } else toast.show(r.data?.message || t.err5xx, "error");
  }

  return (<>
    <H>{Z.nav.data}</H>
    <div style={{ maxWidth: 760 }}>
      {/* Bannière demande en cours (proto l.605-610) */}
      {deletionRequested && (
        <div style={{ display: "flex", alignItems: "flex-start", gap: 14, background: "#FEECEC", border: "1px solid #F3B7B7", borderRadius: 14, padding: "18px 20px", marginBottom: 22 }}>
          <i className="fa-solid fa-hourglass-half" style={{ color: "#D13F59", fontSize: 20, marginTop: 2 }} />
          <div>
            <div style={{ font: "700 15px var(--font-display)", color: "var(--near-black)", marginBottom: 3 }}>Suppression du compte demandée — en cours d'examen</div>
            <div style={{ font: "400 13.5px/1.55 var(--font-body)", color: "var(--gray-700)" }}>
              Notre équipe examine votre demande et confirmera sous 5 jours ouvrés. Vous pouvez continuer à utiliser Popay d'ici là.
            </div>
          </div>
        </div>
      )}

      {/* Export RGPD (proto l.612-623) */}
      <div style={{ background: "#fff", border: "1px solid var(--gray-200)", borderRadius: 16, padding: 24, marginBottom: 20 }}>
        <div style={{ display: "flex", alignItems: "flex-start", gap: 16 }}>
          <span style={{ width: 46, height: 46, borderRadius: 12, background: "#EAF6F9", color: "var(--blue)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 19, flex: "none" }}>
            <i className="fa-solid fa-file-export" />
          </span>
          <div style={{ flex: 1 }}>
            <div style={{ font: "700 16px var(--font-display)", color: "var(--near-black)", marginBottom: 5 }}>Exporter vos données (RGPD)</div>
            <p style={{ font: "400 13.5px/1.6 var(--font-body)", color: "var(--gray-600)", margin: "0 0 16px" }}>
              Téléchargez une copie complète et exploitable de votre compte — données société, employés, historique de paie et documents. Prête en quelques minutes.
            </p>
            {exportState === "idle" && (
              <button onClick={exportData} style={{ display: "inline-flex", alignItems: "center", gap: 9, font: "600 14px var(--font-display)", padding: "11px 20px", borderRadius: 10, border: "none", background: "var(--blue)", color: "#fff", cursor: "pointer" }}>
                <i className="fa-solid fa-download" /> Demander l'export des données
              </button>
            )}
            {exportState === "working" && (
              <div style={{ display: "inline-flex", alignItems: "center", gap: 11, font: "600 14px var(--font-display)", color: "var(--gray-600)" }}>
                <span style={{ width: 18, height: 18, border: "3px solid var(--gray-200)", borderTopColor: "var(--blue)", borderRadius: "50%", animation: "klbSpin 1s linear infinite" }} /> Préparation de votre export…
              </div>
            )}
            {exportState === "ready" && (
              <div style={{ display: "flex", alignItems: "center", gap: 12, background: "#EAF7DE", border: "1px solid #CFE8AE", borderRadius: 10, padding: "12px 16px" }}>
                <i className="fa-solid fa-circle-check" style={{ color: "#5C8A1E" }} />
                <span style={{ flex: 1, font: "400 13.5px var(--font-body)", color: "var(--near-black)" }}>Export prêt — généré le {exportedAt}</span>
                <button onClick={downloadExport} style={{ font: "600 13px var(--font-display)", padding: "8px 14px", borderRadius: 8, border: "none", background: "var(--blue)", color: "#fff", cursor: "pointer" }}>
                  <i className="fa-solid fa-download" /> Télécharger
                </button>
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Suppression du compte (proto l.625-639) */}
      <div style={{ background: "#fff", border: "1px solid #F3B7B7", borderRadius: 16, padding: 24 }}>
        <div style={{ display: "flex", alignItems: "flex-start", gap: 16 }}>
          <span style={{ width: 46, height: 46, borderRadius: 12, background: "#FEECEC", color: "#D13F59", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 19, flex: "none" }}>
            <i className="fa-solid fa-triangle-exclamation" />
          </span>
          <div style={{ flex: 1 }}>
            <div style={{ font: "700 16px var(--font-display)", color: "var(--near-black)", marginBottom: 5 }}>Supprimer le compte</div>
            <p style={{ font: "400 13.5px/1.6 var(--font-body)", color: "var(--gray-600)", margin: "0 0 16px" }}>
              Ferme définitivement votre espace et efface toutes les données après la période légale de conservation. La demande est examinée — rien n'est supprimé immédiatement.
            </p>
            <button onClick={() => { setStep(0); setConfirm(""); setDel(true); }}
              style={{ display: "inline-flex", alignItems: "center", gap: 9, font: "600 14px var(--font-display)", padding: "11px 20px", borderRadius: 10, border: "1px solid #D13F59", background: "#fff", color: "#D13F59", cursor: "pointer" }}>
              Demander la suppression du compte
            </button>
          </div>
        </div>
      </div>
    </div>

    {del && (
      <div className="ovl" onClick={() => setDel(false)}>
        <div className="modal" onClick={(e) => e.stopPropagation()}>
          <h3 className="big" style={{ color: "#D13F59" }}>{Z.dataDelete}</h3>
          {step === 0 ? (<>
            <p className="msub">{Z.deleteWarn}</p>
            <div className="field"><label>{Z.deleteReason}</label><input className="wz-input" value={reason} onChange={(e) => setReason(e.target.value)} /></div>
            <div className="foot"><button className="btn-sm" onClick={() => setDel(false)}>{Z.cancel}</button><button className="btn-sm danger" onClick={() => setStep(1)}>{t.onb.next}</button></div>
          </>) : (<>
            <p className="msub">{Z.deleteConfirmType} <b>{space}</b></p>
            <input className="wz-input" value={confirm} onChange={(e) => setConfirm(e.target.value)} />
            <div className="foot"><button className="btn-sm" onClick={() => setStep(0)}>{t.onb.back}</button>
              <button className="btn-sm danger" disabled={confirm !== space} onClick={deleteData}>{Z.confirmDelete}</button></div>
          </>)}
        </div>
      </div>
    )}
  </>);
}

/* ── Generic modal ────────────────────────────────────────────────────── */
function Modal({ title, children, onClose, onSave }: { title: string; children: ReactNode; onClose: () => void; onSave: () => void }) {
  const { t } = useI18n();
  return (
    <div className="ovl" onClick={onClose}>
      <div className="modal" onClick={(e) => e.stopPropagation()}>
        <h3>{title}</h3>
        {children}
        <div className="foot">
          <button className="btn-sm" onClick={onClose}>{t.cz.cancel}</button>
          <button className="btn-sm primary" onClick={onSave}>{t.cz.save}</button>
        </div>
      </div>
    </div>
  );
}
