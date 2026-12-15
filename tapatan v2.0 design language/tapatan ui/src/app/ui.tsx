import { ReactNode, useEffect, useRef, useState } from "react";
import { animate, motion, useMotionValue, useTransform } from "motion/react";
import { X, Check, ShieldAlert, Nfc, Delete, ChevronRight } from "./icons";

export function Sheet({ title, onClose, children, tall }: { title: string; onClose: () => void; children: ReactNode; tall?: boolean }) {
  return (
    <div className="absolute inset-0 z-[60] flex items-end">
      <motion.div initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="absolute inset-0 bg-[#0B1220]/35 backdrop-blur-sm" onClick={onClose} />
      <motion.div
        initial={{ y: "100%" }} animate={{ y: 0 }} transition={{ type: "spring", damping: 30, stiffness: 320 }}
        className={`relative w-full glass-strong !rounded-b-none !rounded-t-[32px] flex flex-col ${tall ? "h-[88%]" : "max-h-[88%]"}`}
      >
        <div className="mx-auto mt-2.5 h-1 w-10 rounded-full bg-[#CBD5E1]" />
        <div className="flex items-center justify-between px-5 pt-3 pb-2">
          <h3 className="text-[#0B1220] text-[17px]" style={{ fontWeight: 800 }}>{title}</h3>
          <button onClick={onClose} aria-label="Close" className="w-8 h-8 rounded-full bg-[#EEF4F6] hover:bg-[#E2EEF2] flex items-center justify-center text-[#475569] transition">
            <X className="w-4 h-4" weight="Linear" />
          </button>
        </div>
        <div className="overflow-y-auto no-scrollbar px-5 pb-8 pt-2.5">{children}</div>
      </motion.div>
    </div>
  );
}

export function Toggle({ on, onChange, label, hint }: { on: boolean; onChange: (b: boolean) => void; label: string; hint?: string }) {
  return (
    <button onClick={() => onChange(!on)} className="w-full flex items-center justify-between gap-3 py-2.5 text-left">
      <span><span className="block text-[#0B1220] text-[13px]" style={{ fontWeight: 600 }}>{label}</span>{hint && <span className="block text-[#64748B] text-[11px]">{hint}</span>}</span>
      <span className={`relative w-[46px] h-[28px] rounded-full flex-shrink-0 transition-colors ${on ? "bg-[#14B8A6]" : "bg-[#CBD5E1]"}`}>
        <span className={`absolute top-[2px] w-6 h-6 rounded-full bg-white shadow transition-all ${on ? "left-[20px]" : "left-[2px]"}`} />
      </span>
    </button>
  );
}

export function Field({ label, mono, ...p }: { label: string; mono?: boolean } & React.InputHTMLAttributes<HTMLInputElement>) {
  return (
    <label className="block mb-3">
      <span className="block text-[#5B6B7C] text-[11px] mb-1 ml-1" style={{ fontWeight: 600 }}>{label}</span>
      <input {...p} className={`w-full h-11 rounded-[14px] bg-[#EEF4F6] px-3.5 text-[#0B1220] text-[14px] placeholder:text-[#94A3B8] outline-none focus:bg-[#E4EFF3] focus:ring-2 focus:ring-[#14B8A6]/30 transition ${mono ? "font-mono-ui" : ""}`} />
    </label>
  );
}

export function Btn({ children, onClick, disabled, variant = "primary", className = "" }: { children: ReactNode; onClick?: () => void; disabled?: boolean; variant?: "primary" | "glass" | "danger"; className?: string }) {
  const v =
    variant === "primary"
      ? "btn-liquid text-white"
      : variant === "danger"
      ? "bg-[#FEE2E2] text-[#DC2626] border border-[#FECACA]"
      : "bg-[#E0F2FE] text-[#0369A1] border border-[#BAE6FD]";
  return (
    <motion.button whileTap={{ scale: 0.97 }} onClick={onClick} disabled={disabled}
      className={`h-12 px-5 rounded-[18px] text-[14px] flex items-center justify-center gap-2 disabled:opacity-40 ${v} ${className}`} style={{ fontWeight: 700 }}>
      {children}
    </motion.button>
  );
}

/**
 * Press-and-hold confirmation button for actions that shouldn't fire on an accidental tap.
 */
