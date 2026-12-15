import { useEffect, useState } from "react";
import { motion, AnimatePresence } from "motion/react";

/**
 * The iconic `@`-key glyph from the tap@tan brand storyboard:
 * An `@` ring bow seamlessly continuing into a twin-shaft notched cryptographic key blade.
 */
export function TapatanKeyGlyph({
  className = "w-8 h-12",
  color = "currentColor",
  toothHighlight,
}: {
  className?: string;
  color?: string;
  toothHighlight?: string;
}) {
  const toothColor = toothHighlight ?? color;
  return (
    <svg viewBox="-2 -2 58 92" overflow="visible" fill="none" className={className} aria-hidden="true">
      {/* Outer @ C-ring curving cleanly down into left shaft */}
      <path
        d="M27 5C14.85 5 5 14.85 5 27C5 37.8 12.8 46.75 23.1 48.62V57H29.1V45.4C29.1 43.7 27.9 42.3 26.2 42.08C17.4 40.96 11.4 34.48 11.4 27C11.4 18.38 18.38 11.4 27 11.4C35.62 11.4 42.6 18.38 42.6 27C42.6 32.3 40.25 36.2 37.55 36.2C36.05 36.2 35.3 35.1 35.3 32.9V18.2H29.4V20.5C27.8 18.65 25.4 17.6 22.65 17.6C17.2 17.6 13.4 21.8 13.4 27.3C13.4 32.8 17.2 37 22.65 37C25.5 37 27.9 35.85 29.55 33.9C30.45 38.8 33.5 41.8 37.8 41.8C44.55 41.8 49 35.6 49 27C49 14.85 39.15 5 27 5ZM23.9 31.35C21.25 31.35 19.3 29.55 19.3 27.3C19.3 25.05 21.25 23.25 23.9 23.25C26.55 23.25 28.5 25.05 28.5 27.3C28.5 29.55 26.55 31.35 23.9 31.35Z"
        fill={color}
      />
      {/* Right twin stem descending from the @ tail */}
      <rect x="31.5" y="45.5" width="6" height="11.5" rx="0.6" fill={color} />
      {/* Key blade bitting teeth — 3 asymmetric split rows matching the SVG storyboard */}
      <rect x="16.5" y="60.5" width="12.6" height="6.2" rx="0.8" fill={toothColor} />
      <rect x="31.5" y="60.5" width="14.5" height="6.2" rx="0.8" fill={toothColor} />

      <rect x="12" y="69.5" width="17.1" height="6.2" rx="0.8" fill={toothColor} />
      <rect x="31.5" y="69.5" width="10.2" height="6.2" rx="0.8" fill={toothColor} />

      <rect x="19" y="78.5" width="10.1" height="6.2" rx="0.8" fill={toothColor} />
      <rect x="31.5" y="78.5" width="12.2" height="6.2" rx="0.8" fill={toothColor} />
    </svg>
  );
}

/**
 * Full staggered `tap@tan` lockup, optionally paired with animated NFC waves (for the 3D card).
 */
