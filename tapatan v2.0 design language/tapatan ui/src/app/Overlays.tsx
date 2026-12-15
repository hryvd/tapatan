import { useEffect, useRef, useState } from "react";
import { motion, AnimatePresence } from "motion/react";
import {
  ChevronLeft,
  ChevronUp,
  X,
  Nfc,
  Check,
  CheckCircle,
  NfcPhone,
  Send as SendIcon,
  Receive as ReceiveIcon,
} from "./icons";
import { useApp, peso } from "./store";
import { Sheet, Toggle, Field, Btn, SlideToConfirm, Numpad, PinDots, NfcTap } from "./ui";
import { AddCard } from "./AddCard";
import { SecurityScreen } from "./components/SecurityScreen";
import { TapatCard3D } from "./TapatCard3D";

const UID = "04:7A:93:E2:10:88:01";

/**
 * Interactive physical-card NFC transfer stage shared by Send and Receive.
 * Users can either drag/slide the 3D card upward onto the reader target or tap
 * it directly; once coupled, the card lights its 6 EMV pads in teal and streams
 * the signed payload (identity, amount, note, Turing MAC) cleanly.
 */
function NfcCardTransferStage({
  mode,
  cardHandle,
  cardUid,
  counterparty,
  amount,
  note,
  mac = "TM•8F2A•9000",
  onComplete,
  onCancel,
}: {
  mode: "send" | "receive";
  cardHandle: string;
  cardUid: string;
  counterparty: string;
  amount: number;
  note?: string;
  mac?: string;
  onComplete: () => void;
  onCancel: () => void;
}) {
  const [phase, setPhase] = useState<"ready" | "transferring" | "done">("ready");
  const [packetIdx, setPacketIdx] = useState(0);
  const [dragging, setDragging] = useState(false);

  useEffect(() => {
    if (phase !== "transferring") return;
    if (packetIdx < 3) {
      const t = setTimeout(() => setPacketIdx((p) => p + 1), 620);
      return () => clearTimeout(t);
    }
    const t = setTimeout(() => setPhase("done"), 420);
    return () => clearTimeout(t);
  }, [phase, packetIdx]);

  const triggerTransfer = () => {
    if (phase !== "ready") return;
    setPacketIdx(0);
    setPhase("transferring");
  };

  const packets = [
    { k: "Card Identity", v: `${cardHandle} · ${cardUid}` },
    { k: "Transfer Payload", v: `${peso(amount)}${note ? ` · ${note}` : ""}` },
    { k: "Turing MAC", v: `${mac} · Signed` },
  ];

  const isSend = mode === "send";

  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      className="absolute inset-0 z-[70] bg-[#F2F7F9]/96 backdrop-blur-2xl flex flex-col px-6 pt-12 pb-8 overflow-y-auto no-scrollbar"
    >
      {/* Top Bar */}
      <div className="flex items-center justify-between mb-3">
        <div>
          <p className="font-mono-ui text-[10px] tracking-[0.16em] text-[#0284C7]" style={{ fontWeight: 700 }}>
            ISO 14443-4 · NFC P2P
          </p>
          <h2 className="text-[#0B1220] text-[20px] leading-tight" style={{ fontWeight: 800 }}>
            {isSend ? "NFC Card Send" : "NFC Card Receive"}
          </h2>
        </div>
        <button
          onClick={onCancel}
          aria-label="Cancel"
          className="w-9 h-9 rounded-full bg-white border border-[#0F172A]/[0.06] shadow-sm flex items-center justify-center text-[#475569]"
        >
          <X className="w-4 h-4" weight="Linear" />
        </button>
      </div>

      {/* Receiver / Reader Target Dock */}
      <div className="glass !rounded-[24px] p-4 relative overflow-hidden">
        <div className="flex items-center gap-3.5 relative z-10">
          <div className="relative w-12 h-12 flex items-center justify-center flex-shrink-0">
            {phase !== "done" && (
              <motion.span
                animate={{ scale: [0.9, 1.45], opacity: [0.55, 0] }}
                transition={{ duration: 1.8, repeat: Infinity, ease: "easeOut" }}
                className="absolute inset-0 rounded-full border-2 border-[#14B8A6]"
              />
            )}
            <span
              className={`w-12 h-12 rounded-[16px] flex items-center justify-center transition-colors ${
                phase === "done"
                  ? "bg-[#CCFBF1] text-[#0D9488]"
                  : "bg-gradient-to-br from-[#E0F2FE] to-[#CCFBF1] text-[#0284C7]"
              }`}
            >
              {phase === "done" ? (
                <Check className="w-6 h-6" weight="Linear" strokeWidth={2.4} />
              ) : (
                <NfcPhone className="w-6 h-6" weight="BoldDuotone" />
              )}
            </span>
          </div>
          <div className="flex-1 min-w-0">
            <p className="font-mono-ui text-[9.5px] tracking-wider text-[#5B6B7C]" style={{ fontWeight: 700 }}>
              {isSend ? "RECEIVER TARGET" : "YOUR NFC READER"}
            </p>
            <p className="text-[#0B1220] text-[15px] truncate" style={{ fontWeight: 800 }}>
              {counterparty}
            </p>
            <p className="text-[#0D9488] text-[11px] mt-0.5" style={{ fontWeight: 600 }}>
              {phase === "ready"
                ? isSend
                  ? "Slide or tap your card to transmit"
                  : "Slide or tap sender card to receive"
                : phase === "transferring"
                ? "Transmitting signed card packet…"
                : "Transfer verified · 0x9000"}
            </p>
          </div>
        </div>
      </div>

      {/* Main Interactive Stage */}
      <div className="flex-1 flex flex-col items-center justify-center py-4 relative">
        <AnimatePresence mode="wait">
          {phase === "ready" && (
            <motion.div
              key="ready"
              initial={{ opacity: 0, y: 12 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -16 }}
              className="w-full flex flex-col items-center"
            >
              <motion.div
                animate={{ y: [0, -5, 0] }}
                transition={{ duration: 1.6, repeat: Infinity, ease: "easeInOut" }}
                className="flex flex-col items-center mb-3 text-[#0284C7]"
              >
                <ChevronUp className="w-5 h-5" weight="Linear" strokeWidth={2.3} />
                <span className="font-mono-ui text-[10px] tracking-[0.14em]" style={{ fontWeight: 700 }}>
                  SLIDE CARD UP OR TAP
                </span>
              </motion.div>

              {/* Draggable + Tappable 3D Hardware Card */}
              <motion.div
                drag="y"
                dragConstraints={{ top: -120, bottom: 16 }}
                dragSnapToOrigin
                dragElastic={0.2}
                onDragStart={() => setDragging(true)}
                onDragEnd={(_, info) => {
                  setDragging(false);
                  if (info.offset.y < -45 || info.velocity.y < -260) {
                    triggerTransfer();
                  }
                }}
                whileTap={{ scale: 0.97 }}
                className="w-full max-w-[294px] py-2 px-1 cursor-grab active:cursor-grabbing relative"
              >
                {/* Floating payload badge carried by the card */}
                <div className="flex justify-center mb-2.5">
                  <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-white border border-[#0F172A]/[0.06] shadow-xs text-[12px] text-[#0B1220]" style={{ fontWeight: 700 }}>
                    {isSend ? (
                      <SendIcon className="w-3.5 h-3.5 text-[#0284C7]" weight="BoldDuotone" />
                    ) : (
                      <ReceiveIcon className="w-3.5 h-3.5 text-[#0D9488]" weight="BoldDuotone" />
                    )}
                    <span>{peso(amount)}</span>
                    {note && <span className="text-[#64748B] font-normal">· {note}</span>}
                  </span>
                </div>

                <TapatCard3D
                  handle={cardHandle}
                  litPads={dragging ? 6 : 3}
                  nfcActive={dragging}
                  badge={isSend ? "OUTGOING PACKET" : "SENDER CARD"}
                  interactive={false}
                  onClick={triggerTransfer}
                />
              </motion.div>
            </motion.div>
          )}

          {phase === "transferring" && (
            <motion.div
              key="transferring"
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0 }}
              className="w-full flex flex-col items-center"
            >
              {/* Animated data pulse traveling upward from coupled card into reader */}
              <div className="relative h-7 flex items-center justify-center mb-1">
                {[0, 0.35].map((d) => (
                  <motion.span
                    key={d}
                    animate={{ y: [10, -18], opacity: [0, 1, 0], scale: [0.8, 1.1, 0.8] }}
                    transition={{ duration: 0.9, delay: d, repeat: Infinity, ease: "easeOut" }}
                    className="absolute w-2.5 h-2.5 rounded-full bg-gradient-to-t from-[#0284C7] to-[#2DD4BF]"
                  />
                ))}
              </div>

              <div className="w-full max-w-[264px] py-2 px-1 mb-3">
                <TapatCard3D
                  handle={cardHandle}
                  litPads={6}
                  nfcActive
                  armed
                  compact
                  badge="TRANSMITTING"
                  interactive={false}
                />
              </div>

              {/* Clean 3-item packet stream */}
              <div className="w-full glass !rounded-[22px] divide-y divide-[#0F172A]/[0.06]">
                {packets.map((pkt, i) => {
                  const active = packetIdx > i;
                  return (
                    <div key={pkt.k} className="flex items-center justify-between gap-3 px-4 py-2.5">
                      <div className="min-w-0">
                        <p className="text-[10.5px] text-[#64748B]" style={{ fontWeight: 600 }}>{pkt.k}</p>
                        <p className="font-mono-ui text-[11.5px] text-[#0B1220] truncate" style={{ fontWeight: 700 }}>
                          {pkt.v}
                        </p>
                      </div>
                      <CheckCircle
                        className={`w-5 h-5 flex-shrink-0 transition-colors ${
                          active ? "text-[#0D9488]" : "text-[#CBD5E1]"
                        }`}
                        weight={active ? "BoldDuotone" : "Linear"}
                      />
                    </div>
                  );
                })}
              </div>
            </motion.div>
          )}

          {phase === "done" && (
            <motion.div
              key="done"
              initial={{ opacity: 0, scale: 0.95 }}
              animate={{ opacity: 1, scale: 1 }}
              transition={{ type: "spring", stiffness: 260, damping: 22 }}
              className="w-full"
            >
              <div className="glass !rounded-[26px] p-5 text-center mb-4">
                <div className="w-14 h-14 mx-auto rounded-full bg-[#CCFBF1] text-[#0D9488] flex items-center justify-center mb-3">
                  <CheckCircle className="w-8 h-8" weight="BoldDuotone" />
                </div>
                <p className="text-[#5B6B7C] text-[12px]" style={{ fontWeight: 600 }}>
                  {isSend ? `Sent to ${counterparty}` : `Received from ${cardHandle}`}
                </p>
                <p
                  className={`text-[32px] leading-tight mt-1 tracking-[-0.03em] ${
                    isSend ? "text-[#0B1220]" : "text-[#0D9488]"
                  }`}
                  style={{ fontWeight: 800 }}
                >
                  {isSend ? "-" : "+"}
                  {peso(amount)}
                </p>
                {note && (
                  <p className="text-[#475569] text-[12px] mt-1">"{note}"</p>
                )}
                <div className="mt-4 pt-3 border-t border-[#0F172A]/[0.06] flex items-center justify-between text-[11px]">
                  <span className="text-[#64748B]" style={{ fontWeight: 600 }}>Turing MAC</span>
                  <span className="font-mono-ui text-[#0D9488]" style={{ fontWeight: 700 }}>{mac} · 0x9000</span>
                </div>
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      {/* Bottom CTA */}
      {phase === "ready" ? (
        <Btn className="w-full" onClick={triggerTransfer}>
          <Nfc className="w-4 h-4" weight="BoldDuotone" />
          {isSend ? "Tap Card to Send" : "Tap Sender Card to Receive"}
        </Btn>
      ) : phase === "done" ? (
        <Btn className="w-full" onClick={onComplete}>
          Done
        </Btn>
      ) : (
        <Btn variant="glass" className="w-full" onClick={onCancel}>
          Cancel
        </Btn>
      )}
    </motion.div>
  );
}

