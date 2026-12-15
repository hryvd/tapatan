import { useState } from "react";
import { motion } from "motion/react";
import { Lock } from "./icons";
import { TapatanLogo } from "./TapatanBrand";

export type TapatCard3DProps = {
  handle?: string;
  /** Number of gold EMV contact pads currently forged onto the chip (0 to 6). */
  forgedPads?: number;
  /** Number of EMV chip pads currently lit in teal (0 to 6). */
  litPads?: number;
  /** Error pulse on the 6-pad chip (wrong PIN). */
  chipError?: boolean;
  /** Activates teal glow & wave animation on the top-right NFC + tap@tan mark. */
  nfcActive?: boolean;
  /** Shows armed/live state styling (lifted rim, subtle teal specular). */
  armed?: boolean;
  /** Optional status pill (e.g. "ARMED · 4:58" or "JCOP4 · EAL4+"). */
  badge?: string;
  /** Optional bottom card number / holder meta (hidden on minimalist lock page). */
  cardNumber?: string;
  holder?: string;
  /** Enables interactive pointer/touch 3D tilt. */
  interactive?: boolean;
  /** Gentle ambient floating tilt. */
  floating?: boolean;
  /** Optional 3D studio camera angle & zoom for card-building stages. */
  cameraPose?: {
    rotateX: number;
    rotateY: number;
    rotateZ?: number;
    scale?: number;
    x?: number;
    y?: number;
  };
  /** Shared layoutId for seamless Lock Page <-> Home Wallet transitions. */
  layoutId?: string;
  /** Compact mode for smaller surfaces (e.g., PIN sheet or onboarding). */
  compact?: boolean;
  /** Frozen overlay state (Cards studio). */
  frozen?: boolean;
  /** Optional external tilt override (-1..1). */
  externalTilt?: { x: number; y: number };
  onClick?: () => void;
  className?: string;
};

/**
 * The centralized 3D Obsidian JCOP4 Hardware Card — the hero artifact of tap@tan.
 * Mirrors the exact storyboard face (`@handle`, 2x3 interactive 6-pad EMV chip,
 * top-right NFC waves + mini `tap@tan` key-logo) with true CSS 3D depth, pointer tilt,
 * specular metallic sheen, and teal/blue armed & PIN-reactive telemetry.
 */
