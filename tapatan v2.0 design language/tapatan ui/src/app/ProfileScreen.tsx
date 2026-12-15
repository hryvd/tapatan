import { useState } from "react";
import {
  ShieldCheck,
  Server,
  RefreshCw,
  OctagonAlert,
  LogOut,
  Pencil,
  ChevronRight,
  FlaskConical,
} from "./icons";
import { useApp } from "./store";
import { Btn, HoldButton, Sheet, Field } from "./ui";

export function ProfileScreen() {
  const { user, open, signOut, revoked, setRevoked, say } = useApp();
  const [dlg, setDlg] = useState(false);
  const [edit, setEdit] = useState(false);
  const [name, setName] = useState(user?.name ?? "");
  const rows = [
    { i: ShieldCheck, l: "Card security", tone: "bg-[#CCFBF1] text-[#0D9488]", fn: () => open({ type: "secinfo" }) },
    { i: FlaskConical, l: "Thesis security metrics", tone: "bg-[#E0F2FE] text-[#0284C7]", fn: () => open({ type: "thesis" }) },
    { i: Server, l: "Account settings", tone: "bg-[#CFFAFE] text-[#0891B2]", fn: () => open({ type: "backend" }) },
    { i: RefreshCw, l: "Re-sync card", tone: "bg-[#DBEAFE] text-[#1D4ED8]", fn: () => open({ type: "bind" }) },
  ];

  return (
    <div className="px-5 pt-2">
      <h1 className="text-[#0B1220] text-[24px] mb-3" style={{ fontWeight: 800 }}>
        Profile
      </h1>
      <div className="glass-tint p-4 flex items-center gap-3.5 mb-4">
        <span className="w-16 h-16 rounded-full btn-liquid text-white text-xl flex items-center justify-center flex-shrink-0" style={{ fontWeight: 800 }}>
          {name.split(" ").map((w) => w[0]).slice(0, 2).join("")}
        </span>
        <div className="flex-1 min-w-0">
          <p className="text-[#0B1220] text-[17px] truncate" style={{ fontWeight: 800 }}>{name}</p>
          <p className="text-[#5B6B7C] text-[12px] truncate">{user?.email}</p>
        </div>
        <button aria-label="Edit name" onClick={() => setEdit(true)} className="w-9 h-9 rounded-full glass-pill flex items-center justify-center text-[#0B1220]">
          <Pencil className="w-4 h-4" weight="BoldDuotone" />
        </button>
      </div>

      {revoked && (
        <div className="flex items-center justify-between gap-3 text-red-700 text-[12px] bg-red-50 border border-red-200 rounded-2xl p-3 mb-4">
          <span style={{ fontWeight: 600 }}>This card is revoked. Payments are blocked until you re-provision.</span>
          <button
            type="button"
            onClick={() => open({ type: "bind" })}
            className="px-3 py-1.5 rounded-full bg-red-600 text-white text-[11px] flex-shrink-0 hover:bg-red-700 transition"
            style={{ fontWeight: 700 }}
          >
            Re-provision
          </button>
        </div>
      )}

      <p className="text-[#64748B] text-[11px] mb-2 ml-1 tracking-wider" style={{ fontWeight: 700 }}>
        SECURITY
      </p>
      <div className="glass divide-y divide-[#0F172A]/[0.06] mb-4">
        {rows.map(({ i: I, l, tone, fn }) => (
          <button key={l} onClick={fn} className="w-full flex items-center gap-3 px-4 py-3.5 text-left hover:bg-[#F8FBFC]/70 first:rounded-t-[26px] transition">
            <span className={`w-9 h-9 rounded-[12px] flex items-center justify-center ${tone}`}>
              <I className="w-[18px] h-[18px]" weight="BoldDuotone" />
            </span>
            <span className="flex-1">
              <span className="block text-[#0B1220] text-[13.5px]" style={{ fontWeight: 700 }}>{l}</span>
            </span>
            <ChevronRight className="w-4 h-4 text-[#94A3B8]" weight="Linear" />
          </button>
        ))}
        <button onClick={() => setDlg(true)} className="w-full flex items-center gap-3 px-4 py-3.5 text-left hover:bg-red-50/40 rounded-b-[26px] transition">
          <span className="w-9 h-9 rounded-[12px] bg-red-50 text-[#DC2626] flex items-center justify-center">
            <OctagonAlert className="w-[18px] h-[18px]" weight="BoldDuotone" />
          </span>
          <span className="flex-1 text-[#DC2626] text-[13.5px]" style={{ fontWeight: 700 }}>
            Report lost card
          </span>
        </button>
      </div>

      <HoldButton
        variant="glass"
        holdMs={800}
        className="w-full"
        onConfirm={signOut}
        onShortTap={() => say("Press & hold to sign out")}
      >
        <LogOut className="w-4 h-4" weight="Bold" />
        Hold to Sign Out
      </HoldButton>

      {dlg && (
        <Sheet title="Revoke this card?" onClose={() => setDlg(false)}>
          <p className="text-[#5B6B7C] text-[13px] mb-4">This card will no longer be able to authorize payments.</p>
          <div className="flex gap-2">
            <Btn variant="glass" className="flex-1" onClick={() => setDlg(false)}>
              Cancel
            </Btn>
            <HoldButton
              variant="danger"
              holdMs={1100}
              className="flex-1"
              onConfirm={() => {
                setRevoked(true);
                setDlg(false);
                say("Card revoked");
              }}
              onShortTap={() => say("Press & hold to confirm revoke")}
            >
              Hold to Revoke
            </HoldButton>
          </div>
        </Sheet>
      )}
      {edit && (
        <Sheet title="Edit name" onClose={() => setEdit(false)}>
          <Field label="Full name" value={name} onChange={(e) => setName(e.target.value)} />
          <Btn className="w-full" onClick={() => { setEdit(false); say("Name updated"); }}>
            Save
          </Btn>
        </Sheet>
      )}
    </div>
  );
}