function Unlock({ next }: { next?: any }) {
  const { close, arm, open, say, user } = useApp();
  const [pin, setPin] = useState("");
  const [activating, setActivating] = useState<null | "nfc" | "pin">(null);
  const timerRef = useRef<number | null>(null);
  const handle = user?.handle || ("@" + (user?.email.split("@")[0] || (user?.name.split(" ")[0] ?? "maria").toLowerCase()));

  useEffect(() => {
    return () => {
      if (timerRef.current !== null) {
        window.clearTimeout(timerRef.current);
      }
    };
  }, []);

  const triggerActivate = (method: "nfc" | "pin") => {
    if (activating) return;
    setActivating(method);
    timerRef.current = window.setTimeout(() => {
      timerRef.current = null;
      arm();
      say("Tapat Live · Ready for 5 minutes");
      next ? open(next) : close();
    }, method === "nfc" ? 520 : 380);
  };

  return (
    <Sheet title="Activate Tapat" onClose={close}>
      <div className="relative max-w-[244px] mx-auto py-2 mb-1">
        {!activating && (
          <motion.span
            animate={{ scale: [0.96, 1.07, 0.96], opacity: [0.35, 0.7, 0.35] }}
            transition={{ duration: 2.4, repeat: Infinity, ease: "easeInOut" }}
            className="absolute inset-x-3 inset-y-3 rounded-[26px] border border-[#14B8A6]/35 pointer-events-none"
          />
        )}
        <TapatCard3D
          handle={handle}
          litPads={activating ? 6 : Math.min(6, pin.length)}
          nfcActive={true}
          armed={activating !== null}
          badge={activating ? "READY · TAPAT LIVE" : "WAITING FOR TAP"}
          compact
          floating={!activating}
          interactive={false}
          onClick={() => triggerActivate("nfc")}
        />
      </div>

      <div className="flex flex-col items-center gap-1 mb-1">
        <button
          type="button"
          onClick={() => triggerActivate("nfc")}
          className="inline-flex items-center gap-2 px-3 py-1 rounded-full text-[#0D9488] hover:bg-[#CCFBF1]/45 transition text-[12px]"
          style={{ fontWeight: 600 }}
        >
          <span className="w-2 h-2 rounded-full bg-[#14B8A6] animate-pulse" />
          <Nfc className="w-4 h-4" weight="Bold" />
          <span>
            {activating === "nfc"
              ? "Card tapped · Activating…"
              : activating === "pin"
              ? "PIN verified · Activating…"
              : "Card waiting to be tapped"}
          </span>
        </button>
        <p className="text-[#5B6B7C] text-[11.5px] text-center">
          Tap your JCOP4 card or enter any 6-digit PIN below.
        </p>
      </div>

      <PinDots n={activating ? 6 : pin.length} max={6} />
      <Numpad
        value={pin}
        max={6}
        onChange={(v) => {
          if (activating) return;
          setPin(v);
          if (v.length === 6) triggerActivate("pin");
        }}
      />
    </Sheet>
  );
}

