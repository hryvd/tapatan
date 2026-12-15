import type { ReactElement } from "react";
import { Nfc, Lock } from "./icons";
import { CardT } from "./store";
import { TapatanLogo } from "./TapatanBrand";

export const MATERIALS: Record<string, { label: string; bg: string; accent: string; darkText?: boolean }> = {
  obsidian: {
    label: "Obsidian",
    bg: "radial-gradient(125% 110% at 15% 5%, #1A273B 0%, #0B111C 52%, #05080E 100%)",
    accent: "#2DD4BF",
  },
  cyber: {
    label: "Ocean Blue",
    bg: "linear-gradient(135deg, #0369A1 0%, #0891B2 52%, #0D9488 100%)",
    accent: "#BAE6FD",
  },
  chrome: {
    label: "Holo Silver",
    bg: "linear-gradient(135deg, #F8FAFC 0%, #CBD5E1 48%, #E2E8F0 100%)",
    accent: "#0284C7",
    darkText: true,
  },
  emerald: {
    label: "Teal Mint",
    bg: "linear-gradient(135deg, #0F766E 0%, #0D9488 52%, #14B8A6 100%)",
    accent: "#CCFBF1",
  },
  indigo: {
    label: "Cobalt Sky",
    bg: "linear-gradient(135deg, #1E3A8A 0%, #0284C7 60%, #0EA5E9 100%)",
    accent: "#7DD3FC",
  },
  amber: {
    label: "Deep Slate",
    bg: "linear-gradient(135deg, #0F172A 0%, #155E75 55%, #0D9488 100%)",
    accent: "#5EEAD4",
  },
};

export function Chip({ className = "" }: { className?: string }) {
  return (
    <div
      className={`w-11 h-8 rounded-[7px] relative overflow-hidden ${className}`}
      style={{
        background: "linear-gradient(135deg,#fde68a,#d4a63a 45%,#f5d77a)",
        boxShadow: "inset 0 0 0 .5px rgba(0,0,0,.4)",
      }}
    >
      <span className="absolute inset-y-0 left-1/3 w-px bg-black/25" />
      <span className="absolute inset-y-0 left-2/3 w-px bg-black/25" />
      <span className="absolute inset-x-0 top-1/2 h-px bg-black/25" />
    </div>
  );
}

export function Code({ kind, value, dark }: { kind: "qr" | "barcode"; value: string; dark?: boolean }) {
  let h = 2166136261;
  for (const ch of value || "x") h = Math.imul(h ^ ch.charCodeAt(0), 16777619);
  const rnd = (i: number) => {
    const x = Math.sin(h + i * 12.9898) * 43758.5453;
    return x - Math.floor(x);
  };
  if (kind === "barcode")
    return (
      <svg viewBox="0 0 120 40" preserveAspectRatio="none" className="w-full h-full">
        {(() => {
          let x = 2;
          const out: ReactElement[] = [];
          for (let i = 0; i < 48 && x < 118; i++) {
            const w = 1 + Math.floor(rnd(i) * 3);
            if (i % 2 === 0) out.push(<rect key={i} x={x} y="0" width={w} height="40" fill={dark ? "#fff" : "#0f172a"} />);
            x += w + 0.4;
          }
          return out;
        })()}
      </svg>
    );
  const n = 21;
  const fin = (x: number, y: number) => (x < 7 && y < 7) || (x > 13 && y < 7) || (x < 7 && y > 13);
  const ring = (x: number, y: number) => {
    const f = (a: number, b: number) => {
      const dx = Math.min(a, 6 - a);
      const dy = Math.min(b, 6 - b);
      const m = Math.min(dx, dy);
      return m === 0 || m >= 2;
    };
    const lx = x % 14 > 6 && x > 13 ? x - 14 : x;
    const ly = y > 13 ? y - 14 : y;
    return f(lx, ly);
  };
  return (
    <svg viewBox={`0 0 ${n} ${n}`} className="w-full h-full">
      {Array.from({ length: n * n }, (_, i) => {
        const x = i % n;
        const y = Math.floor(i / n);
        const on = fin(x, y) ? ring(x, y) : rnd(i) > 0.52;
        return on ? <rect key={i} x={x} y={y} width="1.02" height="1.02" fill={dark ? "#fff" : "#0f172a"} /> : null;
      })}
    </svg>
  );
}

