import { useEffect, useRef, useState } from "react";
import { motion, AnimatePresence } from "motion/react";
import {
  ChevronLeft,
  Settings,
  Nfc,
  Eye,
  EyeOff,
  Camera,
  ScanFace,
  Check,
  ChevronRight,
} from "./icons";
import { useApp, SAVED, User } from "./store";
import { Btn, Field, NfcTap, Numpad, SlideToConfirm } from "./ui";
import { TapatanLogo } from "./TapatanBrand";
import { TapatCard3D } from "./TapatCard3D";

function Liveness({ done, onClose }: { done: () => void; onClose: () => void }) {
  const [s, setS] = useState(0);
  const steps = ["Center your face", "Blink your eyes", "Hold steady", "Liveness Confirmed"];
  useEffect(() => {
    if (s < 3) {
      const t = setTimeout(() => setS(s + 1), 1600);
      return () => clearTimeout(t);
    }
    const t = setTimeout(done, 1100);
    return () => clearTimeout(t);
  }, [s, done]);

  return (
    <div className="absolute inset-0 z-[70] bg-[#F2F7F9]/95 backdrop-blur-2xl flex flex-col items-center justify-center px-8">
      <button
        onClick={onClose}
        className="absolute top-14 right-5 px-3 py-1.5 rounded-full bg-white border border-[#0F172A]/[0.07] text-[#475569] text-xs"
        style={{ fontWeight: 600 }}
      >
        Cancel
      </button>
      <div className="relative w-52 h-64">
        <svg viewBox="0 0 100 124" className="absolute inset-0 w-full h-full">
          <ellipse cx="50" cy="62" rx="46" ry="58" fill="none" stroke="rgba(15,23,42,.1)" strokeWidth="2.5" />
          <ellipse
            cx="50"
            cy="62"
            rx="46"
            ry="58"
            fill="none"
            stroke={s === 3 ? "#0D9488" : "#0284C7"}
            strokeWidth="3"
            strokeDasharray="330"
            strokeDashoffset={330 - (s + 1) * 82}
            strokeLinecap="round"
            style={{ transition: "all .6s" }}
          />
        </svg>
        <div className="absolute inset-3 rounded-[50%] bg-white shadow-inner flex flex-col items-center justify-center">
          {s === 3 ? (
            <Check className="w-16 h-16 text-[#0D9488]" weight="Linear" strokeWidth={2.5} />
          ) : (
            <ScanFace className="w-16 h-16 text-[#0284C7]" weight="BoldDuotone" />
          )}
        </div>
      </div>
      <p className="text-[#0B1220] text-[20px] mt-6" style={{ fontWeight: 800 }}>
        {steps[s]}
      </p>
      <p className="text-[#5B6B7C] text-[12px] mt-1">Step {Math.min(s + 1, 3)} of 3</p>
    </div>
  );
}