function Pay({ amount, title, sare }: { amount: number; title: string; sare?: boolean }) {
  const { close, balance, setBalance, addTxn, setCart, say } = useApp();
  return (
    <NfcTap
      title={`Pay ${peso(amount)}`}
      apdu={["SELECT 0xA4 · AID F07461706174616E0101", "TPT4 handshake", "INTERNAL AUTHENTICATE 0x88", "Turing MAC verify"]}
      onCancel={close}
      onSuccess={() => {
        if (amount > balance) {
          say("Insufficient balance");
          close();
          return;
        }
        setBalance(balance - amount);
        addTxn({ title, sub: "Just now", amount: -amount, kind: sare ? "sare" : "nfc" });
        if (sare) setCart({});
        close();
      }}
      successNode={
        <div className="glass !rounded-[22px] p-4 text-center">
          <p className="text-[#5B6B7C] text-[11px]" style={{ fontWeight: 600 }}>{title}</p>
          <p className="text-[#0B1220] text-[28px]" style={{ fontWeight: 800 }}>{peso(amount)}</p>
          <p className="font-mono-ui text-[11px] text-[#0D9488] mt-1" style={{ fontWeight: 700 }}>TM•8F2A•9000 · MAC verified</p>
        </div>
      }
    />
  );
}

function CashIn() {
  const { close, balance, setBalance, addTxn, say } = useApp();
  const [amt, setAmt] = useState(500);
  return (
    <Sheet title="Cash In" onClose={close}>
      <div className="flex gap-2 mb-3">
        {[100, 500, 1000].map((a) => (
          <button
            key={a}
            onClick={() => setAmt(a)}
            className={`flex-1 h-12 rounded-[16px] text-[14px] border transition ${
              amt === a ? "bg-[#CCFBF1] border-[#14B8A6]/40 text-[#0F766E]" : "bg-[#EEF4F6] border-transparent text-[#475569]"
            }`}
            style={{ fontWeight: 700 }}
          >
            ₱{a.toLocaleString()}
          </button>
        ))}
      </div>
      <Field label="Custom amount (₱)" type="number" value={amt} onChange={(e) => setAmt(Number(e.target.value))} />
      <SlideToConfirm
        label={`Slide to Cash In ${amt > 0 ? peso(amt) : ""}`}
        disabled={amt <= 0}
        onConfirm={() => {
          setBalance(balance + amt);
          addTxn({ title: "Cash In · Partner Outlet", sub: "Just now", amount: amt, kind: "cashin" });
          say(`${peso(amt)} added`);
          close();
        }}
      />
    </Sheet>
  );
}

