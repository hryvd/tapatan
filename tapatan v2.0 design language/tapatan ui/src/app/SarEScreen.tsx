import { useState } from "react";
import { motion } from "motion/react";
import {
  ShoppingBasket,
  Plus,
  Minus,
  ChevronDown,
  Search,
  MapPin,
  X,
  Check,
  CoffeeCup,
  SnackRing,
  SodaCup,
  Biscuit,
  GrainBag,
  DishPlate,
  NoodleBowl,
  SauceBottle,
  SimLoad,
  UtilityBolt,
  type SolarIconComponent,
} from "./icons";
import { useApp, peso } from "./store";
import { Btn, SlideToConfirm } from "./ui";

export type ProductItem = {
  id: string;
  n: string;
  unit: string;
  icon: SolarIconComponent;
  bg: string;
  fg: string;
  price: number;
  stock: number;
  c: string;
};

export const PRODUCTS: ProductItem[] = [
  { id: "p1", n: "Nescafé 3-in-1", unit: "20g Sachet", icon: CoffeeCup, bg: "bg-[#CCFBF1]", fg: "text-[#0D9488]", price: 9, stock: 40, c: "Snacks & Drinks" },
  { id: "p2", n: "Piattos Cheese", unit: "85g Pack", icon: SnackRing, bg: "bg-[#FEF3C7]", fg: "text-[#D97706]", price: 25, stock: 18, c: "Snacks & Drinks" },
  { id: "p3", n: "Coke Mismo", unit: "295ml Bottle", icon: SodaCup, bg: "bg-[#E0F2FE]", fg: "text-[#0284C7]", price: 22, stock: 6, c: "Snacks & Drinks" },
  { id: "p4", n: "Skyflakes", unit: "10s Pack", icon: Biscuit, bg: "bg-[#CFFAFE]", fg: "text-[#0891B2]", price: 8, stock: 30, c: "Snacks & Drinks" },
  { id: "p5", n: "Jasmine Rice 1kg", unit: "1 kg Sack", icon: GrainBag, bg: "bg-[#D1FAE5]", fg: "text-[#059669]", price: 58, stock: 12, c: "Pantry" },
  { id: "p6", n: "Itlog (6 pcs)", unit: "6 pcs Tray", icon: DishPlate, bg: "bg-[#DBEAFE]", fg: "text-[#1D4ED8]", price: 54, stock: 4, c: "Pantry" },
  { id: "p7", n: "Lucky Me Pancit", unit: "Instant Pack", icon: NoodleBowl, bg: "bg-[#CCFBF1]", fg: "text-[#0F766E]", price: 16, stock: 50, c: "Pantry" },
  { id: "p8", n: "Datu Puti Suka", unit: "385ml Cane", icon: SauceBottle, bg: "bg-[#E0E7FF]", fg: "text-[#4338CA]", price: 19, stock: 14, c: "Pantry" },
  { id: "p9", n: "Globe Load ₱50", unit: "Prepaid eLoad", icon: SimLoad, bg: "bg-[#E0F2FE]", fg: "text-[#0369A1]", price: 50, stock: 99, c: "Load & Bills" },
  { id: "p10", n: "Meralco Bill Pay", unit: "Electric Utility", icon: UtilityBolt, bg: "bg-[#CCFBF1]", fg: "text-[#0D9488]", price: 100, stock: 99, c: "Load & Bills" },
];

const STORES: { n: string; dist: string; m: number; lacks: string[] }[] = [
  { n: "Aling Nena's Sari-Sari", dist: "120 m", m: 120, lacks: ["p9", "p10", "p8"] },
  { n: "Campus Coop", dist: "350 m", m: 350, lacks: ["p6", "p8"] },
  { n: "Tapat Express", dist: "600 m", m: 600, lacks: [] },
  { n: "Mercy Mini Mart", dist: "900 m", m: 900, lacks: ["p1", "p5", "p9"] },
];
const sells = (si: number, id: string) => !STORES[si].lacks.includes(id);

