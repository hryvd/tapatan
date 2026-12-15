import { useEffect, useRef, useState } from "react";
import { motion } from "motion/react";
import {
  RotateCw,
  Layers,
  Zap,
  Snowflake,
  ChevronDown,
  Copy,
  Plus,
  ChevronLeft,
  ChevronRight,
} from "./icons";
import { useApp } from "./store";
import { CardFace, MATERIALS, Code } from "./CardFace";
import { Btn } from "./ui";
import { TapatCard3D } from "./TapatCard3D";

const UID = "04:7A:93:E2:10:88:01";

function Back({ card, token }: { card: any; token: number }) {
  const [cvv, setCvv] = useState(0);
  useEffect(() => {
    if (cvv > 0) {
      const t = setTimeout(() => setCvv(cvv - 1), 1000);
      return () => clearTimeout(t);
    }
  }, [cvv]);
  const m = MATERIALS[card.material] ?? MATERIALS.obsidian;
  const darkText = !!m.darkText;
  const ink = darkText ? "text-[#0B1220]" : "text-white";
  const subInk = darkText ? "text-[#475569]" : "text-white/60";

  if (card.kind === "pass")
    return (
      <div className="w-full aspect-[1.586] rounded-[22px] overflow-hidden bg-white border border-[#0F172A]/[0.06] flex flex-col items-center justify-center p-3 shadow-md">
        <div className={card.format === "qr" ? "h-[110px] w-[110px]" : "h-[70px] w-[200px]"}>
          <Code kind={card.format ?? "qr"} value={card.code ?? ""} />
        </div>
        <p className="font-mono-ui text-[11px] text-[#0B1220] mt-2">{card.code}</p>
        <p className="text-[9px] text-[#64748B]">Show at the scanner</p>
      </div>
    );

  if (card.kind === "bank")
    return (
      <div className={`relative w-full aspect-[1.586] rounded-[22px] overflow-hidden ${ink} shadow-md`} style={{ background: m.bg }}>
        <div className="relative p-4 pt-5 space-y-2.5 font-mono-ui text-[10px]">
          <div>
            <p className={`${subInk} text-[8px]`}>BANK</p>
            <p>{card.bank}</p>
          </div>
          <div>
            <p className={`${subInk} text-[8px]`}>ACCOUNT NO.</p>
            <p>•••• •••• {card.acct?.slice(-4)}</p>
          </div>
          <div className="flex gap-6">
            <div>
              <p className={`${subInk} text-[8px]`}>EXPIRES</p>
              <p>{card.expiry}</p>
            </div>
            <div>
              <p className={`${subInk} text-[8px]`}>CVV</p>
              <p>•••</p>
            </div>
          </div>
          <p className="text-[8px] text-[#BAE6FD]">Secured by JCOP4 · tap flip to hide</p>
        </div>
      </div>
    );

  const cells = Array.from({ length: 49 }, (_, i) => (i * 7 + token * 13 + (i % 5) * token) % 3 === 0);
  return (
    <div className={`relative w-full aspect-[1.586] rounded-[22px] overflow-hidden ${ink} shadow-md`} style={{ background: m.bg }}>
      <div className="relative h-full flex flex-col">
        <div className="h-9 mt-4 bg-black/75" />
        <div className="flex gap-3 px-4 mt-3">
          <div className="flex-1 min-w-0">
            <button
              onClick={() => setCvv(10)}
              className="h-8 w-full rounded-md bg-white/95 text-[#0B1220] font-mono-ui text-[11px] flex items-center justify-between px-2.5"
              style={{ transform: "scaleX(-1)" }}
            >
              <span style={{ transform: "scaleX(-1)" }}>{cvv ? "CVV 428" : "Tap to reveal 10s"}</span>
              <span style={{ transform: "scaleX(-1)" }} className="text-[#0284C7]">
                {cvv ? cvv + "s" : "•••"}
              </span>
            </button>
            <p className={`font-mono-ui text-[8px] ${subInk} mt-2`}>HARDWARE UID</p>
            <p className="font-mono-ui text-[10px]">{UID}</p>
            <p className={`font-mono-ui text-[8px] ${subInk} mt-1.5`}>APPLET AID</p>
            <p className="font-mono-ui text-[10px]">F07461706174616E0101</p>
          </div>
          <div className="w-[74px] flex-shrink-0">
            <div className="grid grid-cols-7 gap-px p-1 bg-white rounded-md">
              {cells.map((c, i) => (
                <span key={i} className={`aspect-square ${c ? "bg-[#0B1220]" : "bg-white"}`} />
              ))}
            </div>
            <p className="font-mono-ui text-[8px] text-center text-[#5EEAD4] mt-1">
              TM•{(0x8f2a + token).toString(16).toUpperCase()}•9000
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}

function XRay() {
  const layer = "absolute inset-0 rounded-[18px] border";
  return (
    <div
      className="relative w-full aspect-[1.586] preserve-3d"
      style={{ transform: "rotateX(58deg) rotateZ(-32deg) scale(.78)", transformStyle: "preserve-3d" }}
    >
      <div
        className={`${layer} border-sky-300/60 bg-gradient-to-br from-white/75 to-sky-200/35 backdrop-blur-[2px] shadow-md`}
        style={{ transform: "translateZ(70px)" }}
      >
        <span className="absolute left-3 top-3 text-[#0B1220] text-[11px]" style={{ fontWeight: 800 }}>
          tap@tan · polycarbonate + hologram
        </span>
      </div>
      <div className={`${layer} border-teal-400/50 bg-teal-500/10`} style={{ transform: "translateZ(0px)" }}>
        <svg viewBox="0 0 100 63" className="w-full h-full p-2">
          {[0, 4, 8, 12].map((o) => (
            <rect key={o} x={4 + o} y={4 + o} width={92 - o * 2} height={55 - o * 2} rx="6" fill="none" stroke="#0EA5E9" strokeWidth=".9" />
          ))}
          <rect x="4" y="4" width="92" height="55" rx="6" fill="none" stroke="#14B8A6" strokeWidth="1.8" strokeDasharray="6 94" pathLength="100">
            <animate attributeName="stroke-dashoffset" from="100" to="0" dur="2s" repeatCount="indefinite" />
          </rect>
        </svg>
      </div>
      <div className={`${layer} border-teal-500/40 bg-[#0B1828]/92 flex items-center justify-center shadow-lg`} style={{ transform: "translateZ(-70px)" }}>
        <div className="w-28 h-20 rounded-md border border-[#2DD4BF] bg-[#14B8A6]/15 p-2 font-mono-ui text-[8px] text-[#5EEAD4] leading-snug">
          <p className="text-white text-[9px]">NXP J3R150 DIE</p>
          TapatMFAApplet
          <br />
          EEPROM ● OK
          <br />
          PIN 5/5 tries
          <br />
          TMAC tape: idle
        </div>
      </div>
    </div>
  );
}

export function CardsScreen() {
  const { cards, user, open, say, armedUntil } = useApp();
  const [idx, setIdx] = useState(0);
  const [flip, setFlip] = useState(false);
  const [xray, setXray] = useState(false);
  const [frozen, setFrozen] = useState<Record<string, boolean>>({});
  const [tilt, setTilt] = useState({ x: 0, y: 0 });
  const [token, setToken] = useState(0);
  const [drawer, setDrawer] = useState(true);
  const [pulse, setPulse] = useState(0);
  const [freezeProgress, setFreezeProgress] = useState(0);
  const freezeRafRef = useRef<number | null>(null);
  const freezeStartRef = useRef<number>(0);
  const freezeConfirmedRef = useRef(false);
  const startX = useRef<number | null>(null);
  const [dir, setDir] = useState(1);
  const card = cards[Math.min(idx, cards.length - 1)];
  const holder = (user?.name ?? "CARDHOLDER").toUpperCase();
  const handle = user?.handle || ("@" + (user?.email.split("@")[0] || (user?.name.split(" ")[0] ?? "maria").toLowerCase()));

  useEffect(() => {
    const t = setInterval(() => setToken((n) => n + 1), 3000);
    return () => clearInterval(t);
  }, []);

  useEffect(() => {
    return () => {
      if (freezeRafRef.current !== null) {
        cancelAnimationFrame(freezeRafRef.current);
      }
    };
  }, []);

  const stopFreezeHold = (fromCancel = false) => {
    if (freezeRafRef.current !== null) {
      cancelAnimationFrame(freezeRafRef.current);
      freezeRafRef.current = null;
    }
    const elapsed = performance.now() - freezeStartRef.current;
    const wasActive = freezeProgress > 0 || freezeStartRef.current > 0;
    setFreezeProgress(0);
    if (!fromCancel && wasActive && !freezeConfirmedRef.current && elapsed < 220) {
      say(frozen[card.id] ? "Press & hold to unfreeze card" : "Press & hold to freeze card");
    }
    freezeStartRef.current = 0;
  };

  const startFreezeHold = () => {
    if (freezeRafRef.current !== null) return;
    freezeConfirmedRef.current = false;
    freezeStartRef.current = performance.now();
    const tick = (now: number) => {
      const pct = Math.min(100, ((now - freezeStartRef.current) / 650) * 100);
      setFreezeProgress(pct);
      if (pct >= 100) {
        freezeRafRef.current = null;
        freezeConfirmedRef.current = true;
        freezeStartRef.current = 0;
        setFreezeProgress(0);
        const nextFrozen = !frozen[card.id];
        setFrozen((prevState) => ({ ...prevState, [card.id]: nextFrozen }));
        say(nextFrozen ? "Card frozen" : "Card unfrozen");
        return;
      }
      freezeRafRef.current = requestAnimationFrame(tick);
    };
    freezeRafRef.current = requestAnimationFrame(tick);
  };
  const [prev, setPrev] = useState(cards.length);
  useEffect(() => {
    if (cards.length > prev) {
      setIdx(cards.length - 1);
      setFlip(false);
      setXray(false);
    }
    setPrev(cards.length);
  }, [cards.length, prev]);
  const go = (d: number) => {
    setDir(d);
    setIdx((i) => (i + d + cards.length) % cards.length);
    setFlip(false);
    setXray(false);
  };

  const onMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const r = e.currentTarget.getBoundingClientRect();
    setTilt({ x: ((e.clientX - r.left) / r.width - 0.5) * 2, y: ((e.clientY - r.top) / r.height - 0.5) * 2 });
  };
  const baseX = 8 - tilt.y * 12;
  const baseY = -12 + tilt.x * 18;

  const dock = [
    { icon: RotateCw, label: "Flip 180°", on: flip, fn: () => { setXray(false); setFlip(!flip); } },
    { icon: Layers, label: "X-Ray", on: xray, fn: () => (card.physical ? (setFlip(false), setXray(!xray)) : say("X-Ray is for the physical JCOP4 card")) },
    { icon: Zap, label: "Sync", on: false, fn: () => { setPulse((n) => n + 1); open({ type: "sync" }); } },
  ];

  return (
    <div className="px-5 pt-2">
      <div className="flex items-center justify-between mb-1">
        <div>
          <p className="text-[#5B6B7C] text-[12px]" style={{ fontWeight: 600 }}>{card.tag}</p>
          <h1 className="text-[#0B1220] text-[22px] leading-tight" style={{ fontWeight: 800 }}>
            {card.name}
          </h1>
        </div>
        <div className="flex gap-1.5">
          <button aria-label="Add card" onClick={() => open({ type: "create" })} className="w-9 h-9 rounded-full btn-liquid flex items-center justify-center text-white">
            <Plus className="w-4 h-4" weight="Linear" />
          </button>
          <button aria-label="Previous card" onClick={() => go(-1)} className="w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0B1220]">
            <ChevronLeft className="w-4 h-4" weight="Linear" />
          </button>
          <button aria-label="Next card" onClick={() => go(1)} className="w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0B1220]">
            <ChevronRight className="w-4 h-4" weight="Linear" />
          </button>
        </div>
      </div>

      {/* 3D stage */}
      <div
        className="relative h-[278px] touch-pan-y select-none"
        style={{ perspective: 1200 }}
        onPointerMove={onMove}
        onPointerLeave={() => setTilt({ x: 0, y: 0 })}
        onPointerDown={(e) => {
          startX.current = e.clientX;
        }}
        onPointerUp={(e) => {
          if (startX.current !== null) {
            const d = e.clientX - startX.current;
            if (Math.abs(d) > 50) go(d < 0 ? 1 : -1);
          }
          startX.current = null;
        }}
        onDoubleClick={() => {
          setXray(false);
          setFlip(!flip);
        }}
      >
        {/* fan deck behind */}
        {[2, 1].map((o) => {
          const c = cards[(idx + o) % cards.length];
          if (cards.length <= o) return null;
          return (
            <div
              key={c.id + o}
              className="absolute left-1/2 top-[34px] w-[290px] pointer-events-none"
              style={{
                transform: `translateX(calc(-50% + ${o * 18}px)) translateY(${-o * 14}px) scale(${1 - o * 0.06})`,
                opacity: 0.78 - o * 0.22,
              }}
            >
              <CardFace card={c} holder={holder} />
            </div>
          );
        })}
        <motion.div
          key={card.id}
          initial={{ x: dir * 140, opacity: 0 }}
          animate={{ x: 0, opacity: 1, rotateX: xray ? 0 : baseX, rotateY: xray ? 0 : baseY + (flip ? 180 : 0), z: 24 }}
          transition={{ type: "spring", stiffness: 140, damping: 16 }}
          className="absolute left-1/2 top-[44px] w-[290px] -ml-[145px] preserve-3d"
          style={{ transformStyle: "preserve-3d" }}
        >
          {xray ? (
            <XRay />
          ) : (
            <>
              <div className="bf-hidden">
                {card.physical ? (
                  <TapatCard3D
                    handle={handle}
                    litPads={armedUntil ? 6 : 3}
                    nfcActive={!!armedUntil}
                    armed={!!armedUntil}
                    cardNumber={card.num}
                    holder={holder}
                    interactive={false}
                    externalTilt={tilt}
                    frozen={frozen[card.id]}
                  />
                ) : (
                  <CardFace card={card} holder={holder} tilt={tilt} frozen={frozen[card.id]} />
                )}
              </div>
              <div className="absolute inset-0 bf-hidden" style={{ transform: "rotateY(180deg)" }}>
                <Back card={card} token={token} />
              </div>
            </>
          )}
        </motion.div>
        {pulse > 0 && (
          <span
            key={pulse}
            className="absolute left-1/2 top-[110px] -ml-24 w-48 h-48 rounded-full border-2 border-[#0EA5E9] pointer-events-none"
            style={{ animation: "ring 1.4s ease-out forwards" }}
          />
        )}
      </div>

      <div className="flex justify-center gap-1.5 -mt-1 mb-3">
        {cards.map((c, i) => (
          <button
            key={c.id}
            aria-label={c.name}
            onClick={() => {
              setIdx(i);
              setFlip(false);
              setXray(false);
            }}
            className={`h-1.5 rounded-full transition-all ${i === idx ? "w-5 bg-[#0D9488]" : "w-1.5 bg-[#CBD5E1]"}`}
          />
        ))}
      </div>

      {/* control dock */}
      <div className="glass !rounded-[26px] grid grid-cols-4 gap-1 p-1.5 mb-4">
        {dock.map(({ icon: Icon, label, on, fn }) => (
          <motion.button
            key={label}
            whileTap={{ scale: 0.92 }}
            onClick={fn}
            className={`py-2.5 rounded-[20px] flex flex-col items-center gap-1 text-[10.5px] transition ${
              on ? "bg-[#CCFBF1] text-[#0F766E]" : "text-[#475569] hover:text-[#0B1220]"
            }`}
            style={{ fontWeight: 700 }}
          >
            <Icon className="w-[18px] h-[18px]" weight={on ? "Bold" : "Linear"} />
            {label}
          </motion.button>
        ))}
        <motion.button
          type="button"
          whileTap={{ scale: 0.94 }}
          onPointerDown={startFreezeHold}
          onPointerUp={() => stopFreezeHold(false)}
          onPointerLeave={() => stopFreezeHold(true)}
          onPointerCancel={() => stopFreezeHold(true)}
          onKeyDown={(e) => {
            if ((e.key === " " || e.key === "Enter") && !e.repeat) {
              e.preventDefault();
              startFreezeHold();
            }
          }}
          onKeyUp={(e) => {
            if (e.key === " " || e.key === "Enter") {
              e.preventDefault();
              stopFreezeHold(false);
            }
          }}
          className={`relative overflow-hidden py-2.5 rounded-[20px] flex flex-col items-center gap-1 text-[10.5px] select-none touch-none transition ${
            frozen[card.id] ? "bg-[#CCFBF1] text-[#0F766E]" : "text-[#475569] hover:text-[#0B1220]"
          }`}
          style={{ fontWeight: 700 }}
        >
          <span
            aria-hidden="true"
            className="absolute inset-y-0 left-0 bg-[#0EA5E9]/18 pointer-events-none"
            style={{ width: `${freezeProgress}%` }}
          />
          <Snowflake className="relative z-10 w-[18px] h-[18px]" weight={frozen[card.id] ? "Bold" : "Linear"} />
          <span className="relative z-10">{frozen[card.id] ? "Hold · Unfreeze" : "Hold · Freeze"}</span>
        </motion.button>
      </div>

      {/* telemetry */}
      {card.physical ? (
        <div className="glass mb-4 overflow-hidden">
          <button onClick={() => setDrawer(!drawer)} className="w-full flex items-center justify-between px-4 py-3.5">
            <span className="flex items-center gap-2 text-[#0B1220] text-[14px]" style={{ fontWeight: 700 }}>
              <span className="w-2 h-2 rounded-full bg-[#14B8A6] animate-pulse" />
              Card status
            </span>
            <ChevronDown className={`w-4 h-4 text-[#64748B] transition ${drawer ? "rotate-180" : ""}`} weight="Linear" />
          </button>
          {drawer && (
            <div className="px-4 pb-4 space-y-3 text-[12px]">
              <Row
                k="Card ID"
                v={
                  <span className="flex items-center gap-1.5 font-mono-ui text-[#0B1220]" style={{ fontWeight: 600 }}>
                    {UID}
                    <button
                      aria-label="Copy UID"
                      onClick={() => {
                        navigator.clipboard?.writeText(UID);
                        say("UID copied");
                      }}
                    >
                      <Copy className="w-3.5 h-3.5 text-[#0284C7]" weight="Linear" />
                    </button>
                  </span>
                }
              />
              <Row
                k="PIN attempts left"
                v={
                  <span className="flex items-center gap-1.5">
                    <span className="flex gap-1">
                      {[0, 1, 2, 3, 4].map((i) => (
                        <span key={i} className="w-4 h-2 rounded-full bg-[#14B8A6]" />
                      ))}
                    </span>
                    <span className="text-[#0B1220] font-mono-ui" style={{ fontWeight: 700 }}>
                      5/5
                    </span>
                  </span>
                }
              />
            </div>
          )}
        </div>
      ) : (
        <div className="glass mb-4 p-4 space-y-3 text-[12px]">
          <Row
            k="Type"
            v={
              <span className="text-[#0B1220]" style={{ fontWeight: 600 }}>
                {card.kind === "pass" ? (card.format === "qr" ? "QR pass" : "Barcode pass") : card.kind === "bank" ? "Bank / ATM account" : card.network}
              </span>
            }
          />
          {card.kind === "bank" && <Row k="Account" v={<span className="font-mono-ui text-[#0B1220]">•••• {card.acct?.slice(-4)}</span>} />}
          {card.kind === "virtual" && <Row k="Spending limit" v={<span className="text-[#0B1220]" style={{ fontWeight: 600 }}>₱{card.limit.toLocaleString()}</span>} />}
          <Row
            k="Status"
            v={
              <span className={frozen[card.id] ? "text-[#0284C7]" : "text-[#0D9488]"} style={{ fontWeight: 700 }}>
                {frozen[card.id] ? "Frozen" : "Active"}
              </span>
            }
          />
        </div>
      )}

      <Btn className="w-full mb-2" onClick={() => open({ type: "create" })}>
        <Plus className="w-4 h-4" weight="Linear" />
        Add Card or Pass
      </Btn>
    </div>
  );
}
const Row = ({ k, v }: { k: string; v: React.ReactNode }) => (
  <div className="flex items-center justify-between gap-3">
    <span className="text-[#64748B]">{k}</span>
    {v}
  </div>
);