function Send() {
  const { close, balance, setBalance, addTxn, say, user } = useApp();
  const [to, setTo] = useState("Nearby NFC");
  const [amt, setAmt] = useState("250");
  const [note, setNote] = useState("Lunch");
  const [stage, setStage] = useState(false);

  const n = Number(amt);
  const myHandle = user?.handle || ("@" + (user?.email.split("@")[0] || (user?.name.split(" ")[0] ?? "maria").toLowerCase()));
  const presets = [100, 250, 500, 1000];
  const recipients = ["Nearby NFC", "@andres", "@juan"];
  const notes = ["Lunch", "Pamasahe", "Split bill"];

  if (stage) {
    return (
      <NfcCardTransferStage
        mode="send"
        cardHandle={myHandle}
        cardUid="04:7A…01"
        counterparty={to.trim() || "Nearby NFC"}
        amount={n}
        note={note.trim() || undefined}
        onCancel={close}
        onComplete={() => {
          if (n > balance) {
            say("Insufficient balance");
            close();
            return;
          }
          const dest = to.trim() || "Nearby NFC";
          setBalance(balance - n);
          addTxn({
            title: "Sent to " + dest,
            sub: note.trim() ? `${note.trim()} · NFC` : "NFC Card Send",
            amount: -n,
            kind: "p2p",
          });
          say(`Sent ${peso(n)} via NFC`);
          close();
        }}
      />
    );
  }

  return (
    <Sheet title="Send via NFC Card" onClose={close} tall>
      {/* Amount hero */}
      <div className="text-center py-2 mb-3">
        <p className="text-[#5B6B7C] text-[11px]" style={{ fontWeight: 600 }}>TRANSFER AMOUNT</p>
        <p className="text-[#0B1220] text-[34px] leading-tight tracking-[-0.03em]" style={{ fontWeight: 800 }}>
          {n > 0 ? peso(n) : "₱0.00"}
        </p>
      </div>

      {/* Quick amount chips */}
      <div className="grid grid-cols-4 gap-2 mb-3">
        {presets.map((p) => (
          <button
            key={p}
            onClick={() => setAmt(String(p))}
            className={`h-10 rounded-[14px] text-[13px] border transition ${
              n === p ? "bg-[#E0F2FE] border-[#0EA5E9]/40 text-[#0369A1]" : "bg-[#EEF4F6] border-transparent text-[#475569]"
            }`}
            style={{ fontWeight: 700 }}
          >
            ₱{p}
          </button>
        ))}
      </div>

      <Field label="Custom amount (₱)" type="number" placeholder="0.00" value={amt} onChange={(e) => setAmt(e.target.value)} />

      {/* Receiver chips */}
      <p className="text-[#5B6B7C] text-[11px] mb-1.5 ml-1" style={{ fontWeight: 600 }}>Receiver</p>
      <div className="flex gap-1.5 mb-2.5 overflow-x-auto no-scrollbar">
        {recipients.map((r) => (
          <button
            key={r}
            onClick={() => setTo(r)}
            className={`px-3 h-8 rounded-full text-[12px] flex-shrink-0 border transition ${
              to === r ? "bg-[#0B1220] border-[#0B1220] text-white" : "bg-white border-[#0F172A]/[0.07] text-[#475569]"
            }`}
            style={{ fontWeight: 600 }}
          >
            {r}
          </button>
        ))}
      </div>
      <Field label="Or enter @handle / email" placeholder="@andres or juan@email.com" value={to} onChange={(e) => setTo(e.target.value)} />

      {/* Note chips */}
      <div className="flex gap-1.5 mb-2.5 overflow-x-auto no-scrollbar">
        {notes.map((label) => (
          <button
            key={label}
            onClick={() => setNote(label)}
            className={`px-3 h-7 rounded-full text-[11px] flex-shrink-0 transition ${
              note === label ? "bg-[#CCFBF1] text-[#0F766E]" : "bg-[#EEF4F6] text-[#5B6B7C]"
            }`}
            style={{ fontWeight: 600 }}
          >
            {label}
          </button>
        ))}
      </div>
      <Field label="Note (optional)" placeholder="Pamasahe" value={note} onChange={(e) => setNote(e.target.value)} />

      <div className="glass-tint !rounded-[18px] px-3.5 py-2.5 mb-4 flex items-center justify-between text-[11.5px]">
        <span className="text-[#475569]" style={{ fontWeight: 600 }}>Packet: {myHandle} → {to || "Nearby NFC"}</span>
        <span className="text-[#0284C7] font-mono-ui" style={{ fontWeight: 700 }}>{n > 0 ? peso(n) : "₱0.00"}</span>
      </div>

      <Btn className="w-full" disabled={!(n > 0) || n > balance} onClick={() => setStage(true)}>
        <Nfc className="w-4 h-4" weight="BoldDuotone" />
        Prepare Card to Send
      </Btn>
      {n > balance && <p className="text-[#DC2626] text-[12px] text-center mt-2">Amount exceeds balance</p>}
    </Sheet>
  );
}