export function TapatCard3D({
  handle = "@maria",
  forgedPads = 6,
  litPads = 0,
  chipError = false,
  nfcActive = false,
  armed = false,
  badge,
  cardNumber,
  holder,
  interactive = true,
  floating = false,
  cameraPose,
  layoutId,
  compact = false,
  frozen = false,
  externalTilt,
  onClick,
  className = "",
}: TapatCard3DProps) {
  const [pointer, setPointer] = useState({ x: 0, y: 0, active: false });

  const camYaw = cameraPose && !pointer.active && !externalTilt ? -cameraPose.rotateY / 35 : 0;
  const camPitch = cameraPose && !pointer.active && !externalTilt ? cameraPose.rotateX / 35 : 0;
  const tiltX = externalTilt ? externalTilt.x : pointer.active ? pointer.x : camYaw;
  const tiltY = externalTilt ? externalTilt.y : pointer.active ? pointer.y : camPitch;

  const handleMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!interactive) return;
    const rect = e.currentTarget.getBoundingClientRect();
    const nx = ((e.clientX - rect.left) / rect.width - 0.5) * 2;
    const ny = ((e.clientY - rect.top) / rect.height - 0.5) * 2;
    setPointer({ x: nx, y: ny, active: true });
  };

  const rotX = -tiltY * 12;
  const rotY = tiltX * 15;
  const sheenX = 50 + tiltX * 42;
  const sheenY = 50 + tiltY * 42;

  const pads = [0, 1, 2, 3, 4, 5];

  return (
    <motion.div
      layoutId={layoutId}
      style={{ perspective: 1100 }}
      className={`relative select-none ${onClick ? "cursor-pointer" : ""} ${className}`}
      onPointerMove={handleMove}
      onPointerLeave={() => setPointer({ x: 0, y: 0, active: false })}
      onClick={onClick}
    >
      <motion.div
        animate={
          chipError
            ? { x: [0, -8, 8, -6, 6, 0], rotateX: 0, rotateY: 0, rotateZ: 0, scale: 1, y: 0 }
            : cameraPose
            ? {
                rotateX: cameraPose.rotateX,
                rotateY: cameraPose.rotateY,
                rotateZ: cameraPose.rotateZ ?? 0,
                scale: cameraPose.scale ?? 1,
                x: cameraPose.x ?? 0,
                y: cameraPose.y ?? 0,
              }
            : pointer.active || externalTilt
            ? { rotateX: rotX, rotateY: rotY, rotateZ: 0, scale: 1, x: 0, y: 0 }
            : floating
            ? { rotateY: [-10, 10], rotateX: [5, -5], rotateZ: 0, scale: 1, x: 0, y: 0 }
            : { rotateX: armed ? -4 : 0, rotateY: 0, rotateZ: 0, scale: 1, x: 0, y: 0 }
        }
        transition={
          chipError
            ? { duration: 0.42 }
            : cameraPose
            ? { type: "spring", stiffness: 170, damping: 22 }
            : pointer.active || externalTilt
            ? { type: "spring", stiffness: 180, damping: 22, mass: 0.8 }
            : floating
            ? {
                rotateY: { duration: 4.8, repeat: Infinity, repeatType: "mirror", ease: "easeInOut" },
                rotateX: { duration: 6.4, repeat: Infinity, repeatType: "mirror", ease: "easeInOut" },
                y: { duration: 0.3 },
              }
            : { type: "spring", stiffness: 180, damping: 24 }
        }
        style={{
          transformStyle: "preserve-3d",
          willChange: "transform",
          background:
            "radial-gradient(125% 110% at 15% 5%, #1A273B 0%, #0B111C 48%, #05080E 100%)",
          boxShadow: armed
            ? "0 26px 48px -14px rgba(13, 148, 136, 0.34), 0 12px 24px -8px rgba(7, 15, 28, 0.46), inset 0 1px 0 rgba(255, 255, 255, 0.22), inset 0 -1px 0 rgba(14, 165, 233, 0.20)"
            : "0 22px 42px -16px rgba(9, 20, 36, 0.44), 0 6px 14px -6px rgba(9, 20, 36, 0.28), inset 0 1px 0 rgba(255, 255, 255, 0.16), inset 0 -1px 0 rgba(255, 255, 255, 0.06)",
        }}
        className={`relative w-full aspect-[1.586] ${
          compact ? "rounded-[20px]" : "rounded-[26px]"
        } preserve-3d ring-1 ${
          armed ? "ring-[#5EEAD4]/25" : "ring-white/12"
        }`}
      >
        {/* Inner clipped background & sheen layers so preserve-3d is not flattened */}
        <div className="absolute inset-0 rounded-[inherit] overflow-hidden pointer-events-none">
          {/* Specular holographic light sweep following 3D tilt */}
          <div
            className="absolute inset-0 transition-opacity duration-300"
            style={{
              background: `radial-gradient(circle at ${sheenX}% ${sheenY}%, ${
                armed || nfcActive ? "rgba(45, 212, 191, 0.22)" : "rgba(186, 230, 253, 0.14)"
              }, transparent 58%)`,
            }}
          />

          {/* Subtle diagonal brushed anodized sheen */}
          <div
            className="absolute inset-0 opacity-35"
            style={{
              backgroundImage:
                "linear-gradient(125deg, transparent 20%, rgba(255,255,255,0.06) 46%, rgba(56,189,248,0.06) 52%, transparent 72%)",
            }}
          />

          {/* Subtle geometric NFC antenna trace watermark */}
          <div
            className={`absolute rounded-full border border-sky-300/[0.06] ${
              compact ? "w-28 h-28 -right-5 -bottom-7" : "w-44 h-44 -right-8 -bottom-10"
            }`}
          />
          <div
            className={`absolute rounded-full border border-teal-300/[0.07] ${
              compact ? "w-20 h-20 -right-1 -bottom-3" : "w-32 h-32 -right-2 -bottom-4"
            }`}
          />

          {/* Subtle curved glass top-bevel highlight wrapping smoothly around rounded corners */}
          <div
            className="absolute inset-0 rounded-[inherit]"
            style={{
              background:
                "linear-gradient(180deg, rgba(255,255,255,0.10) 0%, rgba(255,255,255,0.025) 12%, transparent 28%)",
            }}
          />

          {/* Whisper-thin 1px specular rim inset cleanly from both corners */}
          <motion.div
            animate={{ opacity: armed || nfcActive ? 0.95 : 0.45 }}
            transition={{ duration: 0.3 }}
            className={`absolute inset-x-8 top-0 h-px bg-gradient-to-r ${
              armed || nfcActive
                ? "from-transparent via-[#5EEAD4]/65 to-transparent"
                : "from-transparent via-white/35 to-transparent"
            }`}
          />
        </div>

        {/* Card Interior Content */}
        <div
          className={`relative h-full flex flex-col justify-between ${compact ? "p-4" : "p-5"} text-white`}
          style={{ transform: "translateZ(10px)" }}
        >
          {/* Top Row: @handle on left, NFC waves + mini tap@tan logo on right */}
          <div className="flex items-start justify-between gap-2">
            <div className="min-w-0">
              <p
                className={`${compact ? "text-[14px]" : "text-[17px]"} text-white tracking-[-0.02em] leading-none truncate`}
                style={{ fontWeight: 700 }}
              >
                {handle}
              </p>
              {badge && (
                <span
                  className={`inline-flex items-center gap-1.5 mt-1.5 px-2.5 py-0.5 rounded-full font-mono-ui text-[8.5px] tracking-wider ${
                    armed
                      ? "bg-[#14B8A6]/25 text-[#5EEAD4]"
                      : "bg-white/10 text-sky-200/85"
                  }`}
                >
                  {armed && <span className="w-1.5 h-1.5 rounded-full bg-[#2DD4BF] animate-pulse" />}
                  {badge}
                </span>
              )}
            </div>

            <div className="flex-shrink-0 pt-0.5">
              <TapatanLogo
                size="xs"
                color="#FFFFFF"
                withWaves
                wavesActive={nfcActive || armed}
              />
            </div>
          </div>

          {/* Middle Row: Classic 6-contact metallic gold EMV smart-card chip that lights up teal per PIN digit */}
          <div className="flex items-center justify-between my-auto" style={{ transform: "translateZ(16px)" }}>
            <div
              className={`grid grid-cols-3 grid-rows-2 gap-[2px] bg-[#1E1A10] p-[2px] overflow-hidden ${
                compact ? "w-[50px] h-[36px] rounded-[7px]" : "w-[62px] h-[44px] rounded-[8px]"
              }`}
              style={{
                boxShadow:
                  litPads > 0
                    ? "inset 0 0 0 0.5px rgba(45, 212, 191, 0.45), 0 4px 12px rgba(20, 184, 166, 0.28)"
                    : forgedPads > 0
                    ? "inset 0 0 0 0.5px rgba(255, 255, 255, 0.18), 0 4px 10px rgba(0, 0, 0, 0.35)"
                    : "inset 0 0 0 0.5px rgba(56, 189, 248, 0.25), 0 4px 10px rgba(0, 0, 0, 0.35)",
              }}
              aria-label={`Hardware chip: ${forgedPads} gold pads forged, ${litPads} active`}
            >
              {pads.map((padIdx) => {
                const isForged = padIdx < forgedPads;
                const isLit = isForged && padIdx < litPads;
                const cornerCls = compact
                  ? padIdx === 0
                    ? "rounded-tl-[5px]"
                    : padIdx === 2
                    ? "rounded-tr-[5px]"
                    : padIdx === 3
                    ? "rounded-bl-[5px]"
                    : padIdx === 5
                    ? "rounded-br-[5px]"
                    : ""
                  : padIdx === 0
                  ? "rounded-tl-[6px]"
                  : padIdx === 2
                  ? "rounded-tr-[6px]"
                  : padIdx === 3
                  ? "rounded-bl-[6px]"
                  : padIdx === 5
                  ? "rounded-br-[6px]"
                  : "";
                return (
                  <div
                    key={padIdx}
                    className={`relative overflow-hidden ${cornerCls}`}
                    style={{
                      background: "linear-gradient(135deg, #0D1522 0%, #070B12 100%)",
                      boxShadow: "inset 0 1px 2px rgba(0, 0, 0, 0.65)",
                    }}
                  >
                    <span className="absolute inset-[4px] rounded-[2px] border border-sky-300/12 pointer-events-none" />
                    <motion.div
                      initial={false}
                      animate={{ opacity: isForged ? 1 : 0, scale: isForged ? 1 : 0.65 }}
                      transition={{ type: "spring", stiffness: 360, damping: 22 }}
                      className={`absolute inset-0 ${cornerCls}`}
                      style={{
                        background: "linear-gradient(135deg, #FDE68A 0%, #D4A63A 50%, #F5D77A 100%)",
                        boxShadow: "inset 0 0.5px 0 rgba(255, 255, 255, 0.55)",
                      }}
                    />
                    <motion.div
                      initial={false}
                      animate={{ opacity: chipError || isLit ? 1 : 0 }}
                      transition={{ duration: 0.2 }}
                      className={`absolute inset-0 ${cornerCls}`}
                      style={{
                        background: chipError
                          ? "#F87171"
                          : "linear-gradient(135deg, #5EEAD4 0%, #14B8A6 55%, #0D9488 100%)",
                        boxShadow: isLit ? "inset 0 0.5px 0 rgba(255, 255, 255, 0.5)" : undefined,
                      }}
                    />
                  </div>
                );
              })}
            </div>

            {/* Subtle chip telemetry on armed state */}
            {armed && !compact && (
              <motion.div
                initial={{ opacity: 0, x: 8 }}
                animate={{ opacity: 1, x: 0 }}
                className="text-right"
              >
                <p className="font-mono-ui text-[8.5px] tracking-[0.14em] text-[#5EEAD4]">READY TO TAP</p>
                <p className="font-mono-ui text-[9.5px] text-white/60 mt-0.5">ISO 14443-4</p>
              </motion.div>
            )}
          </div>

          {/* Bottom Row: Minimalist optional card number / holder */}
          {(cardNumber || holder) ? (
            <div className="flex items-end justify-between gap-2 pt-1">
              <div className="min-w-0">
                {cardNumber && (
                  <p className={`font-mono-ui ${compact ? "text-[10.5px]" : "text-[12px]"} tracking-[0.14em] text-white/75`}>
                    {cardNumber}
                  </p>
                )}
                {holder && (
                  <p className="text-[9.5px] tracking-[0.08em] text-white/50 truncate mt-0.5" style={{ fontWeight: 600 }}>
                    {holder}
                  </p>
                )}
              </div>
              <span className="font-mono-ui text-[8px] tracking-widest text-sky-300/65 flex-shrink-0">
                JCOP4
              </span>
            </div>
          ) : (
            <div className="h-2" />
          )}
        </div>

        {/* Frozen Frost Overlay */}
        {frozen && (
          <div
            className="absolute inset-0 rounded-[inherit] overflow-hidden flex items-center justify-center bg-sky-200/35 backdrop-blur-[5px]"
            style={{
              backgroundImage:
                "linear-gradient(135deg, rgba(255,255,255,0.45), rgba(186,230,253,0.18) 45%, rgba(255,255,255,0.4))",
            }}
          >
            <span className="w-12 h-12 rounded-full bg-white/85 text-sky-700 flex items-center justify-center shadow-sm">
              <Lock className="w-5 h-5" weight="BoldDuotone" />
            </span>
          </div>
        )}
      </motion.div>
    </motion.div>
  );
}