export function HoldButton({
  children,
  onConfirm,
  onShortTap,
  holdMs = 850,
  disabled,
  variant = "primary",
  className = "",
}: {
  children: ReactNode;
  onConfirm: () => void;
  onShortTap?: () => void;
  holdMs?: number;
  disabled?: boolean;
  variant?: "primary" | "glass" | "danger";
  className?: string;
}) {
  const [holding, setHolding] = useState(false);
  const [progress, setProgress] = useState(0);
  const rafRef = useRef<number | null>(null);
  const startRef = useRef<number>(0);
  const confirmedRef = useRef(false);

  const stopHold = (fromCancel = false) => {
    if (rafRef.current !== null) {
      cancelAnimationFrame(rafRef.current);
      rafRef.current = null;
    }
    const elapsed = performance.now() - startRef.current;
    const wasHolding = holding;
    setHolding(false);
    setProgress(0);
    if (!fromCancel && wasHolding && !confirmedRef.current && elapsed < 220) {
      onShortTap?.();
    }
  };

  useEffect(() => {
    return () => {
      if (rafRef.current !== null) {
        cancelAnimationFrame(rafRef.current);
      }
    };
  }, []);

  const beginHold = () => {
    if (disabled || holding) return;
    confirmedRef.current = false;
    setHolding(true);
    setProgress(0);
    startRef.current = performance.now();

    const tick = (now: number) => {
      const pct = Math.min(100, ((now - startRef.current) / holdMs) * 100);
      setProgress(pct);
      if (pct >= 100) {
        rafRef.current = null;
        confirmedRef.current = true;
        setHolding(false);
        setProgress(0);
        onConfirm();
        return;
      }
      rafRef.current = requestAnimationFrame(tick);
    };
    rafRef.current = requestAnimationFrame(tick);
  };

  const baseCls =
    variant === "primary"
      ? "btn-liquid text-white"
      : variant === "danger"
      ? "bg-[#FEE2E2] text-[#DC2626] border border-[#FECACA]"
      : "bg-[#E0F2FE] text-[#0369A1] border border-[#BAE6FD]";

  const fillCls =
    variant === "primary"
      ? "bg-white/25"
      : variant === "danger"
      ? "bg-[#DC2626]/20"
      : "bg-[#0D9488]/18";

  return (
    <motion.button
      type="button"
      disabled={disabled}
      animate={{ scale: holding ? 0.985 : 1 }}
      transition={{ duration: 0.14 }}
      onPointerDown={beginHold}
      onPointerUp={() => stopHold(false)}
      onPointerLeave={() => stopHold(true)}
      onPointerCancel={() => stopHold(true)}
      onKeyDown={(e) => {
        if ((e.key === " " || e.key === "Enter") && !e.repeat) {
          e.preventDefault();
          beginHold();
        }
      }}
      onKeyUp={(e) => {
        if (e.key === " " || e.key === "Enter") {
          e.preventDefault();
          stopHold(false);
        }
      }}
      className={`relative overflow-hidden h-12 px-5 rounded-[18px] text-[14px] flex items-center justify-center gap-2 disabled:opacity-40 select-none touch-none ${baseCls} ${className}`}
      style={{ fontWeight: 700 }}
    >
      <span
        aria-hidden="true"
        className={`absolute inset-y-0 left-0 pointer-events-none ${fillCls}`}
        style={{ width: `${progress}%` }}
      />
      <span className="relative z-10 inline-flex items-center justify-center gap-2">{children}</span>
    </motion.button>
  );
}

/**
 * Swipe-to-confirm pill slider for deliberate financial actions (checkout, cash in, binding).
 */