function Receive() {
  const { close, balance, setBalance, addTxn, say, user } = useApp();
  const [mode, setMode] = useState<"set" | "open">("set");
  const [amt, setAmt] = useState("250");
  const [note, setNote] = useState("Coffee");
  const [stage, setStage] = useState(false);

  const myHandle = user?.handle || ("@" + (user?.email.split("@")[0] || (user?.name.split(" ")[0] ?? "maria").toLowerCase()));
  const effectiveAmt = mode === "open" ? 350 : Number(amt);
  const effectiveNote = mode === "open" ? "Dinner split" : note.trim();
  const presets = [100, 250, 500, 1000];

  if (stage) {
    return (
      <NfcCardTransferStage
        mode="receive"
        cardHandle="@andres"
        cardUid="04:5C…02"
        counterparty={`${myHandle} · Wallet Reader`}
        amount={effectiveAmt}
        note={effectiveNote || undefined}
        mac="TM•9C14•9000"
        onCancel={close}
        onComplete={() => {
          setBalance(balance + effectiveAmt);
          addTxn({
            title: "From @andres",
            sub: effectiveNote ? `${effectiveNote} · NFC` : "NFC Card Receive",
            amount: effectiveAmt,
            kind: "p2p",
          });
          say(`Received ${peso(effectiveAmt)} via NFC`);
          close();
        }}
      />
    );
  }

  return (
    <Sheet title="Receive via NFC Card" onClose={close}>
      {/* Mode toggle */}
      <div className="flex gap-1 bg-[#E5EFF3] rounded-[14px] p-1 mb-4">
        {[
          { k: "set", l: "Set Amount" },
          { k: "open", l: "Open Amount" },
        ].map((item) => (
          <button
            key={item.k}
            onClick={() => setMode(item.k as "set" | "open")}
            className={`flex-1 h-9 rounded-[11px] text-[12.5px] transition ${
              mode === item.k ? "bg-white text-[#0D9488] shadow-xs" : "text-[#5B6B7C]"
            }`}
            style={{ fontWeight: 700 }}
          >
            {item.l}
          </button>
        ))}
      </div>

      {mode === "set" ? (
        <>
          <div className="text-center py-1 mb-3">
            <p className="text-[#5B6B7C] text-[11px]" style={{ fontWeight: 600 }}>REQUESTED AMOUNT</p>
            <p className="text-[#0D9488] text-[34px] leading-tight tracking-[-0.03em]" style={{ fontWeight: 800 }}>
              {Number(amt) > 0 ? peso(Number(amt)) : "₱0.00"}
            </p>
          </div>
          <div className="grid grid-cols-4 gap-2 mb-3">
            {presets.map((p) => (
              <button
                key={p}
                onClick={() => setAmt(String(p))}
                className={`h-10 rounded-[14px] text-[13px] border transition ${
                  Number(amt) === p ? "bg-[#CCFBF1] border-[#14B8A6]/40 text-[#0F766E]" : "bg-[#EEF4F6] border-transparent text-[#475569]"
                }`}
                style={{ fontWeight: 700 }}
              >
                ₱{p}
              </button>
            ))}
          </div>
          <Field label="Custom amount (₱)" type="number" placeholder="0.00" value={amt} onChange={(e) => setAmt(e.target.value)} />
          <Field label="Note (optional)" placeholder="Coffee" value={note} onChange={(e) => setNote(e.target.value)} />
        </>
      ) : (
        <div className="glass-tint !rounded-[22px] p-4 mb-4">
          <p className="text-[#0B1220] text-[14px]" style={{ fontWeight: 800 }}>Sender chooses amount</p>
          <p className="text-[#475569] text-[12px] mt-1 leading-relaxed">
            Your phone acts as an NFC reader. When the sender taps their JCOP4 card, their card transmits the handle, amount, note, and signed Turing MAC.
          </p>
          <div className="mt-3 pt-2.5 border-t border-[#0F172A]/[0.06] flex items-center justify-between text-[11.5px]">
            <span className="text-[#5B6B7C]">Demo incoming packet</span>
            <span className="font-mono-ui text-[#0D9488]" style={{ fontWeight: 700 }}>@andres · ₱350.00</span>
          </div>
        </div>
      )}

      <div className="flex items-center justify-between px-3 py-2 rounded-[14px] bg-[#EEF4F6] mb-4 text-[11.5px]">
        <span className="text-[#5B6B7C]">Receiving to</span>
        <span className="font-mono-ui text-[#0B1220]" style={{ fontWeight: 700 }}>{myHandle} · HCE Listener</span>
      </div>

      <Btn className="w-full" disabled={mode === "set" && !(effectiveAmt > 0)} onClick={() => setStage(true)}>
        <Nfc className="w-4 h-4" weight="BoldDuotone" />
        Ready to Receive via NFC
      </Btn>
    </Sheet>
  );
}

