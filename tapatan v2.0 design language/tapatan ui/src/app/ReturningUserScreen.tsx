import { useState } from "react";
import { motion } from "motion/react";
import { ChevronLeft, ChevronUp, Nfc, RotateCcw, ShieldCheck } from "./icons";
import { useApp } from "./store";
import { NfcTap } from "./ui";
import { TapatanLogo } from "./TapatanBrand";
import { TapatCard3D } from "./TapatCard3D";

/**
 * Returning-user 3D Card Lock Page directly inspired by storyboard frames 9.svg -> 17.svg.
 * The centralized 3D obsidian JCOP4 card floats above a minimalist light-mode numpad:
 * - Each PIN digit lights up one pad of the 6-pad EMV chip in crisp teal (#14B8A6).
 * - On 6th digit or NFC tap, the top-right NFC waves + tap@tan mark flash teal,
 *   and the SAME 3D card smoothly glides down into the Home Wallet Pocket!
 */
export default function ReturningUserScreen({
  onUseAnotherAccount,
  onReplaySplash,
}: {
  onUseAnotherAccount: () => void;
  onReplaySplash?: () => void;
}) {
  const { rememberedUser, signIn, forgetAccount } = useApp();
  const [pin, setPin] = useState("");
  const [tap, setTap] = useState(false);
  const [unlocking, setUnlocking] = useState(false);

  if (!rememberedUser) return null;

  const firstName = rememberedUser.name.split(" ")[0];
  const handle = rememberedUser.handle || ("@" + (rememberedUser.email.split("@")[0] || firstName.toLowerCase()));

  const triggerUnlock = () => {
    if (unlocking) return;
    setUnlocking(true);
    setTimeout(() => {
      signIn(rememberedUser);
    }, 520);
  };

  const handleKey = (key: string) => {
    if (unlocking) return;
    if (key === "<") {
      setPin((p) => p.slice(0, -1));
      return;
    }
    if (key === "^") {
      setTap(true);
      return;
    }
    if (pin.length >= 6) return;
    const next = pin + key;
    setPin(next);
    if (next.length === 6) {
      triggerUnlock();
    }
  };

  const keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "<", "0", "^"];

  return (
    <div className="relative h-full">
      <div className="h-full overflow-y-auto no-scrollbar">
        <div className="relative min-h-full flex flex-col px-6 pt-1 pb-5">
      {/* Subtle top ambient blue/teal light wash */}
      <div className="absolute -top-12 inset-x-8 h-48 rounded-full bg-gradient-to-r from-[#0EA5E9]/14 via-[#14B8A6]/14 to-[#38BDF8]/14 blur-3xl pointer-events-none" />

      {/* Top bar with centered tap@tan key logo (matching 9.svg) */}
      <div className="relative flex-shrink-0 flex items-center justify-between pt-1 pb-2">
        {onReplaySplash ? (
          <button
            aria-label="Replay intro"
            onClick={onReplaySplash}
            className="w-9 h-9 rounded-full bg-white/85 border border-[#0F172A]/[0.06] text-[#5B6B7C] hover:text-[#0B1220] flex items-center justify-center shadow-xs transition"
          >
            <RotateCcw className="w-4 h-4" weight="Linear" />
          </button>
        ) : (
          <span className="w-9" />
        )}

        <TapatanLogo size="md" color="#0B1220" accent="#0D9488" />

        <span
          title="Device Trusted"
          className="w-9 h-9 rounded-full bg-[#14B8A6]/12 border border-[#14B8A6]/20 text-[#0D9488] flex items-center justify-center"
        >
          <ShieldCheck className="w-[18px] h-[18px]" weight="BoldDuotone" />
        </span>
      </div>

      {/* Hero Centralized 3D Obsidian Card (shares layoutId with Home Wallet!) */}
      <motion.div
        initial={{ opacity: 0, y: 18, scale: 0.96 }}
        animate={{ opacity: 1, y: 0, scale: unlocking ? 0.97 : 1 }}
        transition={{ type: "spring", stiffness: 220, damping: 24 }}
        className="relative flex-shrink-0 w-full max-w-[314px] mx-auto py-1 mt-3 mb-4"
      >
        {/* Soft teal/sky reflection halo under the floating 3D card */}
        <div
          className={`absolute -inset-x-3 -bottom-3 h-14 rounded-full blur-2xl transition-opacity duration-300 pointer-events-none ${
            unlocking || pin.length > 0 ? "bg-[#14B8A6]/28 opacity-100" : "bg-[#0284C7]/16 opacity-75"
          }`}
        />
        <TapatCard3D
          layoutId="tapat-hero-card"
          handle={handle}
          litPads={unlocking ? 6 : pin.length}
          nfcActive={unlocking || tap}
          armed={unlocking}
          floating={!unlocking}
          onClick={() => setTap(true)}
        />
      </motion.div>

      {/* Status indicator line under card */}
      <div className="flex-shrink-0 flex items-center justify-between px-1 mb-2.5">
        <span className="font-mono-ui text-[10px] tracking-[0.14em] text-[#5B6B7C]">
          {unlocking
            ? "CHIP VERIFIED · UNLOCKING"
            : pin.length > 0
            ? `PIN ${pin.length}/6 · SECURE ELEMENT`
            : `WELCOME BACK, ${firstName.toUpperCase()}`}
        </span>
        <button
          type="button"
          onClick={() => setTap(true)}
          className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[11px] text-[#0D9488] hover:bg-[#CCFBF1]/45 transition"
          style={{ fontWeight: 600 }}
        >
          <span className="w-1.5 h-1.5 rounded-full bg-[#14B8A6] animate-pulse" />
          <Nfc className="w-3.5 h-3.5" weight="Bold" />
          <span>Tap available</span>
        </button>
      </div>

      {/* Tactile Light-Mode Storyboard Numpad (1-9, <, 0, ^) */}
      <div className="flex-1 min-h-0 flex flex-col justify-center">
        <div className="grid grid-cols-3 gap-2 px-1">
          {keys.map((k) => {
            const isNfcKey = k === "^";
            const isBack = k === "<";
            return (
              <motion.button
                key={k}
                whileTap={{ scale: 0.91 }}
                onClick={() => handleKey(k)}
                aria-label={isBack ? "Backspace" : isNfcKey ? "Unlock with NFC Card" : k}
                className={`h-[50px] rounded-[18px] flex items-center justify-center text-[20px] transition-all border ${
                  isNfcKey
                    ? "bg-gradient-to-br from-[#E0F2FE] to-[#CCFBF1] border-[#14B8A6]/25 text-[#0284C7] shadow-[0_2px_8px_rgba(14,165,233,0.12)]"
                    : isBack
                    ? "bg-white/65 hover:bg-white border-[#0F172A]/[0.05] text-[#475569]"
                    : "bg-white/92 hover:bg-white active:bg-[#CCFBF1]/60 border-[#0F172A]/[0.05] text-[#0B1220] shadow-[0_2px_8px_rgba(12,42,64,0.05)]"
                }`}
                style={{ fontWeight: 700 }}
              >
                {isBack ? (
                  <ChevronLeft className="w-5 h-5" weight="Linear" strokeWidth={2.2} />
                ) : isNfcKey ? (
                  <span className="flex flex-col items-center leading-none">
                    <ChevronUp className="w-4 h-4 text-[#0D9488]" weight="Linear" strokeWidth={2.4} />
                    <span className="font-mono-ui text-[8.5px] tracking-wider mt-0.5 text-[#0284C7]" style={{ fontWeight: 700 }}>
                      NFC
                    </span>
                  </span>
                ) : (
                  k
                )}
              </motion.button>
            );
          })}
        </div>
      </div>

      {/* Compact footer links */}
      <div className="flex-shrink-0 pt-2 text-center space-y-1">
        <p className="text-[#64748B] text-[10.5px]">
          Demo: enter any 6 digits or tap the card for JCOP4 NFC
        </p>
        <button
          onClick={() => {
            forgetAccount();
            onUseAnotherAccount();
          }}
          className="text-[#0284C7] hover:text-[#0D9488] text-[11.5px] py-1 transition-colors"
          style={{ fontWeight: 700 }}
        >
          Not {firstName}? Use another account
        </button>
      </div>

        </div>
      </div>

      {tap && (
        <NfcTap
          title="Tap card to unlock"
          apdu={[
            "SELECT 0xA4 · AID F07461…0101",
            "TPT4 session challenge",
            "VERIFY TMAC · returning account",
          ]}
          onCancel={() => setTap(false)}
          doneLabel="Open Wallet"
          onSuccess={() => {
            setTap(false);
            triggerUnlock();
          }}
        />
      )}
    </div>
  );
}