export function SlideToConfirm({
  label,
  onConfirm,
  disabled,
}: {
  label: string;
  onConfirm: () => void;
  disabled?: boolean;
}) {
  const trackRef = useRef<HTMLDivElement>(null);
  const resetTimerRef = useRef<number | null>(null);
  const [maxDrag, setMaxDrag] = useState(220);
  const [done, setDone] = useState(false);
  const x = useMotionValue(0);
  const fillWidth = useTransform(x, (v) => `${Math.max(46, Math.min(maxDrag + 46, v + 46))}px`);
  const labelOpacity = useTransform(x, [0, Math.max(24, maxDrag * 0.5)], [1, 0.12]);

  useEffect(() => {
    const el = trackRef.current;
    if (!el) return;
    const measure = () => {
      setMaxDrag(Math.max(0, el.clientWidth - 54));
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    return () => {
      ro.disconnect();
    };
  }, []);

  useEffect(() => {
    if (disabled) {
      x.set(0);
      setDone(false);
    }
  }, [disabled, x]);

  useEffect(() => {
    return () => {
      if (resetTimerRef.current !== null) {
        window.clearTimeout(resetTimerRef.current);
      }
    };
  }, []);

  const handleDragEnd = () => {
    if (disabled || done) return;
    if (maxDrag > 0 && x.get() >= maxDrag * 0.76) {
      animate(x, maxDrag, { type: "spring", stiffness: 360, damping: 32 });
      setDone(true);
      onConfirm();
      resetTimerRef.current = window.setTimeout(() => {
        resetTimerRef.current = null;
        setDone(false);
        animate(x, 0, { type: "spring", stiffness: 300, damping: 28 });
      }, 450);
    } else {
      animate(x, 0, { type: "spring", stiffness: 360, damping: 30 });
    }
  };

  return (
    <div
      ref={trackRef}
      className={`relative h-[54px] w-full rounded-full bg-[#E2EEF3] border border-[#0EA5E9]/20 p-1 overflow-hidden select-none touch-none ${
        disabled ? "opacity-45 pointer-events-none" : ""
      }`}
      aria-label={label}
    >
      <motion.div
        aria-hidden="true"
        style={{ width: fillWidth }}
        className="absolute inset-y-1 left-1 rounded-full bg-gradient-to-r from-[#0D9488]/22 via-[#14B8A6]/24 to-[#0EA5E9]/28 pointer-events-none"
      />
      <motion.div
        style={{ opacity: labelOpacity }}
        className="absolute inset-0 flex items-center justify-center pl-8 pr-4 pointer-events-none"
      >
        <span className="text-[#0369A1] text-[13px] truncate flex items-center gap-1" style={{ fontWeight: 700 }}>
          <span>{done ? "Confirmed" : label}</span>
          {!done && <ChevronRight className="w-3.5 h-3.5 opacity-70 flex-shrink-0" weight="Linear" />}
        </span>
      </motion.div>
      <motion.div
        drag={disabled || done ? false : "x"}
        dragConstraints={{ left: 0, right: maxDrag }}
        dragElastic={0}
        dragMomentum={false}
        style={{ x }}
        onDragEnd={handleDragEnd}
        whileTap={{ scale: 0.96 }}
        className="relative z-10 w-[46px] h-[46px] rounded-full btn-liquid text-white flex items-center justify-center cursor-grab active:cursor-grabbing shadow-md"
      >
        {done ? (
          <Check className="w-5 h-5" weight="Linear" strokeWidth={2.6} />
        ) : (
          <ChevronRight className="w-5 h-5" weight="Linear" strokeWidth={2.4} />
        )}
      </motion.div>
    </div>
  );
}

export function Numpad({ value, onChange, max = 6 }: { value: string; onChange: (v: string) => void; max?: number }) {
  return (
    <div className="grid grid-cols-3 gap-2.5">
      {["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"].map((k, i) =>
        k === "" ? <span key={i} /> : (
          <motion.button key={i} whileTap={{ scale: 0.92 }} aria-label={k === "⌫" ? "Backspace" : k}
            onClick={() => onChange(k === "⌫" ? value.slice(0, -1) : value.length < max ? value + k : value)}
            className="h-[52px] rounded-[18px] bg-white hover:bg-[#F8FBFC] border border-[#0F172A]/[0.06] shadow-[0_2px_6px_rgba(12,42,64,0.05)] text-[#0B1220] text-xl flex items-center justify-center transition" style={{ fontWeight: 700 }}>
            {k === "⌫" ? <Delete className="w-5 h-5 text-[#475569]" weight="Linear" /> : k}
          </motion.button>
        ))}
    </div>
  );
}

export function PinDots({ n, max = 6 }: { n: number; max?: number }) {
  return (
    <div className="flex justify-center gap-2.5 my-3.5" aria-label={`${n} of ${max} digits entered`}>
      {Array.from({ length: max }).map((_, i) => {
        const active = i < n;
        return (
          <span
            key={i}
            className={`w-6 h-4 rounded-[5px] transition-all duration-200 ${active ? "scale-105" : ""}`}
            style={
              active
                ? {
                    background: "linear-gradient(135deg, #5EEAD4 0%, #14B8A6 55%, #0D9488 100%)",
                    boxShadow: "0 3px 10px rgba(20,184,166,0.28), inset 0 0.5px 0 rgba(255,255,255,0.5)",
                  }
                : {
                    background: "linear-gradient(135deg, #FEF3C7 0%, #EAB308 55%, #FDE68A 100%)",
                    opacity: 0.42,
                    border: "1px solid rgba(212,166,58,0.35)",
                  }
            }
          />
        );
      })}
    </div>
  );
}

/** Full-screen NFC tap simulation: Scanning → Verifying → Approved | Unauthorized(5s retry) */
export function NfcTap({ title, apdu, onSuccess, onCancel, doneLabel = "Done", successNode }: {
  title: string; apdu: string[]; onSuccess: () => void; onCancel: () => void; doneLabel?: string; successNode?: ReactNode;
}) {
  const [phase, setPhase] = useState<"scan" | "verify" | "ok" | "fail">("scan");
  const [step, setStep] = useState(0);
  const [left, setLeft] = useState(5);
  const [forceFail, setForceFail] = useState(false);

  useEffect(() => {
    if (phase === "scan") {
      const t = setTimeout(() => { if (forceFail) { setForceFail(false); setLeft(5); setPhase("fail"); } else { setStep(0); setPhase("verify"); } }, 2400);
      return () => clearTimeout(t);
    }
    if (phase === "verify") {
      if (step < apdu.length) { const t = setTimeout(() => setStep(step + 1), 650); return () => clearTimeout(t); }
      const t = setTimeout(() => setPhase("ok"), 400); return () => clearTimeout(t);
    }
    if (phase === "fail") {
      if (left <= 0) { setPhase("scan"); return; }
      const t = setTimeout(() => setLeft(left - 1), 1000); return () => clearTimeout(t);
    }
  }, [phase, step, left, forceFail, apdu.length]);

  const fail = phase === "fail";
  const tone = fail ? "#EF4444" : phase === "ok" ? "#0D9488" : "#0284C7";
  return (
    <motion.div initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="absolute inset-0 z-[70] bg-[#F2F7F9]/95 backdrop-blur-2xl flex flex-col items-center px-6 pt-14 pb-8">
      <button onClick={onCancel} aria-label="Cancel" className="absolute top-14 right-5 w-9 h-9 rounded-full bg-white border border-[#0F172A]/[0.06] shadow-sm flex items-center justify-center text-[#475569]">
        <X className="w-4 h-4" weight="Linear" />
      </button>
      <h2 className="text-[#0B1220] text-[22px] mt-1 text-center" style={{ fontWeight: 800 }}>
        {phase === "ok" ? "Approved" : fail ? "Unauthorized Card" : phase === "verify" ? "Verifying…" : title}
      </h2>

      <div className="relative flex-1 w-full flex items-center justify-center" style={fail ? { animation: "shake .5s" } : undefined}>
        {!fail && phase !== "ok" && [0, 1, 2].map((i) => (
          <span key={i} className="absolute w-52 h-52 rounded-full border-2" style={{ borderColor: tone, animation: `ring 2.4s ${i * 0.8}s infinite ease-out` }} />
        ))}
        {fail && (
          <svg className="absolute w-56 h-56 -rotate-90" viewBox="0 0 100 100">
            <circle cx="50" cy="50" r="45" fill="none" stroke="rgba(15,23,42,.1)" strokeWidth="3" />
            <circle cx="50" cy="50" r="45" fill="none" stroke="#F59E0B" strokeWidth="3" strokeLinecap="round" strokeDasharray="283" style={{ animation: "dash 5s linear forwards" }} />
          </svg>
        )}
        <motion.div animate={{ scale: phase === "ok" ? 1.08 : 1 }} className="relative w-32 h-32 rounded-full bg-white border border-[#0F172A]/[0.05] shadow-[0_18px_40px_-14px_rgba(14,56,78,0.18)] flex items-center justify-center" >
          {phase === "ok" ? (
            <Check className="w-14 h-14" style={{ color: tone }} strokeWidth={2.5} weight="Linear" />
          ) : fail ? (
            <ShieldAlert className="w-14 h-14" style={{ color: tone }} weight="Bold" />
          ) : (
            <Nfc className="w-14 h-14" style={{ color: tone }} weight="Bold" />
          )}
        </motion.div>
      </div>

      <div className="w-full">
        {phase === "scan" && (
          <>
            <p className="text-center text-[#475569] text-[13px] mb-3">Hold your tap@tan card to the back of your phone</p>
            <button onClick={() => setForceFail(true)} className="mx-auto block text-[11px] text-[#64748B] underline underline-offset-2">Demo: simulate unauthorized card</button>
          </>
        )}
        {phase === "verify" && (
          <div className="text-center">
            <p className="text-[#475569] text-[13px] mb-2">Securely verifying your JCOP4 card…</p>
            <p className="font-mono-ui text-[10.5px] text-[#0284C7]">{apdu[Math.min(step, apdu.length - 1)]}</p>
          </div>
        )}
        {fail && (
          <div className="text-center">
            <p className="text-[#64748B] text-[12px] mb-3">Trying again in {left}s…</p>
            <Btn variant="glass" className="w-full" onClick={() => setPhase("scan")}>Retry Now ({left}s)</Btn>
          </div>
        )}
        {phase === "ok" && (
          <div>
            {successNode}
            <Btn className="w-full mt-3" onClick={onSuccess}>{doneLabel}</Btn>
          </div>
        )}
      </div>
    </motion.div>
  );
}