export default function AuthScreen({ initial = "in", onBack }: { initial?: "in" | "up"; onBack: () => void }) {
  const { signIn, open, say } = useApp();
  const [mode, setMode] = useState<"in" | "up">(initial);
  const [tap, setTap] = useState<null | "auth" | "bind">(null);
  const [email, setEmail] = useState("");
  const [pin, setPin] = useState("");
  const [show, setShow] = useState(false);
  const [showBuildPin, setShowBuildPin] = useState(false);
  const [step, setStep] = useState<1 | 2 | 3 | 4>(1);
  const [handleRaw, setHandleRaw] = useState("");
  const [signingIn, setSigningIn] = useState(false);
  const submitTimerRef = useRef<number | null>(null);

  useEffect(() => {
    return () => {
      if (submitTimerRef.current !== null) {
        window.clearTimeout(submitTimerRef.current);
      }
    };
  }, []);

  const cancelPendingSignIn = () => {
    if (submitTimerRef.current !== null) {
      window.clearTimeout(submitTimerRef.current);
      submitTimerRef.current = null;
    }
    setSigningIn(false);
  };

  const [f, setF] = useState({ name: "", email: "", phone: "", addr: "", pin: "" });
  const [cam, setCam] = useState(false);
  const [id, setId] = useState(false);
  const [live, setLive] = useState(false);
  const [faceOk, setFaceOk] = useState(false);
  const up = (k: keyof typeof f) => (e: React.ChangeEvent<HTMLInputElement>) => setF({ ...f, [k]: e.target.value });

  const activeSignInAccount = SAVED.find((s) => s.email === email);
  const signInHandle =
    activeSignInAccount?.handle ||
    (email.trim() ? "@" + (email.split("@")[0] || "member").toLowerCase() : "@you");

  const signUpHandle = handleRaw
    ? "@" + handleRaw
    : f.name.trim()
    ? "@" + f.name.trim().split(" ")[0].toLowerCase().replace(/[^a-z0-9._]/g, "")
    : "@yourname";
  const signUpHolder = f.name.trim() ? f.name.trim().toUpperCase() : "CARDHOLDER";

  const cardBadgeSignIn = activeSignInAccount ? "JCOP4 · SAVED KEY" : "JCOP4 · EAL4+";
  const stageHasIdentity = !!(handleRaw || f.name.trim());
  const stageHasXray = stageHasIdentity && !!f.email.trim();
  const stageHasContacts = stageHasXray && f.pin.length === 6;

  const triggerAutoSignIn = (targetEmail: string, explicitAcct?: User) => {
    if (signingIn || !targetEmail.trim()) return;
    setSigningIn(true);
    const trimmed = targetEmail.trim();
    const acct = explicitAcct ??
      SAVED.find((s) => s.email === targetEmail) ?? {
        ...SAVED[0],
        email: trimmed,
        name: trimmed.split("@")[0] || "Member",
      };
    submitTimerRef.current = window.setTimeout(() => {
      submitTimerRef.current = null;
      signIn(acct);
    }, 360);
  };

  return (
    <div className="relative h-full">
      <div className="h-full overflow-y-auto no-scrollbar px-5 pt-2 pb-10">
        {/* Clean 3-column Header matching Landing & Lock Screen */}
        <div className="flex items-center justify-between">
          <button
            aria-label="Back"
            onClick={onBack}
            className="w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0B1220]"
          >
            <ChevronLeft className="w-4 h-4" weight="Linear" />
          </button>

          <TapatanLogo size="sm" color="#0B1220" accent="#0D9488" />

          <button
            aria-label="Backend settings"
            onClick={() => open({ type: "backend" })}
            className="w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0B1220]"
          >
            <Settings className="w-[17px] h-[17px]" weight="BoldDuotone" />
          </button>
        </div>

        {/* Segmented Mode Switcher */}
        <div className="flex bg-[#E5EFF3] rounded-full p-1 mt-4 mb-4 relative">
          {(
            [
              { k: "in", l: "Sign In" },
              { k: "up", l: "Create Wallet" },
            ] as const
          ).map((item) => {
            const active = mode === item.k;
            return (
              <button
                key={item.k}
                onClick={() => {
                  cancelPendingSignIn();
                  setMode(item.k);
                  setStep(1);
                }}
                className={`relative flex-1 h-9 rounded-full text-[12.5px] transition-colors ${
                  active ? "text-[#0B1220]" : "text-[#5B6B7C]"
                }`}
                style={{ fontWeight: 700 }}
              >
                {active && (
                  <motion.div
                    layoutId="auth-mode-pill"
                    transition={{ type: "spring", stiffness: 380, damping: 30 }}
                    className="absolute inset-0 bg-white rounded-full shadow-xs"
                  />
                )}
                <span className="relative z-10">{item.l}</span>
              </button>
            );
          })}
        </div>

        {mode === "in" ? (
          <motion.div key="signin" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
            {/* Centralized Live 3D Card Hero matching Landing Page & Lock Page */}
            <div className="relative max-w-[288px] mx-auto mt-1 mb-4">
              <div
                className={`absolute -inset-x-4 -bottom-3 h-14 rounded-full blur-2xl transition-opacity duration-300 pointer-events-none ${
                  signingIn || pin.length > 0 || tap ? "bg-[#14B8A6]/25 opacity-100" : "bg-[#0284C7]/16 opacity-80"
                }`}
              />
              <TapatCard3D
                layoutId="tapat-hero-card"
                handle={signInHandle}
                litPads={signingIn ? 6 : Math.min(6, pin.length)}
                nfcActive={signingIn || tap !== null}
                armed={signingIn || tap !== null}
                badge={signingIn ? "VERIFIED · SIGNING IN" : cardBadgeSignIn}
                cardNumber="4532 •••• •••• 8821"
                floating
                onClick={() => setTap("auth")}
              />
            </div>

            {/* Landing-style Eyebrow & Heading */}
            <div className="mb-3">
              <p className="font-mono-ui text-[#0284C7] text-[10px] tracking-[0.18em] mb-0.5" style={{ fontWeight: 700 }}>
                HARDWARE SIGN IN
              </p>
              <h1 className="text-[#0B1220] text-[26px] leading-[1.08]" style={{ fontWeight: 800, letterSpacing: "-0.03em" }}>
                Welcome back.
              </h1>
            </div>

            {/* Saved Account Quick-Switch Pills */}
            <div className="flex gap-2 overflow-x-auto no-scrollbar pb-1 mb-3">
              {SAVED.map((a) => {
                const selected = email === a.email;
                return (
                  <button
                    key={a.email}
                    type="button"
                    onClick={() => {
                      if (signingIn) return;
                      setEmail(a.email);
                      if (pin.length === 6) {
                        triggerAutoSignIn(a.email, a);
                      }
                    }}
                    className={`rounded-full bg-white flex items-center gap-2 pl-1.5 pr-3.5 py-1.5 flex-shrink-0 border transition ${
                      selected
                        ? "border-[#14B8A6] ring-2 ring-[#14B8A6]/20"
                        : "border-[#0F172A]/[0.07] hover:border-[#0EA5E9]/35"
                    }`}
                  >
                    <span
                      className="w-7 h-7 rounded-full btn-liquid text-white text-[10.5px] flex items-center justify-center"
                      style={{ fontWeight: 800 }}
                    >
                      {a.name.split(" ").map((w) => w[0]).slice(0, 2).join("")}
                    </span>
                    <span className="text-left">
                      <span className="block text-[#0B1220] text-[12px] leading-tight" style={{ fontWeight: 700 }}>
                        {a.name.split(" ")[0]}
                      </span>
                      <span className="block text-[#64748B] text-[9.5px] leading-tight">{a.email}</span>
                    </span>
                  </button>
                );
              })}
            </div>

            {/* Elevated White Form Card */}
            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (email.trim() && pin.length === 6) triggerAutoSignIn(email);
              }}
              onKeyDown={(e) => {
                if (e.key === "Enter" && email.trim() && pin.length === 6) {
                  e.preventDefault();
                  triggerAutoSignIn(email);
                }
              }}
              className="glass !rounded-[24px] p-4 mb-3"
            >
              <Field
                label="Email address"
                type="email"
                placeholder="you@email.com"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
              />
              <div className="relative [&>label]:mb-0">
                <Field
                  label="PIN (6 digits)"
                  type={show ? "text" : "password"}
                  inputMode="numeric"
                  maxLength={6}
                  placeholder="••••••"
                  value={pin}
                  onChange={(e) => {
                    const next = e.target.value.replace(/\D/g, "").slice(0, 6);
                    if (signingIn) return;
                    setPin(next);
                    if (next.length === 6 && email.trim()) {
                      triggerAutoSignIn(email);
                    }
                  }}
                />
                <button
                  type="button"
                  aria-label="Toggle PIN"
                  onClick={() => setShow(!show)}
                  className="absolute right-3 bottom-3 text-[#5B6B7C]"
                >
                  {show ? <EyeOff className="w-4 h-4" weight="Linear" /> : <Eye className="w-4 h-4" weight="Linear" />}
                </button>
              </div>
            </form>

            {/* Clean Passive NFC Status Row */}
            <div className="flex flex-col items-center gap-1 pt-1.5">
              <button
                type="button"
                onClick={() => setTap("auth")}
                className="inline-flex items-center gap-2 px-3 py-1.5 rounded-full text-[#0D9488] hover:bg-[#CCFBF1]/45 transition text-[12px]"
                style={{ fontWeight: 600 }}
              >
                <span className="w-2 h-2 rounded-full bg-[#14B8A6] animate-pulse" />
                <Nfc className="w-4 h-4" weight="Bold" />
                <span>{signingIn ? "Signing in…" : "Tap available"}</span>
              </button>
              {pin.length === 6 && !email.trim() && (
                <p className="text-[#64748B] text-[10.5px] text-center">
                  Select an account or enter email &amp; press Enter
                </p>
              )}
            </div>
          </motion.div>
        ) : (
          <motion.div key="signup" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
            {/* 4-Stage Interactive Card Builder Progress */}
            <div className="grid grid-cols-4 gap-1.5 mb-3">
              {(
                [
                  { n: 1 as const, label: "1. @Handle", ok: true },
                  { n: 2 as const, label: "2. X-Ray", ok: stageHasIdentity },
                  { n: 3 as const, label: "3. Contacts", ok: stageHasXray },
                  { n: 4 as const, label: "4. Seal", ok: stageHasContacts },
                ] as const
              ).map((item) => {
                const active = step === item.n;
                const reached = item.n <= step;
                return (
                  <button
                    key={item.n}
                    type="button"
                    disabled={!item.ok && item.n > step}
                    onClick={() => item.ok && setStep(item.n)}
                    className="text-left disabled:opacity-45 transition-opacity"
                  >
                    <div
                      className={`h-1.5 rounded-full transition-colors ${
                        active ? "bg-[#0284C7]" : reached ? "bg-[#0D9488]" : "bg-[#DCE6EC]"
                      }`}
                    />
                    <p
                      className={`text-[9.5px] mt-1 truncate ${
                        active ? "text-[#0284C7]" : reached ? "text-[#0D9488]" : "text-[#94A3B8]"
                      }`}
                      style={{ fontWeight: 700 }}
                    >
                      {item.label}
                    </p>
                  </button>
                );
              })}
            </div>

            {/* Dedicated 3D Hardware Forge Viewport */}
            <div className="relative h-[214px] rounded-[28px] bg-gradient-to-b from-[#E6F2F6] via-[#EDF6F9] to-[#F5FAFC] border border-[#0E384E]/[0.07] shadow-inner overflow-hidden flex items-center justify-center mb-3.5">
              {/* Soft Studio Radial Lighting & Corner Reticle Ticks */}
              <div
                className={`absolute inset-6 rounded-full blur-2xl pointer-events-none transition-colors duration-500 ${
                  step === 3 || (step === 4 && id && faceOk) ? "bg-[#14B8A6]/18" : "bg-[#0EA5E9]/14"
                }`}
              />
              <span className="absolute top-3 left-3 w-3 h-3 border-t border-l border-[#0E384E]/20 rounded-tl-sm pointer-events-none" />
              <span className="absolute top-3 right-3 w-3 h-3 border-t border-r border-[#0E384E]/20 rounded-tr-sm pointer-events-none" />
              <span className="absolute bottom-3 left-3 w-3 h-3 border-b border-l border-[#0E384E]/20 rounded-bl-sm pointer-events-none" />
              <span className="absolute bottom-3 right-3 w-3 h-3 border-b border-r border-[#0E384E]/20 rounded-br-sm pointer-events-none" />
              <span
                className="absolute top-2.5 right-4 font-mono-ui text-[9px] tracking-[0.14em] text-[#0369A1]/80 bg-white/75 px-2 py-0.5 rounded-full border border-[#0E384E]/[0.06]"
                style={{ fontWeight: 700 }}
              >
                {step === 1
                  ? "30° · HANDLE ZOOM"
                  : step === 2
                  ? "ISO · X-RAY EEPROM"
                  : step === 3
                  ? "30° · GOLD CHIP BAY"
                  : "ASSEMBLING JCOP4"}
              </span>

              <AnimatePresence mode="wait">
                {step !== 2 ? (
                  <motion.div
                    key="forge-card"
                    initial={{ opacity: 0, scale: 0.94 }}
                    animate={{ opacity: 1, scale: 1 }}
                    exit={{ opacity: 0, scale: 0.94 }}
                    transition={{ duration: 0.22 }}
                    className="w-[258px] relative z-10"
                  >
                    <TapatCard3D
                      layoutId="tapat-hero-card"
                      handle={signUpHandle}
                      holder={signUpHolder}
                      cardNumber="4532 •••• •••• 8821"
                      forgedPads={step === 4 ? 6 : f.pin.length}
                      litPads={step === 4 && id && faceOk ? 6 : 0}
                      nfcActive={tap === "bind" || (step === 4 && id && faceOk)}
                      armed={tap === "bind" || (step === 4 && id && faceOk)}
                      badge={
                        step === 1
                          ? "LASER ENGRAVING"
                          : step === 3
                          ? `${f.pin.length}/6 GOLD CONTACTS`
                          : id && faceOk
                          ? "READY TO SEAL"
                          : "VERIFY IDENTITY"
                      }
                      interactive={step === 4}
                      floating={step === 4}
                      cameraPose={
                        step === 1
                          ? { rotateX: 16, rotateY: -30, rotateZ: -5, scale: 1.32, x: 34, y: 24 }
                          : step === 3
                          ? { rotateX: 14, rotateY: -30, rotateZ: -3, scale: 1.3, x: 30, y: -2 }
                          : undefined
                      }
                    />
                  </motion.div>
                ) : (
                  <motion.div
                    key="xray-stage"
                    initial={{ opacity: 0, scale: 0.9 }}
                    animate={{ opacity: 1, scale: 1 }}
                    exit={{ opacity: 0, scale: 0.92 }}
                    transition={{ duration: 0.25 }}
                    className="w-[238px] flex items-center justify-center relative z-10"
                    style={{ perspective: 1000 }}
                  >
                    <div
                      className="relative w-full aspect-[1.586]"
                      style={{
                        transform: "rotateX(46deg) rotateZ(-26deg) scale(0.84)",
                        transformStyle: "preserve-3d",
                      }}
                    >
                      {/* Layer 3: 13.56 MHz NFC Antenna Substrate */}
                      <div
                        className="absolute inset-0 rounded-[20px] border border-[#0284C7]/35 bg-[#E0F2FE]/65 p-2.5 flex items-end justify-between"
                        style={{ transform: "translateZ(-34px)" }}
                      >
                        <svg viewBox="0 0 180 112" className="w-24 h-14 text-[#0284C7]/45" fill="none" aria-hidden="true">
                          <rect x="6" y="6" width="168" height="100" rx="14" stroke="currentColor" strokeWidth="2" strokeDasharray="5 3" />
                          <rect x="14" y="14" width="152" height="84" rx="10" stroke="currentColor" strokeWidth="1.5" />
                          <circle cx="136" cy="56" r="18" stroke="currentColor" strokeWidth="1.5" />
                        </svg>
                        <span className="font-mono-ui text-[7.5px] text-[#0369A1]" style={{ fontWeight: 700 }}>
                          UID 04:7A:93:E2:10:88:01
                        </span>
                      </div>

                      {/* Layer 2: Encrypted Identity EEPROM (Highlighted Active Core) */}
                      <div
                        className="absolute inset-0 rounded-[20px] border-2 border-[#14B8A6] bg-white/92 shadow-[0_0_28px_rgba(20,184,166,0.28)] p-3 flex flex-col justify-between font-mono-ui"
                        style={{ transform: "translateZ(4px)" }}
                      >
                        <div className="flex items-center justify-between">
                          <span className="text-[7.5px] tracking-wider text-[#0F766E]" style={{ fontWeight: 800 }}>
                            EEPROM 0xE2 · IDENTITY CORE
                          </span>
                          <span className="w-1.5 h-1.5 rounded-full bg-[#14B8A6] animate-pulse" />
                        </div>
                        <div className="space-y-1 text-[8.5px]">
                          <div className="flex items-center justify-between gap-2">
                            <span className="text-[#64748B]">EMAIL</span>
                            <span
                              className={`truncate ${f.email.trim() ? "text-[#0F766E]" : "text-[#94A3B8]"}`}
                              style={{ fontWeight: 700 }}
                            >
                              {f.email.trim() || "waiting@email…"}
                            </span>
                          </div>
                          <div className="flex items-center justify-between gap-2">
                            <span className="text-[#64748B]">PHONE</span>
                            <span
                              className={`truncate ${f.phone.trim() ? "text-[#0369A1]" : "text-[#94A3B8]"}`}
                              style={{ fontWeight: 700 }}
                            >
                              {f.phone.trim() || "waiting phone…"}
                            </span>
                          </div>
                          <div className="flex items-center justify-between gap-2">
                            <span className="text-[#64748B]">LOCAL</span>
                            <span
                              className={`truncate ${f.addr.trim() ? "text-[#0369A1]" : "text-[#94A3B8]"}`}
                              style={{ fontWeight: 700 }}
                            >
                              {f.addr.trim() || "waiting city…"}
                            </span>
                          </div>
                        </div>
                      </div>

                      {/* Layer 1: Anodized Top Shell */}
                      <div
                        className="absolute inset-0 rounded-[20px] border border-sky-400/45 bg-[#0B1220]/55 backdrop-blur-[2px] p-3 text-white flex items-start justify-between pointer-events-none"
                        style={{ transform: "translateZ(42px)" }}
                      >
                        <span className="text-[11px] tracking-[-0.02em]" style={{ fontWeight: 700 }}>
                          {signUpHandle}
                        </span>
                        <TapatanLogo size="xs" color="#FFFFFF" accent="#2DD4BF" />
                      </div>
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>
            </div>

            {step === 1 && (
              <motion.div key="stage-1" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
                <div className="mb-3">
                  <p className="font-mono-ui text-[#0284C7] text-[10px] tracking-[0.18em] mb-0.5" style={{ fontWeight: 700 }}>
                    STEP 1 OF 4 · CARD IDENTITY
                  </p>
                  <h1 className="text-[#0B1220] text-[24px] leading-[1.08]" style={{ fontWeight: 800, letterSpacing: "-0.03em" }}>
                    Engrave your @handle.
                  </h1>
                </div>

                <div className="glass !rounded-[24px] p-4 mb-3">
                  <label className="block mb-3">
                    <span className="block text-[#5B6B7C] text-[11px] mb-1 ml-1" style={{ fontWeight: 600 }}>
                      Card @handle
                    </span>
                    <div className="flex items-center h-11 rounded-[14px] bg-[#EEF4F6] px-3.5 focus-within:bg-[#E4EFF3] focus-within:ring-2 focus-within:ring-[#14B8A6]/30 transition">
                      <span className="text-[#0D9488] text-[15px] mr-0.5 select-none" style={{ fontWeight: 800 }}>
                        @
                      </span>
                      <input
                        type="text"
                        placeholder="yourname"
                        value={handleRaw}
                        onChange={(e) =>
                          setHandleRaw(
                            e.target.value
                              .toLowerCase()
                              .replace(/[^a-z0-9._]/g, "")
                              .slice(0, 16)
                          )
                        }
                        className="flex-1 min-w-0 bg-transparent outline-none text-[#0B1220] text-[14px] placeholder:text-[#94A3B8]"
                        style={{ fontWeight: 600 }}
                      />
                    </div>
                  </label>
                  <div className="[&>label]:mb-0">
                    <Field
                      label="Full name (embossed)"
                      placeholder="Maria Clara Reyes"
                      value={f.name}
                      onChange={up("name")}
                    />
                  </div>
                </div>

                <Btn className="w-full" disabled={!stageHasIdentity} onClick={() => setStep(2)}>
                  Next: X-Ray Identity Layer <ChevronRight className="w-4 h-4" weight="Linear" />
                </Btn>
              </motion.div>
            )}

            {step === 2 && (
              <motion.div key="stage-2" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
                <div className="mb-3">
                  <p className="font-mono-ui text-[#0284C7] text-[10px] tracking-[0.18em] mb-0.5" style={{ fontWeight: 700 }}>
                    STEP 2 OF 4 · X-RAY MEMORY
                  </p>
                  <h1 className="text-[#0B1220] text-[24px] leading-[1.08]" style={{ fontWeight: 800, letterSpacing: "-0.03em" }}>
                    Write internal X-Ray data.
                  </h1>
                </div>

                <div className="glass !rounded-[24px] p-4 mb-3">
                  <Field
                    label="Email address"
                    type="email"
                    placeholder="you@email.com"
                    value={f.email}
                    onChange={up("email")}
                  />
                  <Field
                    label="Mobile number"
                    type="tel"
                    placeholder="09XX XXX XXXX"
                    value={f.phone}
                    onChange={up("phone")}
                  />
                  <div className="[&>label]:mb-0">
                    <Field
                      label="City / Address"
                      placeholder="City, Philippines"
                      value={f.addr}
                      onChange={up("addr")}
                    />
                  </div>
                </div>

                <div className="flex gap-2">
                  <Btn variant="glass" className="!px-4" onClick={() => setStep(1)}>
                    Back
                  </Btn>
                  <Btn className="flex-1" disabled={!f.email.trim()} onClick={() => setStep(3)}>
                    Next: Forge Gold Chip <ChevronRight className="w-4 h-4" weight="Linear" />
                  </Btn>
                </div>
              </motion.div>
            )}

            {step === 3 && (
              <motion.div key="stage-3" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
                <div className="flex items-start justify-between gap-2 mb-1">
                  <div>
                    <p className="font-mono-ui text-[#0284C7] text-[10px] tracking-[0.18em] mb-0.5" style={{ fontWeight: 700 }}>
                      STEP 3 OF 4 · 6-PIN GOLD CONTACTS
                    </p>
                    <h1 className="text-[#0B1220] text-[22px] leading-[1.08]" style={{ fontWeight: 800, letterSpacing: "-0.03em" }}>
                      Forge your 6 gold contacts.
                    </h1>
                  </div>
                  <button
                    type="button"
                    aria-label="Toggle PIN digits"
                    onClick={() => setShowBuildPin(!showBuildPin)}
                    className="w-8 h-8 rounded-full glass-pill flex items-center justify-center text-[#5B6B7C] flex-shrink-0 mt-1"
                  >
                    {showBuildPin ? <EyeOff className="w-4 h-4" weight="Linear" /> : <Eye className="w-4 h-4" weight="Linear" />}
                  </button>
                </div>
                <p className="text-[#5B6B7C] text-[11.5px] leading-snug mb-2">
                  Each PIN digit welds one 24k gold contact onto your JCOP4 secure chip.
                </p>

                {/* Interactive 6-Box Gold Contact Matrix */}
                <div
                  className="grid grid-cols-3 grid-rows-2 gap-2 w-[186px] mx-auto my-3 p-2 rounded-[16px] bg-[#0B1220] shadow-md border border-white/10"
                  aria-label={`${f.pin.length} of 6 gold contacts forged`}
                >
                  {[0, 1, 2, 3, 4, 5].map((idx) => {
                    const filled = idx < f.pin.length;
                    const cornerCls =
                      idx === 0
                        ? "rounded-[8px] rounded-tl-[10px]"
                        : idx === 2
                        ? "rounded-[8px] rounded-tr-[10px]"
                        : idx === 3
                        ? "rounded-[8px] rounded-bl-[10px]"
                        : idx === 5
                        ? "rounded-[8px] rounded-br-[10px]"
                        : "rounded-[8px]";
                    return (
                      <motion.div
                        key={idx}
                        animate={{ scale: filled ? [1, 1.08, 1] : 1 }}
                        transition={{ duration: 0.18 }}
                        className={`h-10 ${cornerCls} flex items-center justify-center font-mono-ui text-[12px] select-none transition-colors ${
                          filled
                            ? "text-[#1E1A10] shadow-[inset_0_0.5px_0_rgba(255,255,255,0.6)]"
                            : "bg-[#131C2B] border border-sky-300/15 text-slate-500 text-[10px]"
                        }`}
                        style={
                          filled
                            ? {
                                background: "linear-gradient(135deg, #FDE68A 0%, #D4A63A 52%, #F5D77A 100%)",
                                fontWeight: 800,
                              }
                            : { fontWeight: 700 }
                        }
                      >
                        {filled ? (showBuildPin ? f.pin[idx] : "•") : `P${idx + 1}`}
                      </motion.div>
                    );
                  })}
                </div>

                <Numpad
                  value={f.pin}
                  max={6}
                  onChange={(v) => setF({ ...f, pin: v })}
                />

                <div className="flex gap-2 mt-3">
                  <Btn variant="glass" className="!px-4" onClick={() => setStep(2)}>
                    Back
                  </Btn>
                  <Btn className="flex-1" disabled={f.pin.length < 6} onClick={() => setStep(4)}>
                    Next: Biometric Seal <ChevronRight className="w-4 h-4" weight="Linear" />
                  </Btn>
                </div>
              </motion.div>
            )}

            {step === 4 && (
              <motion.div key="stage-4" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }}>
                <div className="mb-3">
                  <p className="font-mono-ui text-[#0284C7] text-[10px] tracking-[0.18em] mb-0.5" style={{ fontWeight: 700 }}>
                    STEP 4 OF 4 · BIOMETRIC SEAL &amp; NFC BIND
                  </p>
                  <h1 className="text-[#0B1220] text-[24px] leading-[1.08]" style={{ fontWeight: 800, letterSpacing: "-0.03em" }}>
                    Seal &amp; mint your card.
                  </h1>
                </div>

                <div className="space-y-3 mb-4">
                  <button type="button" onClick={() => setCam(true)} className="glass w-full p-4 flex items-center gap-3 text-left">
                    <span className="w-11 h-11 rounded-[14px] bg-[#E0F2FE] text-[#0284C7] flex items-center justify-center">
                      {id ? <Check className="w-5 h-5" weight="Linear" /> : <Camera className="w-5 h-5" weight="BoldDuotone" />}
                    </span>
                    <span className="flex-1">
                      <span className="block text-[#0B1220] text-[14px]" style={{ fontWeight: 700 }}>
                        Capture valid ID photo
                      </span>
                      <span className="text-[#5B6B7C] text-[11px]">
                        {id ? "UMID verified · Ready" : "Passport, UMID or driver's license"}
                      </span>
                    </span>
                    <ChevronRight className="w-4 h-4 text-[#94A3B8]" weight="Linear" />
                  </button>
                  <button type="button" onClick={() => setLive(true)} className="glass w-full p-4 flex items-center gap-3 text-left">
                    <span className="w-11 h-11 rounded-[14px] bg-[#CCFBF1] text-[#0D9488] flex items-center justify-center">
                      {faceOk ? <Check className="w-5 h-5" weight="Linear" /> : <ScanFace className="w-5 h-5" weight="BoldDuotone" />}
                    </span>
                    <span className="flex-1">
                      <span className="block text-[#0B1220] text-[14px]" style={{ fontWeight: 700 }}>
                        Start live face verification
                      </span>
                      <span className="text-[#5B6B7C] text-[11px]">
                        {faceOk ? "Liveness verified · Ready" : "Center → Blink → Confirm"}
                      </span>
                    </span>
                    <ChevronRight className="w-4 h-4 text-[#94A3B8]" weight="Linear" />
                  </button>
                </div>

                <SlideToConfirm
                  label={id && faceOk ? "Slide to Bind JCOP4 Smart Card" : "Complete ID & Face Check Above"}
                  disabled={!id || !faceOk}
                  onConfirm={() => setTap("bind")}
                />

                <button
                  type="button"
                  onClick={() => setStep(3)}
                  className="mx-auto mt-3 block text-[12px] text-[#0284C7] hover:text-[#0D9488] transition"
                  style={{ fontWeight: 700 }}
                >
                  ← Back to Gold Chip
                </button>
              </motion.div>
            )}
          </motion.div>
        )}
      </div>

      {tap === "auth" && (
        <NfcTap
          title="Tap card to sign in"
          apdu={["SELECT 0xA4 · AID F07461…0101", "TPT4 handshake", "GET DATA · cardholder identity"]}
          onCancel={() => setTap(null)}
          doneLabel="Continue"
          onSuccess={() => {
            signIn(activeSignInAccount ?? SAVED[0]);
          }}
        />
      )}
      {tap === "bind" && (
        <NfcTap
          title="Tap card to bind"
          apdu={["SELECT 0xA4", "TPT4 handshake", "STORE DATA 0xE2 · CardIdentity", "Lock UID 04:7A:93:E2:10:88:01"]}
          onCancel={() => setTap(null)}
          doneLabel="Enter tap@tan"
          onSuccess={() => {
            signIn({
              name: f.name.trim() || handleRaw || "Member",
              email: f.email.trim(),
              uid: SAVED[0].uid,
              handle: signUpHandle,
            });
            say("Card forged & bound to wallet");
          }}
        />
      )}
      {live && <Liveness onClose={() => setLive(false)} done={() => { setFaceOk(true); setLive(false); }} />}
      {cam && (
        <div className="absolute inset-0 z-[70] bg-[#0B1220]/90 backdrop-blur-md flex flex-col items-center justify-center px-6">
          <div className="relative w-full aspect-[1.586] rounded-2xl border-2 border-dashed border-[#38BDF8] flex items-center justify-center text-sky-100/70 text-[12px]">
            Align ID inside frame
          </div>
          <button
            aria-label="Shutter"
            onClick={() => { setId(true); setCam(false); }}
            className="mt-10 w-[72px] h-[72px] rounded-full border-4 border-white p-1"
          >
            <span className="block w-full h-full rounded-full bg-white" />
          </button>
        </div>
      )}
    </div>
  );
}