export function TapatanLogo({
  size = "md",
  color = "#0B1220",
  accent,
  withWaves = false,
  wavesActive = false,
  className = "",
}: {
  size?: "xs" | "sm" | "md" | "lg";
  color?: string;
  accent?: string;
  withWaves?: boolean;
  wavesActive?: boolean;
  className?: string;
}) {
  const cfg = {
    xs: { text: "text-[11px]", key: "w-[13px] h-[21px]", tanTop: "mt-[6px]", gap: "gap-[0.5px]", waveSize: "w-[22px] h-[13px] mb-[2px]" },
    sm: { text: "text-[17px]", key: "w-[19px] h-[30px]", tanTop: "mt-[9px]", gap: "gap-[1px]", waveSize: "w-[30px] h-[17px] mb-[3px]" },
    md: { text: "text-[23px]", key: "w-[25px] h-[40px]", tanTop: "mt-[13px]", gap: "gap-[1px]", waveSize: "w-[38px] h-[22px] mb-[4px]" },
    lg: { text: "text-[34px]", key: "w-[36px] h-[58px]", tanTop: "mt-[19px]", gap: "gap-[2px]", waveSize: "w-[50px] h-[29px] mb-[5px]" },
  }[size];

  const waveColor = wavesActive ? "#14B8A6" : color;
  const activeText = wavesActive ? "#14B8A6" : color;

  return (
    <span className={`inline-flex flex-col items-center select-none leading-none ${className}`}>
      {withWaves && (
        <svg
          viewBox="-4 -5 52 33"
          overflow="visible"
          fill="none"
          className={`pointer-events-none ${cfg.waveSize}`}
          aria-hidden="true"
        >
          {[
            { d: "M12 22 C17 15.5, 28 15.5, 33 22", delay: 0 },
            { d: "M7.5 16.5 C15 7.5, 30 7.5, 37.5 16.5", delay: 0.16 },
            { d: "M3 11 C13 -0.5, 32 -0.5, 42 11", delay: 0.32 },
          ].map((arc, i) => (
            <motion.path
              key={i}
              d={arc.d}
              stroke={waveColor}
              strokeWidth="3.2"
              strokeLinecap="round"
              animate={
                wavesActive
                  ? { opacity: [0.35, 1, 0.35], stroke: ["#0EA5E9", "#14B8A6", "#0EA5E9"] }
                  : { opacity: 0.92, stroke: color }
              }
              transition={
                wavesActive
                  ? { duration: 1.4, delay: arc.delay, repeat: Infinity, ease: "easeInOut" }
                  : { duration: 0.3 }
              }
            />
          ))}
        </svg>
      )}
      <span className={`inline-flex items-start leading-none ${cfg.gap}`}>
        <span
          className={`font-brand ${cfg.text} tracking-[-0.02em] leading-none transition-colors duration-300`}
          style={{ fontWeight: 800, color: activeText }}
        >
          tap
        </span>
        <TapatanKeyGlyph
          className={`${cfg.key} -mx-[1px] transition-colors duration-300`}
          color={accent ?? activeText}
          toothHighlight={wavesActive ? "#2DD4BF" : accent ?? activeText}
        />
        <span
          className={`font-brand ${cfg.text} ${cfg.tanTop} tracking-[-0.02em] leading-none transition-colors duration-300`}
          style={{ fontWeight: 800, color: activeText }}
        >
          tan
        </span>
      </span>
    </span>
  );
}

/**
 * Choreographed SVG Splash Intro directly inspired by storyboard frames 3.svg -> 8.svg:
 * - Single seamless obsidian backdrop during Phases 0-3 (guarantees ZERO horizontal white line!)
 * - Phase 0: Full `tap@tan` lockup appears on deep obsidian with subtle ocean-teal aura
 * - Phase 1: `tap` & `tan` retract smoothly outward, isolating the vertical `@`-key
 * - Phase 2: `@`-key rotates -90° horizontally (unlocking a cylinder) & blade teeth light up teal/sky
 * - Phase 3: Two staggered vertical beams erupt directly from the rotated logo's key teeth (Frames 6 & 7)
 * - Phase 4: Left & right vertical obsidian vault shutters glide outward from the tooth axis, revealing light-mode UI!
 */