function QR() {
  const { close, say } = useApp();
  return (
    <Sheet title="Scan QR" onClose={close}>
      <div className="relative h-64 rounded-[24px] bg-[#0B1220] overflow-hidden flex items-center justify-center">
        {[
          "top-4 left-4 border-t-2 border-l-2",
          "top-4 right-4 border-t-2 border-r-2",
          "bottom-4 left-4 border-b-2 border-l-2",
          "bottom-4 right-4 border-b-2 border-r-2",
        ].map((c) => (
          <span key={c} className={`absolute w-8 h-8 border-[#2DD4BF] rounded-sm ${c}`} />
        ))}
        <motion.span animate={{ y: [-90, 90, -90] }} transition={{ duration: 3, repeat: Infinity, ease: "easeInOut" }} className="absolute w-44 h-0.5 bg-[#38BDF8]" />
        <p className="text-sky-100/60 text-[12px]">Align the QR inside the frame</p>
      </div>
      <Btn variant="glass" className="w-full mt-4" onClick={() => { say("Merchant QR detected · Aling Nena's"); close(); }}>
        Simulate scan
      </Btn>
    </Sheet>
  );
}

function Backend() {
  const { close, say } = useApp();
  const [remote, setRemote] = useState(true);
  const [t, setT] = useState<null | number>(null);
  const [p, setP] = useState([true, true, false, true]);
  const [bal, setBal] = useState(5000);
  const [retry, setRetry] = useState(5);
  const labels = ["Require PIN on Email Login", "Strict Card-to-Account UID Binding", "Allow Card Rebind on Signup", "Sync Cardholder Name with Account"];
  return (
    <Sheet title="Account Backend" onClose={close} tall>
      <Toggle on={remote} onChange={setRemote} label="Use Remote Node.js Backend" hint={remote ? "HTTP server" : "Offline local DB"} />
      <div className="flex gap-2 items-end mt-1">
        <div className="flex-1">
          <Field mono label="Backend URL" defaultValue="http://192.168.1.100:4180" disabled={!remote} />
        </div>
        <Btn variant="glass" className="!h-11 mb-3 !px-4" onClick={() => setT(Math.round(18 + Math.random() * 30))}>
          Test
        </Btn>
      </div>
      {t && <p className="font-mono-ui text-[11px] text-[#0D9488] -mt-1 mb-2" style={{ fontWeight: 700 }}>● Connected · {t}ms</p>}
      <div className="divide-y divide-[#0F172A]/[0.07] border-y border-[#0F172A]/[0.07] my-2">
        {labels.map((l, i) => (
          <Toggle key={l} label={l} on={p[i]} onChange={(b) => setP(p.map((x, j) => (j === i ? b : x)))} />
        ))}
      </div>
      <label className="block mt-3 text-[#5B6B7C] text-[12px]">
        Initial wallet balance: <b className="text-[#0B1220]">{peso(bal)}</b>
        <input type="range" min={0} max={20000} step={500} value={bal} onChange={(e) => setBal(+e.target.value)} className="w-full accent-[#0D9488] mt-1" />
      </label>
      <label className="block mt-2 text-[#5B6B7C] text-[12px]">
        Max PIN retries: <b className="text-[#0B1220]">{retry}</b>
        <input type="range" min={3} max={10} value={retry} onChange={(e) => setRetry(+e.target.value)} className="w-full accent-[#0D9488] mt-1" />
      </label>
      <div className="flex gap-2 mt-4">
        <Btn variant="glass" className="flex-1 !text-[12px]" onClick={() => say("Synced 2 local accounts")}>
          Sync Accounts
        </Btn>
        <Btn variant="glass" className="flex-1 !text-[12px]" onClick={() => { setRemote(false); setBal(5000); setRetry(5); }}>
          Reset
        </Btn>
      </div>
      <Btn className="w-full mt-2" onClick={() => { say("Configuration saved"); close(); }}>
        Save Configuration
      </Btn>
    </Sheet>
  );
}