export function PassFace({ card }: { card: CardT }) {
  const m = MATERIALS[card.material] ?? MATERIALS.cyber;
  return (
    <div
      className="relative w-full aspect-[1.586] rounded-[22px] overflow-hidden text-white flex shadow-[0_14px_30px_-14px_rgba(12,42,64,0.3)]"
      style={{ background: m.bg }}
    >
      <div className="relative flex-1 p-4 flex flex-col justify-between min-w-0">
        <div>
          <p className="font-mono-ui text-[8.5px] tracking-widest opacity-75">
            {card.format === "qr" ? "QR PASS" : "BARCODE PASS"}
          </p>
          <p className="text-[17px] leading-tight mt-1 truncate" style={{ fontWeight: 800 }}>
            {card.name}
          </p>
        </div>
        <div>
          <p className="font-mono-ui text-[8px] opacity-65">CODE</p>
          <p className="font-mono-ui text-[11px] truncate">{card.code}</p>
        </div>
      </div>
      <div
        className={`relative my-3 mr-3 rounded-[14px] bg-white p-2 flex items-center justify-center ${
          card.format === "qr" ? "w-[86px] h-[86px] self-center" : "w-[96px] self-center h-[60px]"
        }`}
      >
        <Code kind={card.format ?? "qr"} value={card.code ?? ""} />
      </div>
      <span className="absolute left-[calc(100%-110px)] -top-2 w-4 h-4 rounded-full bg-[#F2F7F9]" />
      <span className="absolute left-[calc(100%-110px)] -bottom-2 w-4 h-4 rounded-full bg-[#F2F7F9]" />
    </div>
  );
}

export function CardFace({
  card,
  holder,
  tilt = { x: 0, y: 0 },
  frozen,
  small,
}: {
  card: CardT;
  holder: string;
  tilt?: { x: number; y: number };
  frozen?: boolean;
  small?: boolean;
}) {
  if (card.kind === "pass") return <PassFace card={card} />;
  const m = MATERIALS[card.material] ?? MATERIALS.obsidian;
  const dark = !!m.darkText;
  const txt = dark ? "text-[#0B1220]" : "text-white";
  const sheenX = 50 + tilt.x * 38;
  const sheenY = 50 + tilt.y * 38;

  return (
    <div
      className="relative w-full aspect-[1.586] rounded-[22px] preserve-3d shadow-[0_18px_36px_-14px_rgba(12,42,64,0.34)]"
      style={{ background: m.bg }}
    >
      <div className="absolute inset-0 rounded-[22px] overflow-hidden pointer-events-none">
        <div
          className="absolute inset-0"
          style={{
            background: `radial-gradient(circle at ${sheenX}% ${sheenY}%, rgba(255,255,255,0.22), transparent 60%)`,
          }}
        />
      </div>
      <div className={`relative h-full p-4 flex flex-col justify-between ${txt}`}>
        <div className="flex items-start justify-between" style={{ transform: "translateZ(12px)" }}>
          <div>
            <TapatanLogo
              size="xs"
              color={dark ? "#0B1220" : "#FFFFFF"}
              accent={m.accent}
            />
            <p className="font-mono-ui text-[8.5px] opacity-75 mt-1 tracking-wider">
              {card.physical ? "JCOP4 J3R150" : card.kind === "bank" ? (card.bank ?? "BANK").toUpperCase() : "VIRTUAL"}
            </p>
          </div>
          <Nfc className="w-5 h-5 opacity-85" weight="Bold" />
        </div>
        <div style={{ transform: "translateZ(18px)" }}>
          <Chip className="mb-2.5" />
          <p className="font-mono-ui text-[13.5px] tracking-[.12em]">{card.num}</p>
        </div>
        <div className="flex items-end justify-between" style={{ transform: "translateZ(10px)" }}>
          <p className="text-[10.5px] tracking-wider truncate max-w-[150px]" style={{ fontWeight: 600 }}>
            {holder}
          </p>
          {card.physical ? (
            <span className="font-mono-ui text-[8.5px] px-2 py-0.5 rounded-full bg-teal-400/20 text-teal-200">
              ENROLLED · TPT4
            </span>
          ) : (
            <span className="text-[10px] opacity-85" style={{ fontWeight: 700 }}>
              {card.network.split(" ")[0].toUpperCase()}
            </span>
          )}
        </div>
      </div>
      {frozen && (
        <div
          className="absolute inset-0 rounded-[22px] overflow-hidden flex items-center justify-center bg-sky-100/40 backdrop-blur-[5px]"
          style={{
            backgroundImage: "linear-gradient(135deg,rgba(255,255,255,.55),rgba(186,230,253,.2) 40%,rgba(255,255,255,.45))",
          }}
        >
          <span className="w-12 h-12 rounded-full bg-white/85 flex items-center justify-center shadow-sm">
            <Lock className="w-5 h-5 text-[#0284C7]" weight="BoldDuotone" />
          </span>
        </div>
      )}
    </div>
  );
}