export function SarEScreen() {
  const { cart, setCart, payArmed } = useApp();
  const [store, setStore] = useState(2);
  const [cat, setCat] = useState("All");
  const [menu, setMenu] = useState(false);
  const [q, setQ] = useState("");
  const [finder, setFinder] = useState(false);
  const count = Object.values(cart).reduce((a, b) => a + b, 0);
  const total = Object.entries(cart).reduce((s, [id, n]) => s + (PRODUCTS.find((p) => p.id === id)?.price ?? 0) * n, 0);
  const set = (id: string, d: number) => {
    const n0 = Math.max(0, (cart[id] ?? 0) + d);
    const n = { ...cart, [id]: n0 };
    if (!n0) delete n[id];
    setCart(n);
  };

  const term = q.trim().toLowerCase();
  const visible = PRODUCTS.filter((p) => (cat === "All" || p.c === cat) && (!term || p.n.toLowerCase().includes(term)));

  const fromCart = count > 0;
  const needed = fromCart ? Object.keys(cart) : term ? PRODUCTS.filter((p) => p.n.toLowerCase().includes(term)).map((p) => p.id) : [];
  const ranked = STORES.map((s, i) => {
    const have = needed.filter((id) => sells(i, id));
    const missing = needed.filter((id) => !sells(i, id)).map((id) => PRODUCTS.find((p) => p.id === id)!.n);
    return { ...s, i, have: have.length, full: needed.length > 0 && have.length === needed.length, missing };
  })
    .filter((s) => s.have > 0)
    .sort((a, b) => Number(b.full) - Number(a.full) || b.have - a.have || a.m - b.m);
  const bestFull = ranked.find((s) => s.full);

  return (
    <div className="px-5 pt-2 relative">
      <div className="flex items-center justify-between mb-3">
        <div className="relative">
          <button onClick={() => setMenu(!menu)} className="flex items-center gap-1.5 text-[#0B1220] text-[20px]" style={{ fontWeight: 800 }}>
            {STORES[store].n}
            <ChevronDown className="w-4 h-4 text-[#5B6B7C]" weight="Linear" />
          </button>
          {menu && (
            <div className="absolute z-20 mt-2 glass-strong p-1.5 w-60">
              {STORES.map((s, i) => (
                <button
                  key={s.n}
                  onClick={() => { setStore(i); setMenu(false); }}
                  className={`w-full flex justify-between text-left px-3 py-2 rounded-xl text-[13px] transition ${
                    store === i ? "bg-[#CCFBF1]/60 text-[#0F766E]" : "text-[#0B1220] hover:bg-[#EEF4F6]"
                  }`}
                  style={{ fontWeight: store === i ? 700 : 500 }}
                >
                  <span>{s.n}</span>
                  <span className="text-[#64748B] text-[11px]">{s.dist}</span>
                </button>
              ))}
            </div>
          )}
          <p className="text-[#5B6B7C] text-[12px]">{STORES[store].dist} away</p>
        </div>
        <div className="relative w-11 h-11 rounded-full glass-pill flex items-center justify-center text-[#0B1220]">
          <ShoppingBasket className="w-5 h-5 text-[#0D9488]" weight="Bold" />
          {count > 0 && (
            <span className="absolute -top-1 -right-1 min-w-5 h-5 px-1 rounded-full bg-[#0D9488] text-white text-[11px] flex items-center justify-center shadow-xs" style={{ fontWeight: 800 }}>
              {count}
            </span>
          )}
        </div>
      </div>

      <div className="flex gap-2 mb-3">
        <label className="flex-1 h-11 glass-pill flex items-center gap-2 px-3.5">
          <Search className="w-4 h-4 text-[#64748B]" weight="Linear" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search items" className="flex-1 min-w-0 bg-transparent outline-none text-[#0B1220] text-[14px] placeholder:text-[#94A3B8]" />
          {q && (
            <button aria-label="Clear search" onClick={() => setQ("")} className="text-[#64748B]">
              <X className="w-4 h-4" weight="Linear" />
            </button>
          )}
        </label>
        <Btn className="!h-11 !px-4 !rounded-full !text-[13px]" onClick={() => setFinder(!finder)}>
          <MapPin className="w-4 h-4" weight="Bold" />
          Find store
        </Btn>
      </div>

      {finder && (
        <div className="glass p-3.5 mb-3">
          <p className="text-[#0B1220] text-[13px]" style={{ fontWeight: 700 }}>
            {needed.length === 0 ? "Nearby stores" : fromCart ? `Stores with your ${needed.length} item${needed.length > 1 ? "s" : ""}` : `Stores selling "${q.trim()}"`}
          </p>
          {needed.length === 0 ? (
            <p className="text-[#5B6B7C] text-[12px] mt-1">Add items to your basket or type what you need, and we will find a store that has it.</p>
          ) : ranked.length === 0 ? (
            <p className="text-[#5B6B7C] text-[12px] mt-1">No nearby store has this item.</p>
          ) : (
            <div className="mt-2 space-y-1.5">
              {!bestFull && needed.length > 1 && <p className="text-amber-600 text-[11px]" style={{ fontWeight: 600 }}>No single store has everything. Closest matches:</p>}
              {ranked.map((s) => (
                <button
                  key={s.n}
                  onClick={() => { setStore(s.i); setFinder(false); }}
                  className={`w-full flex items-center gap-3 rounded-[16px] px-3 py-2.5 text-left transition ${
                    store === s.i ? "bg-[#CCFBF1]/70 border border-[#14B8A6]/30" : "bg-[#EEF4F6]/80 hover:bg-[#E4EFF3]"
                  }`}
                >
                  <span className={`w-8 h-8 rounded-full flex items-center justify-center ${s.full ? "bg-[#0D9488] text-white" : "bg-white text-[#5B6B7C]"}`}>
                    {s.full ? <Check className="w-4 h-4" weight="Linear" /> : <MapPin className="w-4 h-4" weight="Bold" />}
                  </span>
                  <span className="flex-1 min-w-0">
                    <span className="block text-[#0B1220] text-[13px] truncate" style={{ fontWeight: 700 }}>{s.n}</span>
                    <span className="block text-[#5B6B7C] text-[11px] truncate">
                      {s.full ? (needed.length > 1 ? "Has all items" : "In stock") : `Missing ${s.missing.join(", ")}`}
                    </span>
                  </span>
                  <span className="text-[#5B6B7C] text-[12px]" style={{ fontWeight: 600 }}>{s.dist}</span>
                </button>
              ))}
            </div>
          )}
        </div>
      )}

      <div className="flex gap-2 mb-4 overflow-x-auto no-scrollbar">
        {["All", "Snacks & Drinks", "Pantry", "Load & Bills"].map((c) => (
          <button
            key={c}
            onClick={() => setCat(c)}
            className={`px-3.5 h-8 rounded-full text-[12px] flex-shrink-0 transition ${
              cat === c ? "bg-[#0B1220] text-white" : "text-[#5B6B7C] bg-white border border-[#0F172A]/[0.06]"
            }`}
            style={{ fontWeight: 600 }}
          >
            {c}
          </button>
        ))}
      </div>

      {visible.length === 0 && <p className="text-[#64748B] text-[13px] text-center py-10">No items match "{q}"</p>}
      <div className="grid grid-cols-2 gap-3 pb-6">
        {visible.map((p) => {
          const n = cart[p.id] ?? 0;
          const here = sells(store, p.id);
          const Icon = p.icon;
          return (
            <div key={p.id} className={`glass p-3 flex flex-col ${here ? "" : "opacity-55"}`}>
              <div className="h-[84px] rounded-[18px] bg-gradient-to-br from-[#F4F9FB] to-[#E9F3F6] flex items-center justify-center relative">
                <span className={`w-12 h-12 rounded-[16px] ${p.bg} ${p.fg} shadow-xs flex items-center justify-center`}>
                  <Icon weight="Bold" className="w-6 h-6" />
                </span>
                {!here && (
                  <span className="absolute top-1.5 right-1.5 text-[9px] px-1.5 py-0.5 rounded-full bg-white text-[#475569] border border-[#0F172A]/[0.06]" style={{ fontWeight: 700 }}>
                    Not sold
                  </span>
                )}
                {here && p.stock < 8 && (
                  <span className="absolute top-1.5 right-1.5 text-[9px] px-1.5 py-0.5 rounded-full bg-amber-100 text-amber-700" style={{ fontWeight: 700 }}>
                    {p.stock} left
                  </span>
                )}
              </div>
              <p className="text-[#0B1220] text-[13px] mt-2 truncate" style={{ fontWeight: 700 }}>{p.n}</p>
              <p className="text-[#64748B] text-[10.5px] leading-tight truncate">{p.unit}</p>
              <div className="flex items-center justify-between mt-2">
                <span className="text-[#0D9488] text-[14px]" style={{ fontWeight: 800 }}>{peso(p.price)}</span>
                {n === 0 ? (
                  <motion.button whileTap={{ scale: 0.9 }} onClick={() => set(p.id, 1)} className="h-8 px-3 rounded-full btn-liquid text-white text-[12px] flex items-center gap-1" style={{ fontWeight: 700 }}>
                    <Plus className="w-3.5 h-3.5" weight="Linear" />
                    Add
                  </motion.button>
                ) : (
                  <span className="flex items-center gap-1.5 bg-[#EEF4F6] border border-[#0F172A]/[0.06] rounded-full h-8 px-1">
                    <button aria-label="Remove one" onClick={() => set(p.id, -1)} className="w-6 h-6 flex items-center justify-center text-[#0B1220]">
                      <Minus className="w-3.5 h-3.5" weight="Linear" />
                    </button>
                    <span className="text-[#0B1220] text-[12px] w-3 text-center" style={{ fontWeight: 700 }}>{n}</span>
                    <button aria-label="Add one" onClick={() => p.stock > n && set(p.id, 1)} className="w-6 h-6 flex items-center justify-center text-[#0B1220]">
                      <Plus className="w-3.5 h-3.5" weight="Linear" />
                    </button>
                  </span>
                )}
              </div>
            </div>
          );
        })}
      </div>

      {count > 0 && (
        <motion.div
          initial={{ y: 24, opacity: 0 }}
          animate={{ y: 0, opacity: 1 }}
          className="sticky bottom-[84px] z-20 mt-2 glass-strong !rounded-[26px] p-3.5 space-y-2.5"
        >
          <div className="flex items-center justify-between gap-2 px-0.5">
            <div className="min-w-0">
              <p className="text-[#5B6B7C] text-[11px] truncate" style={{ fontWeight: 600 }}>
                {count} item{count > 1 ? "s" : ""} · {STORES[store].n}
              </p>
              <p className="text-[#0B1220] text-[18px] leading-tight" style={{ fontWeight: 800 }}>
                {peso(total)}
              </p>
            </div>
            <button
              type="button"
              onClick={() => setCart({})}
              className="px-3 py-1 rounded-full bg-[#EEF4F6] hover:bg-[#E2EEF2] text-[#5B6B7C] text-[11px] transition"
              style={{ fontWeight: 700 }}
            >
              Clear
            </button>
          </div>
          <SlideToConfirm
            label={`Slide to Pay ${peso(total)}`}
            onConfirm={() => payArmed(total, STORES[store].n, true)}
          />
        </motion.div>
      )}
    </div>
  );
}