function SecInfo() {
  const { close, open } = useApp();
  const rows = [
    ["SELECT", "0xA4", "Select applet by AID"],
    ["VERIFY", "0x20", "Card PIN check"],
    ["GET CHALLENGE", "0x84", "8-byte nonce"],
    ["INTERNAL AUTH", "0x88", "Turing MAC response"],
    ["STORE DATA", "0xE2", "Write identity / token"],
  ];
  return (
    <Sheet title="JCOP4 Applet Security" onClose={close} tall>
      <p className="text-[#64748B] text-[11px]" style={{ fontWeight: 700 }}>APPLET AID</p>
      <p className="font-mono-ui text-[#0284C7] text-[15px] mb-4" style={{ fontWeight: 700 }}>F07461706174616E0101</p>
      <p className="text-[#64748B] text-[11px] mb-2" style={{ fontWeight: 700 }}>TURING 2-TAPE CIPHER</p>
      <div className="glass-tint !rounded-[20px] p-3 mb-4 font-mono-ui text-[11px] text-[#0B1220]">
        {["TAPE A (key)   ▒▓░▒█▓░░▒▓█", "TAPE B (data)  ░▒█▓▒░▓█░▒▓", "HEAD ► δ(q,a,b) → MAC[8]"].map((l, i) => (
          <p key={i} className={i === 2 ? "text-[#0D9488] mt-1 font-bold" : ""}>{l}</p>
        ))}
      </div>
      <p className="text-[#64748B] text-[11px] mb-2" style={{ fontWeight: 700 }}>ISO-7816 APDU TABLE</p>
      <div className="glass !rounded-[20px] divide-y divide-[#0F172A]/[0.06] mb-4">
        {rows.map(([a, b, c]) => (
          <div key={a} className="flex items-center gap-3 px-3.5 py-2.5">
            <span className="font-mono-ui text-[#0D9488] text-[12px] w-12" style={{ fontWeight: 700 }}>{b}</span>
            <span className="text-[#0B1220] text-[12px] flex-1" style={{ fontWeight: 700 }}>{a}</span>
            <span className="text-[#5B6B7C] text-[11px]">{c}</span>
          </div>
        ))}
      </div>
      <Btn variant="glass" className="w-full" onClick={() => open({ type: "thesis" })}>
        Open thesis security metrics →
      </Btn>
    </Sheet>
  );
}

