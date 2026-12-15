import { useState } from "react";
import { motion } from "motion/react";
import {
  Bell,
  Eye,
  EyeOff,
  Banknote,
  Send,
  Receive,
  Nfc,
  ScanLine,
  ShoppingBasket,
  Store,
  ArrowDownLeft,
  ArrowUpRight,
  LockKeyhole,
  Plus,
  ShieldCheck,
  TrendingUp,
  ChevronRight,
} from "./icons";
import { useApp, peso } from "./store";
import { Btn, HoldButton } from "./ui";
import { PRODUCTS } from "./SarEScreen";
import { TapatanLogo } from "./TapatanBrand";
import { TapatCard3D } from "./TapatCard3D";

const mmss = (s: number) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;

/**
 * Layered Stitched Wallet Pocket (inspired by the light-mode wallet reference,
 * crafted in tap@tan's signature ocean-blue & teal palette).
 * - Stacked blue/cyan/teal cards peek behind the slot.
 * - The centralized 3D obsidian JCOP4 card sits tucked inside when resting,
 *   and physically slides UP & partway OUT of the wallet with a 3D tilt, glowing
 *   6-pad teal chip, and animated NFC waves when ARMED!
 */
function WalletPocketHero({
  handle,
  balance,
  hide,
  onToggleHide,
  armed,
  armedLeft,
  onCardTap,
  onPlusTap,
  onOpenCards,
  cardNumber,
}: {
  handle: string;
  balance: number;
  hide: boolean;
  onToggleHide: () => void;
  armed: boolean;
  armedLeft: number;
  onCardTap: () => void;
  onPlusTap: () => void;
  onOpenCards: () => void;
  cardNumber: string;
}) {
  // Background stacked card strips peeking out behind the hero JCOP4 card
  const stackColors = [
    { bg: "linear-gradient(90deg, #0284C7, #38BDF8)", y: 0, inset: 24 },
    { bg: "linear-gradient(90deg, #0891B2, #22D3EE)", y: 9, inset: 19 },
    { bg: "linear-gradient(90deg, #0D9488, #2DD4BF)", y: 18, inset: 14 },
  ];

  return (
    <div className="relative pt-1">
      {/* Status pill floating cleanly above the wallet */}
      <div className="flex items-center justify-between px-1 mb-2">
        <span
          className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-[10.5px] font-mono-ui tracking-wider transition-colors ${
            armed
              ? "bg-[#CCFBF1] text-[#0F766E] ring-1 ring-[#14B8A6]/30"
              : "bg-[#E0F2FE]/90 text-[#0369A1]"
          }`}
          style={{ fontWeight: 700 }}
        >
          <span
            className={`w-1.5 h-1.5 rounded-full ${
              armed ? "bg-[#14B8A6] animate-pulse" : "bg-[#0284C7]"
            }`}
          />
          {armed ? `TAPAT LIVE · ${mmss(armedLeft)}` : "JCOP4 IN WALLET"}
        </span>
        <button
          onClick={onOpenCards}
          className="inline-flex items-center gap-0.5 text-[11px] text-[#0284C7] hover:text-[#0D9488] transition"
          style={{ fontWeight: 700 }}
        >
          All cards
          <ChevronRight className="w-3.5 h-3.5" weight="Linear" />
        </button>
      </div>

      {/* Interactive 3D Wallet Stage — expands cleanly upward when armed so the card pulls straight up */}
      <motion.div
        animate={{ paddingTop: armed ? 82 : 30 }}
        transition={{ type: "spring", stiffness: 220, damping: 24 }}
        className="relative"
      >
        {/* Back interior wall of the wallet pocket — aligned flush to front sleeve width & corners */}
        <motion.div
          animate={{ top: armed ? 74 : 22 }}
          transition={{ type: "spring", stiffness: 220, damping: 24 }}
          className="absolute inset-x-0 bottom-0 rounded-[28px] overflow-hidden"
          style={{
            background: "linear-gradient(180deg, #0E4F65 0%, #093548 100%)",
            boxShadow: "0 20px 42px -18px rgba(10, 56, 78, 0.36)",
          }}
        />

        {/* Peeking stacked cards behind the JCOP4 hero card */}
        {stackColors.map((strip, idx) => (
          <motion.button
            key={idx}
            aria-label={`View stacked card ${idx + 1}`}
            onClick={onOpenCards}
            animate={{
              y: armed ? strip.y + 42 : strip.y + 6,
              scale: armed ? 0.96 : 1,
            }}
            transition={{ type: "spring", stiffness: 220, damping: 24 }}
            style={{
              left: strip.inset,
              right: strip.inset,
              background: strip.bg,
              boxShadow: "inset 0 1px 0 rgba(255,255,255,0.45), 0 -2px 8px rgba(7,30,44,0.12)",
            }}
            className="absolute top-[16px] h-[54px] rounded-t-[20px] z-[5]"
          />
        ))}

        {/* THE CENTRALIZED 3D OBSIDIAN JCOP4 CARD — slides straight up parallel to pocket walls */}
        <motion.div
          animate={
            armed
              ? { y: -62, scale: 1, rotateZ: 0 }
              : { y: 8, scale: 1, rotateZ: 0 }
          }
          whileHover={armed ? { y: -68 } : { y: 0 }}
          transition={{ type: "spring", stiffness: 230, damping: 21 }}
          className="relative z-20 px-[14px]"
        >
          <TapatCard3D
            layoutId="tapat-hero-card"
            handle={handle}
            litPads={armed ? 6 : 0}
            nfcActive={armed}
            armed={armed}
            badge={armed ? "READY · TAPAT LIVE" : undefined}
            cardNumber={cardNumber}
            interactive
            onClick={onCardTap}
          />
        </motion.div>

        {/* FRONT STITCHED WALLET POCKET SLEEVE WITH CONCENTRIC U-NOTCH CUTOUT */}
        <div className="relative z-30 -mt-[114px] pointer-events-none">
          <div className="relative w-full aspect-[353/184]">
            {/* Precision SVG Wallet Front Pocket with tangent circular U-notch & parallel 8px stitching */}
            <svg
              viewBox="0 0 353 184"
              fill="none"
              className="absolute inset-0 w-full h-full drop-shadow-[0_-10px_22px_rgba(7,34,48,0.22)]"
              aria-hidden="true"
            >
              <defs>
                <linearGradient id="walletPocketGrad" x1="0" y1="0" x2="353" y2="184" gradientUnits="userSpaceOnUse">
                  <stop offset="0%" stopColor="#0E8AA0" stopOpacity="0.97" />
                  <stop offset="52%" stopColor="#0D9488" stopOpacity="0.98" />
                  <stop offset="100%" stopColor="#0C6B82" stopOpacity="0.99" />
                </linearGradient>
                <linearGradient id="walletSheen" x1="176" y1="0" x2="176" y2="184" gradientUnits="userSpaceOnUse">
                  <stop offset="0%" stopColor="#FFFFFF" stopOpacity="0.28" />
                  <stop offset="32%" stopColor="#FFFFFF" stopOpacity="0.04" />
                  <stop offset="100%" stopColor="#072230" stopOpacity="0.18" />
                </linearGradient>
              </defs>
              {/* Main stitched sleeve shape with exact Pythagorean tangent U-notch */}
              <path
                d="M 28 0 H 136.5 A 14 14 0 0 1 147.7 5.6 A 36 36 0 0 0 205.3 5.6 A 14 14 0 0 1 216.5 0 H 325 A 28 28 0 0 1 353 28 V 156 A 28 28 0 0 1 325 184 H 28 A 28 28 0 0 1 0 156 V 28 A 28 28 0 0 1 28 0 Z"
                fill="url(#walletPocketGrad)"
              />
              <path
                d="M 28 0 H 136.5 A 14 14 0 0 1 147.7 5.6 A 36 36 0 0 0 205.3 5.6 A 14 14 0 0 1 216.5 0 H 325 A 28 28 0 0 1 353 28 V 156 A 28 28 0 0 1 325 184 H 28 A 28 28 0 0 1 0 156 V 28 A 28 28 0 0 1 28 0 Z"
                fill="url(#walletSheen)"
              />
              {/* Crisp top edge specular highlight (concentric 0.6px offset) */}
              <path
                d="M 28 0.6 H 136.5 A 13.4 13.4 0 0 1 147.22 5.96 A 36.6 36.6 0 0 0 205.78 5.96 A 13.4 13.4 0 0 1 216.5 0.6 H 325"
                stroke="rgba(255,255,255,0.45)"
                strokeWidth="1.2"
                fill="none"
              />
              {/* Delicate inner dashed stitch line (uniform 8px parallel offset everywhere) */}
              <path
                d="M 28 8 H 136.5 A 6 6 0 0 1 141.3 10.4 A 44 44 0 0 0 211.7 10.4 A 6 6 0 0 1 216.5 8 H 325 A 20 20 0 0 1 345 28 V 156 A 20 20 0 0 1 325 176 H 28 A 20 20 0 0 1 8 156 V 28 A 20 20 0 0 1 28 8 Z"
                stroke="rgba(255,255,255,0.34)"
                strokeWidth="1.25"
                strokeDasharray="4 4.5"
                fill="none"
              />
            </svg>

            {/* Interactive Wallet Pocket Interior (Balance + Action Circle) */}
            <div className="relative h-full flex flex-col justify-end px-6 pb-6 pt-12 pointer-events-auto">
              <div className="flex items-end justify-between gap-3">
                <div>
                  <button
                    onClick={onToggleHide}
                    className="inline-flex items-center gap-1.5 text-white/85 hover:text-white text-[12px] mb-1 transition"
                    style={{ fontWeight: 500 }}
                  >
                    <span>Wallet balance</span>
                    {hide ? <EyeOff className="w-3.5 h-3.5" weight="Linear" /> : <Eye className="w-3.5 h-3.5" weight="Linear" />}
                  </button>
                  <p
                    className="text-white text-[30px] leading-none tracking-[-0.03em]"
                    style={{ fontWeight: 800 }}
                  >
                    {hide ? "₱ ••••••" : peso(balance)}
                  </p>
                  <p className="font-mono-ui text-[9.5px] text-white/70 mt-1.5 tracking-wider">
                    {armed ? "TAP LIFTED CARD TO PAY" : "TAP CARD TO PULL OUT & ARM"}
                  </p>
                </div>

                <motion.button
                  whileTap={{ scale: 0.9 }}
                  aria-label={armed ? "Tap to Pay" : "Cash In"}
                  onClick={onPlusTap}
                  className="w-12 h-12 rounded-full bg-white/22 hover:bg-white/30 backdrop-blur-md text-white flex items-center justify-center transition"
                  style={{
                    boxShadow: "inset 0 1px 0 rgba(255,255,255,0.45), 0 6px 16px rgba(7,34,48,0.18)",
                  }}
                >
                  {armed ? <Nfc className="w-5 h-5" weight="BoldDuotone" /> : <Plus className="w-5 h-5" weight="Linear" strokeWidth={2.5} />}
                </motion.button>
              </div>
            </div>
          </div>
        </div>
      </motion.div>
    </div>
  );
}

export function HomeScreen() {
  const {
    user,
    balance,
    armedUntil,
    armedLeft,
    open,
    disarm,
    lockSession,
    txns,
    cart,
    setTab,
    cards,
    payArmed,
    say,
  } = useApp();
  const [hide, setHide] = useState(false);
  const [f, setF] = useState("all");
  const armed = !!armedUntil;
  const cartTotal = Object.entries(cart).reduce(
    (s, [id, q]) => s + (PRODUCTS.find((p) => p.id === id)?.price ?? 0) * q,
    0
  );
  const list = txns.filter((t) => f === "all" || t.kind === f);
  const hour = new Date().getHours();
  const firstName = user?.name.split(" ")[0] ?? "Maria";
  const handle = user?.handle || ("@" + (user?.email.split("@")[0] || firstName.toLowerCase()));
  const weeklySpend = txns
    .filter((t) => t.amount < 0)
    .reduce((sum, t) => sum + Math.abs(t.amount), 0);

  const actions = [
    { i: Receive, l: "Receive", fn: () => open({ type: "receive" }), tone: "bg-[#CCFBF1] text-[#0D9488]" },
    { i: Send, l: "Send", fn: () => open({ type: "send" }), tone: "bg-[#E0F2FE] text-[#0284C7]" },
    { i: Banknote, l: "Cash In", fn: () => open({ type: "cashin" }), tone: "bg-[#CFFAFE] text-[#0891B2]" },
    { i: ScanLine, l: "Scan QR", fn: () => open({ type: "qr" }), tone: "bg-[#DBEAFE] text-[#1D4ED8]" },
  ];

  return (
    <div className="px-5 pt-1">
      {/* Header */}
      <div className="flex items-center justify-between mb-3">
        <div>
          <TapatanLogo size="sm" color="#0B1220" accent="#0D9488" />
          <p className="text-[#5B6B7C] text-[11.5px] mt-1">
            {hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"}, {firstName}
          </p>
        </div>
        <div className="flex items-center gap-1.5">
          <button
            aria-label="Lock session"
            title="Lock to 3D Card Screen"
            onClick={lockSession}
            className="w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0369A1] hover:text-[#0D9488] transition"
          >
            <LockKeyhole className="w-[17px] h-[17px]" weight="BoldDuotone" />
          </button>
          <button
            aria-label="Notifications"
            onClick={() => say("CNN-LSTM shield active · 0 threats")}
            className="relative w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0B1220]"
          >
            <Bell className="w-[17px] h-[17px]" weight="BoldDuotone" />
            <span className="absolute top-2 right-2 w-2 h-2 rounded-full bg-[#14B8A6]" />
          </button>
          <button
            aria-label="Profile"
            onClick={() => setTab(4)}
            className="w-9 h-9 rounded-full btn-liquid text-white text-[12px]"
            style={{ fontWeight: 800 }}
          >
            {user?.name
              .split(" ")
              .map((w) => w[0])
              .slice(0, 2)
              .join("")}
          </button>
        </div>
      </div>

      {/* Centralized 3D Card inside Stitched Teal-Blue Wallet Pocket */}
      <WalletPocketHero
        handle={handle}
        balance={balance}
        hide={hide}
        onToggleHide={() => setHide(!hide)}
        armed={armed}
        armedLeft={armedLeft}
        cardNumber={cards[0]?.num ?? "4532 •••• •••• 8821"}
        onCardTap={() => (armed ? payArmed(145, "Tap to Pay · POS Terminal") : open({ type: "unlock" }))}
        onPlusTap={() => (armed ? payArmed(145, "Tap to Pay · POS Terminal") : open({ type: "cashin" }))}
        onOpenCards={() => setTab(1)}
      />

      {/* Arm / Pay Primary Action Strip right under Wallet */}
      <div className="mt-3">
        {!armed ? (
          <Btn className="w-full" onClick={() => open({ type: "unlock" })}>
            <Nfc className="w-4 h-4" weight="Bold" />
            Tap to Activate Card
          </Btn>
        ) : (
          <div className="flex items-center gap-2.5">
            <Btn className="flex-1" onClick={() => payArmed(145, "Tap to Pay · POS Terminal")}>
              <Nfc className="w-4 h-4" weight="Bold" />
              Tap to Pay
            </Btn>
            <HoldButton
              variant="glass"
              holdMs={750}
              className="!px-4"
              onConfirm={() => {
                disarm();
                say("Tapat tucked into wallet");
              }}
              onShortTap={() => say("Hold to tuck card into wallet")}
            >
              Hold · Tuck
            </HoldButton>
          </div>
        )}
      </div>

      {/* 4 Quick Actions */}
      <div className="grid grid-cols-4 gap-2.5 mt-4">
        {actions.map(({ i: I, l, fn, tone }) => (
          <motion.button
            key={l}
            whileTap={{ scale: 0.94 }}
            onClick={fn}
            className="glass !rounded-[22px] py-3 px-1 flex flex-col items-center gap-2 text-[#0B1220] text-[10.5px]"
            style={{ fontWeight: 700 }}
          >
            <span className={`w-10 h-10 rounded-[14px] flex items-center justify-center ${tone}`}>
              <I className="w-[20px] h-[20px]" weight="Bold" />
            </span>
            {l}
          </motion.button>
        ))}
      </div>

      {/* Two-up Summary Cards (inspired by reference Savings & Budget row) */}
      <div className="grid grid-cols-2 gap-3 mt-4">
        <motion.button
          whileTap={{ scale: 0.98 }}
          onClick={() => open({ type: "thesis" })}
          className="glass !rounded-[24px] p-3.5 text-left"
        >
          <div className="flex items-center justify-between mb-1.5">
            <span className="text-[#5B6B7C] text-[11px]" style={{ fontWeight: 600 }}>Dual Shield</span>
            <ShieldCheck className="w-[18px] h-[18px] text-[#0D9488]" weight="BoldDuotone" />
          </div>
          <p className="text-[#0B1220] text-[19px] leading-tight" style={{ fontWeight: 800 }}>99.1%</p>
          <p className="text-[#64748B] text-[10.5px] mt-0.5">JCOP4 + CNN-LSTM</p>
          <div className="h-1.5 rounded-full bg-[#E2EEF2] mt-2.5 overflow-hidden flex gap-0.5">
            <span className="h-full w-[52%] bg-[#0D9488] rounded-full" />
            <span className="h-full w-[44%] bg-[#0284C7] rounded-full" />
          </div>
        </motion.button>

        <motion.button
          whileTap={{ scale: 0.98 }}
          onClick={() => setTab(3)}
          className="glass !rounded-[24px] p-3.5 text-left"
        >
          <div className="flex items-center justify-between mb-1.5">
            <span className="text-[#5B6B7C] text-[11px]" style={{ fontWeight: 600 }}>Spent · Recent</span>
            <TrendingUp className="w-[18px] h-[18px] text-[#0284C7]" weight="BoldDuotone" />
          </div>
          <p className="text-[#0B1220] text-[19px] leading-tight" style={{ fontWeight: 800 }}>
            {peso(weeklySpend)}
          </p>
          <p className="text-[#64748B] text-[10.5px] mt-0.5">of ₱5,000 limit</p>
          <div className="h-1.5 rounded-full bg-[#E2EEF2] mt-2.5 overflow-hidden flex gap-0.5">
            <span className="h-full w-[24%] bg-[#0284C7] rounded-full" />
            <span className="h-full w-[16%] bg-[#14B8A6] rounded-full" />
            <span className="h-full w-[10%] bg-[#38BDF8] rounded-full" />
          </div>
        </motion.button>
      </div>

      {cartTotal > 0 && (
        <div className="glass-tint mt-4 p-4 flex items-center gap-3">
          <span className="w-11 h-11 rounded-[16px] bg-white/90 text-[#0D9488] flex items-center justify-center shadow-xs">
            <ShoppingBasket className="w-5 h-5" weight="BoldDuotone" />
          </span>
          <div className="flex-1 min-w-0">
            <p className="text-[#475569] text-[11px]" style={{ fontWeight: 600 }}>Pending Sar-E order</p>
            <p className="text-[#0B1220] text-[17px]" style={{ fontWeight: 800 }}>{peso(cartTotal)}</p>
          </div>
          <Btn className="!h-10 !px-4 !text-[12px]" onClick={() => payArmed(cartTotal, "Sar-E Order", true)}>
            Pay with Card
          </Btn>
        </div>
      )}

      {/* Recent Activity (clean light ledger inspired by reference!) */}
      <div className="flex items-center justify-between mt-5 mb-2">
        <h2 className="text-[#0B1220] text-[16px]" style={{ fontWeight: 800 }}>Recent activity</h2>
        <span className="text-[#64748B] text-[11px]" style={{ fontWeight: 600 }}>{list.length} items</span>
      </div>
      <div className="flex gap-2 mb-3 overflow-x-auto no-scrollbar">
        {[
          ["all", "All"],
          ["nfc", "NFC Tap"],
          ["sare", "Sar-E"],
          ["cashin", "Cash In"],
        ].map(([k, l]) => (
          <button
            key={k}
            onClick={() => setF(k)}
            className={`px-3.5 h-8 rounded-full text-[12px] flex-shrink-0 transition ${
              f === k ? "bg-[#0B1220] text-white" : "bg-white text-[#5B6B7C] border border-[#0F172A]/[0.06]"
            }`}
            style={{ fontWeight: 600 }}
          >
            {l}
          </button>
        ))}
      </div>
      <div className="glass divide-y divide-[#0F172A]/[0.06]">
        {list.length === 0 && (
          <p className="text-[#94A3B8] text-[12px] text-center py-6">No transactions yet</p>
        )}
        {list.map((t) => (
          <div key={t.id} className="flex items-center gap-3 px-4 py-3.5">
            <span
              className={`w-10 h-10 rounded-[14px] flex items-center justify-center ${
                t.amount > 0
                  ? "bg-[#CCFBF1] text-[#0D9488]"
                  : t.kind === "sare"
                  ? "bg-[#E0F2FE] text-[#0284C7]"
                  : "bg-[#EEF4F6] text-[#334155]"
              }`}
            >
              {t.kind === "sare" ? (
                <Store className="w-[18px] h-[18px]" weight="Bold" />
              ) : t.amount > 0 ? (
                <ArrowDownLeft className="w-[18px] h-[18px]" weight="Linear" />
              ) : (
                <ArrowUpRight className="w-[18px] h-[18px]" weight="Linear" />
              )}
            </span>
            <div className="flex-1 min-w-0">
              <p className="text-[#0B1220] text-[13px] truncate" style={{ fontWeight: 700 }}>{t.title}</p>
              <p className="text-[#64748B] text-[11px]">{t.sub}</p>
            </div>
            <p
              className={`text-[13px] ${t.amount > 0 ? "text-[#0D9488]" : "text-[#0B1220]"}`}
              style={{ fontWeight: 800 }}
            >
              {t.amount > 0 ? "+" : ""}
              {peso(t.amount)}
            </p>
          </div>
        ))}
      </div>
    </div>
  );
}
