import { useState } from "react";
import { motion } from "motion/react";
import { Nfc, ShieldCheck, Zap, Fingerprint } from "./icons";
import { Btn } from "./ui";
import { TapatanLogo } from "./TapatanBrand";
import { TapatCard3D } from "./TapatCard3D";

function Art({ i }: { i: number }) {
  if (i === 0)
    return (
      <div className="relative w-[288px] flex items-center justify-center">
        <div className="absolute -inset-4 rounded-full bg-gradient-to-tr from-[#0EA5E9]/20 via-[#14B8A6]/18 to-[#38BDF8]/15 blur-2xl pointer-events-none" />
        <TapatCard3D
          handle="@you"
          litPads={4}
          badge="JCOP4 · EAL4+"
          cardNumber="4532 •••• •••• 8821"
          floating
          interactive
          className="w-full"
        />
      </div>
    );
  if (i === 1)
    return (
      <div className="relative w-64 h-64 flex items-center justify-center">
        {[0, 1, 2, 3].map((n) => (
          <span
            key={n}
            className="absolute inset-0 rounded-full border-2 border-[#0EA5E9]/35"
            style={{ animation: `ring 3.2s ${n * 0.8}s infinite ease-out` }}
          />
        ))}
        <div className="glass !rounded-[32px] w-28 h-44 rotate-[-8deg] flex items-end justify-center pb-4 -translate-x-9">
          <span className="w-10 h-1 rounded-full bg-[#CBD5E1]" />
        </div>
        <motion.div
          animate={{ x: [28, 4, 28], y: [10, -4, 10] }}
          transition={{ duration: 3.5, repeat: Infinity, ease: "easeInOut" }}
          className="absolute w-[170px] translate-x-6 translate-y-4"
          style={{ rotate: 10 }}
        >
          <TapatCard3D
            handle="@you"
            litPads={6}
            armed
            nfcActive
            compact
            interactive={false}
          />
        </motion.div>
        <span className="absolute w-14 h-14 rounded-full btn-liquid flex items-center justify-center -translate-x-9 -translate-y-6 shadow-lg">
          <Nfc className="w-7 h-7 text-white" weight="BoldDuotone" />
        </span>
      </div>
    );
  return (
    <div className="relative w-64 h-64 flex items-center justify-center">
      <div className="absolute inset-4 rounded-full bg-gradient-to-br from-[#0EA5E9]/20 to-[#14B8A6]/22 blur-2xl" />
      <div className="glass !rounded-[32px] w-60 p-5 relative">
        <div className="flex items-center gap-2 text-[#0D9488] text-[11px] mb-3" style={{ fontWeight: 700 }}>
          <ShieldCheck className="w-4 h-4" weight="BoldDuotone" />
          CNN-LSTM THREAT ENGINE
        </div>
        <p className="text-[#0B1220] text-[44px] leading-none tracking-[-0.03em]" style={{ fontWeight: 800 }}>
          94.7<span className="text-[#0284C7] text-2xl">%</span>
        </p>
        <p className="text-[#5B6B7C] text-[11px] mt-1 mb-3">detection accuracy · AUC-ROC 96.3%</p>
        <div className="flex items-end gap-1.5 h-10">
          {[40, 62, 50, 80, 66, 92, 74, 96].map((h, n) => (
            <motion.span
              key={n}
              initial={{ height: 0 }}
              animate={{ height: `${h}%` }}
              transition={{ delay: n * 0.06 }}
              className="flex-1 rounded-sm bg-gradient-to-t from-[#0284C7] to-[#14B8A6]"
            />
          ))}
        </div>
      </div>
    </div>
  );
}

const PAGES = [
  {
    icon: Fingerprint,
    k: "HARDWARE KEY",
    t: "Your card is your password.",
    d: "A JCOP4 NFC key holds your credentials in a secure chip. Phishing can't copy what never leaves the hardware.",
  },
  {
    icon: Zap,
    k: "TAP TO PAY",
    t: "One tap. Proven twice.",
    d: "Activate Tapat by card tap or 6-digit PIN, pay at any store, and every payment is signed by a Turing MAC in under a second.",
  },
  {
    icon: ShieldCheck,
    k: "SECOND LAYER",
    t: "An AI that watches your back.",
    d: "A CNN-LSTM engine scores every session for phishing and anomalies, so threats are caught before money moves.",
  },
];

export function LandingScreen({ onStart }: { onStart: (m: "in" | "up") => void }) {
  const [p, setP] = useState(0);
  const page = PAGES[p];
  const go = (d: number) => setP((x) => Math.min(2, Math.max(0, x + d)));
  return (
    <div className="h-full flex flex-col px-6 pb-6">
      <div className="flex items-center justify-between pt-2">
        <TapatanLogo size="sm" color="#0B1220" accent="#0D9488" />
        <button
          onClick={() => setP(2)}
          className="px-3 py-1 rounded-full bg-white/80 border border-[#0F172A]/[0.06] text-[#5B6B7C] hover:text-[#0B1220] text-[12.5px] transition"
          style={{ fontWeight: 600 }}
        >
          Skip
        </button>
      </div>

      <motion.div
        className="flex-1 flex items-center justify-center"
        drag="x"
        dragConstraints={{ left: 0, right: 0 }}
        dragElastic={0.2}
        onDragEnd={(_, i) => {
          if (i.offset.x < -50) go(1);
          else if (i.offset.x > 50) go(-1);
        }}
      >
        <motion.div
          key={p}
          initial={{ opacity: 0, x: 40 }}
          animate={{ opacity: 1, x: 0 }}
          transition={{ type: "spring", damping: 24, stiffness: 220 }}
          className="py-2"
        >
          <Art i={p} />
        </motion.div>
      </motion.div>

      <motion.div key={"t" + p} initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} className="min-h-[154px]">
        <p className="font-mono-ui text-[#0284C7] text-[11px] tracking-[.18em] mb-2" style={{ fontWeight: 700 }}>
          {page.k}
        </p>
        <h1 className="text-[#0B1220] text-[30px] leading-[1.08]" style={{ fontWeight: 800, letterSpacing: "-0.03em" }}>
          {page.t}
        </h1>
        <p className="text-[#5B6B7C] text-[13.5px] leading-relaxed mt-3">{page.d}</p>
      </motion.div>

      <div className="flex items-center justify-center gap-1.5 my-4">
        {PAGES.map((_, i) => (
          <button
            key={i}
            aria-label={`Page ${i + 1}`}
            onClick={() => setP(i)}
            className={`h-1.5 rounded-full transition-all ${i === p ? "w-6 bg-[#0D9488]" : "w-1.5 bg-[#CBD5E1]"}`}
          />
        ))}
      </div>

      {p < 2 ? (
        <Btn className="w-full" onClick={() => go(1)}>
          Continue
        </Btn>
      ) : (
        <div className="space-y-2.5">
          <Btn className="w-full" onClick={() => onStart("up")}>
            Get Started
          </Btn>
          <Btn variant="glass" className="w-full" onClick={() => onStart("in")}>
            I already have an account
          </Btn>
        </div>
      )}
    </div>
  );
}