function Thesis() {
  const { close } = useApp();
  return (
    <motion.div initial={{ x: "100%" }} animate={{ x: 0 }} transition={{ type: "spring", damping: 32, stiffness: 320 }} className="absolute inset-0 z-[60] bg-[#F2F7F9] overflow-y-auto no-scrollbar pt-12">
      <button onClick={close} className="absolute top-12 left-4 z-10 h-8 pl-2 pr-3 rounded-full glass-pill flex items-center gap-1 text-[#0B1220] text-[12px]" style={{ fontWeight: 700 }}>
        <ChevronLeft className="w-4 h-4" weight="Linear" />
        Back
      </button>
      <div className="pt-8 pb-10">
        <SecurityScreen />
      </div>
    </motion.div>
  );
}

function Bind() {
  const { close, say, setRevoked } = useApp();
  return (
    <NfcTap
      title="Tap to bind card"
      apdu={["SELECT 0xA4", "TPT4 handshake", "STORE DATA 0xE2 · CardIdentity", "Lock UID " + UID]}
      onCancel={close}
      doneLabel="Done"
      onSuccess={() => {
        setRevoked(false);
        say("Card provisioned & UID locked");
        close();
      }}
    />
  );
}
function Sync() {
  const { close, say } = useApp();
  return (
    <NfcTap
      title="Tap to sync JCOP4"
      apdu={["SELECT 0xA4", "GET DATA · UID", "STORE DATA 0xE2 · identity", "Signature counter #43"]}
      onCancel={close}
      doneLabel="Done"
      onSuccess={() => {
        say("JCOP4 synced · counter #43");
        close();
      }}
    />
  );
}

export function Overlays() {
  const { overlay: o } = useApp();
  if (!o) return null;
  switch (o.type) {
    case "unlock": return <Unlock next={o.next} />;
    case "pay": return <Pay amount={o.amount} title={o.title} sare={o.sare} />;
    case "cashin": return <CashIn />;
    case "send": return <Send />;
    case "receive": return <Receive />;
    case "qr": return <QR />;
    case "backend": return <Backend />;
    case "secinfo": return <SecInfo />;
    case "thesis": return <Thesis />;
    case "create": return <AddCard />;
    case "bind": return <Bind />;
    case "sync": return <Sync />;
  }
}