export function SplashIntro({ onDone }: { onDone: () => void }) {
  const [phase, setPhase] = useState(0);

  useEffect(() => {
    const timers = [
      setTimeout(() => setPhase(1), 480),
      setTimeout(() => setPhase(2), 860),
      setTimeout(() => setPhase(3), 1240),
      setTimeout(() => setPhase(4), 1700),
      setTimeout(() => onDone(), 2340),
    ];
    return () => timers.forEach(clearTimeout);
  }, [onDone]);

  return (
    <motion.div
      initial={{ opacity: 1 }}
      exit={{ opacity: 0, transition: { duration: 0.24 } }}
      onClick={onDone}
      className="absolute inset-0 z-[100] overflow-hidden select-none cursor-pointer"
      aria-label="tap@tan intro animation"
    >
      {/* Left & Right vertical obsidian vault shutters aligned to the rotated tooth axis (Phase 4 split) */}
      <motion.div
        className="absolute top-0 bottom-0 left-0 w-[calc(50%+30px)] bg-[#080D14]"
        initial={{ x: 0 }}
        animate={phase >= 4 ? { x: "-108%" } : { x: 0 }}
        transition={{ duration: 0.62, ease: [0.76, 0, 0.24, 1] }}
      >
        <div
          className={`absolute top-0 bottom-0 right-0 w-[2px] bg-gradient-to-b from-[#38BDF8] via-[#2DD4BF] to-[#0EA5E9] transition-opacity duration-200 ${
            phase >= 3 ? "opacity-90" : "opacity-0"
          }`}
        />
      </motion.div>
      <motion.div
        className="absolute top-0 bottom-0 right-0 w-[calc(50%-25px)] bg-[#080D14]"
        initial={{ x: 0 }}
        animate={phase >= 4 ? { x: "108%" } : { x: 0 }}
        transition={{ duration: 0.62, ease: [0.76, 0, 0.24, 1] }}
      >
        <div
          className={`absolute top-0 bottom-0 left-0 w-[2px] bg-gradient-to-b from-[#0EA5E9] via-[#2DD4BF] to-[#38BDF8] transition-opacity duration-200 ${
            phase >= 3 ? "opacity-90" : "opacity-0"
          }`}
        />
      </motion.div>

      {/* Single seamless solid obsidian backdrop for Phases 0-3 (zero horizontal seam possible) */}
      {phase < 4 && <div className="absolute inset-0 bg-[#080D14]" />}

      {/* Subtle centered blue/teal ambient radial glow */}
      {phase < 4 && (
        <motion.div
          animate={{ opacity: phase >= 2 ? 0.55 : 0.24, scale: phase >= 2 ? 1.15 : 0.95 }}
          transition={{ duration: 0.45 }}
          className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 w-72 h-72 rounded-full bg-radial from-[#14B8A6]/30 via-[#0284C7]/15 to-transparent blur-3xl pointer-events-none"
        />
      )}

      {/* Strictly VERTICAL luminous beams anchored directly at the rotated @-key's staggered teeth (Frames 6 & 7) */}
      <AnimatePresence>
        {phase >= 3 && phase < 4 && (
          <>
            {/* Upper tooth beam — shoots UP directly from rotated Row 2 upper key tooth */}
            <motion.div
              initial={{ scaleY: 0, width: 5.5, opacity: 0.95 }}
              animate={{ scaleY: 1, width: 22, opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{
                scaleY: { duration: 0.26, ease: [0.22, 1, 0.36, 1] },
                width: { delay: 0.16, duration: 0.24, ease: [0.22, 1, 0.36, 1] },
              }}
              style={{ originY: 1, left: "calc(50% + 25px)", bottom: "calc(50% + 4px)" }}
              className="absolute top-0 -translate-x-1/2 bg-gradient-to-t from-[#5EEAD4] via-white to-[#E0F2FE]"
            />
            <motion.div
              initial={{ scaleY: 0, opacity: 0 }}
              animate={{ scaleY: 1, opacity: 0.65 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.32, ease: [0.22, 1, 0.36, 1] }}
              style={{ originY: 1, left: "calc(50% + 25px)", bottom: "calc(50% + 4px)" }}
              className="absolute top-0 -translate-x-1/2 w-[38px] bg-gradient-to-t from-[#2DD4BF]/45 via-[#0EA5E9]/25 to-transparent blur-md"
            />

            {/* Lower tooth beam — shoots DOWN directly from rotated Row 3 lower key tooth */}
            <motion.div
              initial={{ scaleY: 0, width: 5.5, opacity: 0.95 }}
              animate={{ scaleY: 1, width: 22, opacity: 1 }}
              exit={{ opacity: 0 }}
              transition={{
                scaleY: { duration: 0.26, ease: [0.22, 1, 0.36, 1] },
                width: { delay: 0.16, duration: 0.24, ease: [0.22, 1, 0.36, 1] },
              }}
              style={{ originY: 0, left: "calc(50% + 33px)", top: "calc(50% + 2px)" }}
              className="absolute bottom-0 -translate-x-1/2 bg-gradient-to-b from-[#5EEAD4] via-white to-[#CCFBF1]"
            />
            <motion.div
              initial={{ scaleY: 0, opacity: 0 }}
              animate={{ scaleY: 1, opacity: 0.65 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.32, ease: [0.22, 1, 0.36, 1] }}
              style={{ originY: 0, left: "calc(50% + 33px)", top: "calc(50% + 2px)" }}
              className="absolute bottom-0 -translate-x-1/2 w-[38px] bg-gradient-to-b from-[#2DD4BF]/45 via-[#0EA5E9]/25 to-transparent blur-md"
            />
          </>
        )}
      </AnimatePresence>

      {/* Center Logo -> Isolated Key -> 90° Turn Choreography (Frames 3, 4, 5) */}
      <motion.div
        className="absolute inset-0 flex items-center justify-center pointer-events-none"
        animate={phase >= 4 ? { opacity: 0, scale: 1.16 } : { opacity: 1, scale: 1 }}
        transition={{ duration: 0.22 }}
      >
        <div className="relative flex items-start justify-center">
          {/* "tap" glides away left */}
          <motion.span
            initial={{ opacity: 0, x: -12 }}
            animate={
              phase === 0
                ? { opacity: 1, x: 0 }
                : { opacity: 0, x: -28, scale: 0.86 }
            }
            transition={{ duration: 0.34, ease: [0.22, 1, 0.36, 1] }}
            className="font-brand text-white text-[42px] leading-none tracking-[-0.02em] mr-[2px]"
            style={{ fontWeight: 800 }}
          >
            tap
          </motion.span>

          {/* `@`-key stays centered, then turns -90° like unlocking a physical cylinder */}
          <motion.div
            initial={{ scale: 0.86, opacity: 0, rotate: 0 }}
            animate={
              phase === 0
                ? { scale: 1, opacity: 1, rotate: 0 }
                : phase === 1
                ? { scale: 1.06, opacity: 1, rotate: 0 }
                : { scale: 1, opacity: 1, rotate: -90 }
            }
            transition={{ type: "spring", stiffness: 250, damping: 20 }}
            style={{ originX: "50%", originY: "50%" }}
            className="relative z-10"
          >
            <TapatanKeyGlyph
              className="w-[48px] h-[78px]"
              color="#FFFFFF"
              toothHighlight={phase >= 2 ? "#5EEAD4" : "#FFFFFF"}
            />
          </motion.div>

          {/* "tan" glides away right */}
          <motion.span
            initial={{ opacity: 0, x: 12 }}
            animate={
              phase === 0
                ? { opacity: 1, x: 0 }
                : { opacity: 0, x: 28, scale: 0.86 }
            }
            transition={{ duration: 0.34, ease: [0.22, 1, 0.36, 1] }}
            className="font-brand text-white text-[42px] leading-none tracking-[-0.02em] mt-[24px] ml-[2px]"
            style={{ fontWeight: 800 }}
          >
            tan
          </motion.span>
        </div>
      </motion.div>

      {/* Subtle tap-to-skip hardware tag */}
      {phase < 4 && (
        <motion.p
          initial={{ opacity: 0 }}
          animate={{ opacity: 0.42 }}
          className="absolute bottom-10 inset-x-0 text-center font-mono-ui text-[10px] tracking-[0.2em] text-sky-100"
        >
          JCOP4 HARDWARE VAULT
        </motion.p>
      )}
    </motion.div>
  );
}
