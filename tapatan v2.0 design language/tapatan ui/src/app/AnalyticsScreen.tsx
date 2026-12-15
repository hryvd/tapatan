import { useState } from "react";
import { peso } from "./store";
import { BarChart, Bar, XAxis, Tooltip, ResponsiveContainer } from "recharts";
import { ArrowDownLeft, ArrowUpRight, TrendingUp } from "./icons";

const DATA: Record<string, { n: string; inc: number; spend: number }[]> = {
  "7 Days": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].map((n, i) => ({
    n,
    inc: [0, 500, 0, 1000, 0, 250, 0][i],
    spend: [145, 88, 210, 13, 330, 175, 96][i],
  })),
  "30 Days": ["W1", "W2", "W3", "W4"].map((n, i) => ({
    n,
    inc: [1500, 800, 2500, 1750][i],
    spend: [920, 1240, 780, 1105][i],
  })),
  Year: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug"].map((n, i) => ({
    n,
    inc: [5200, 4800, 6100, 5500, 7000, 6400, 5900, 6800][i],
    spend: [3900, 4100, 4600, 3800, 5200, 4700, 4400, 5100][i],
  })),
};

const CATS = [
  { name: "Food & Sar-E", pct: 46, bg: "bg-[#CCFBF1]/80", fg: "text-[#0F766E]", bar: "#0D9488" },
  { name: "Transit", pct: 22, bg: "bg-[#E0F2FE]/85", fg: "text-[#0369A1]", bar: "#0284C7" },
  { name: "Utilities", pct: 20, bg: "bg-[#CFFAFE]/85", fg: "text-[#0E7490]", bar: "#06B6D4" },
  { name: "Transfers", pct: 12, bg: "bg-[#EEF4F8]", fg: "text-[#334155]", bar: "#38BDF8" },
];

export function AnalyticsScreen() {
  const [tf, setTf] = useState("7 Days");
  const inc = DATA[tf].reduce((a, d) => a + d.inc, 0);
  const spend = DATA[tf].reduce((a, d) => a + d.spend, 0);
  const net = inc - spend;

  return (
    <div className="px-5 pt-2">
      <div className="flex items-center justify-between mb-3">
        <div>
          <h1 className="text-[#0B1220] text-[24px] leading-tight" style={{ fontWeight: 800 }}>
            Insights
          </h1>
          <p className="text-[#5B6B7C] text-[12px]">Cashflow &amp; Sar-E allocation</p>
        </div>
        <span className="w-10 h-10 rounded-full glass-pill flex items-center justify-center text-[#0D9488]">
          <TrendingUp className="w-5 h-5" weight="BoldDuotone" />
        </span>
      </div>

      {/* Timeframe selector */}
      <div className="flex gap-1 bg-[#E5EFF3] rounded-[16px] p-1 mb-4">
        {Object.keys(DATA).map((k) => (
          <button
            key={k}
            onClick={() => setTf(k)}
            className={`flex-1 h-9 rounded-[12px] text-[12.5px] transition ${
              tf === k ? "bg-white text-[#0B1220] shadow-xs" : "text-[#5B6B7C]"
            }`}
            style={{ fontWeight: 700 }}
          >
            {k}
          </button>
        ))}
      </div>

      {/* Net Summary Hero Card (inspired by Richual Insights) */}
      <div className="glass p-4 mb-4">
        <div className="flex items-center justify-between mb-1">
          <span className="text-[#5B6B7C] text-[12px]" style={{ fontWeight: 600 }}>Net Cashflow ({tf})</span>
          <span className={`text-[11px] px-2 py-0.5 rounded-full ${net >= 0 ? "bg-[#CCFBF1] text-[#0F766E]" : "bg-[#E0F2FE] text-[#0369A1]"}`} style={{ fontWeight: 700 }}>
            {net >= 0 ? "+" : ""}{peso(net)}
          </span>
        </div>
        <p className="text-[#0B1220] text-[28px] tracking-[-0.03em]" style={{ fontWeight: 800 }}>
          {peso(inc)}
        </p>
        <div className="grid grid-cols-2 gap-2.5 mt-3">
          <div className="rounded-[16px] bg-[#CCFBF1]/55 p-3">
            <div className="flex items-center gap-1.5 text-[#0F766E] text-[11px]" style={{ fontWeight: 600 }}>
              <ArrowDownLeft className="w-3.5 h-3.5" weight="Linear" />
              Income
            </div>
            <p className="text-[#0B1220] text-[17px] mt-0.5" style={{ fontWeight: 800 }}>{peso(inc)}</p>
          </div>
          <div className="rounded-[16px] bg-[#E0F2FE]/65 p-3">
            <div className="flex items-center gap-1.5 text-[#0369A1] text-[11px]" style={{ fontWeight: 600 }}>
              <ArrowUpRight className="w-3.5 h-3.5" weight="Linear" />
              Spent
            </div>
            <p className="text-[#0B1220] text-[17px] mt-0.5" style={{ fontWeight: 800 }}>{peso(spend)}</p>
          </div>
        </div>
      </div>

      {/* Income vs. Spend Chart */}
      <div className="glass p-4 mb-4">
        <div className="flex items-center justify-between mb-3">
          <p className="text-[#0B1220] text-[14px]" style={{ fontWeight: 800 }}>Income vs. spend</p>
          <span className="flex gap-3 text-[11px] text-[#5B6B7C]" style={{ fontWeight: 600 }}>
            <span className="flex items-center gap-1.5"><i className="w-2 h-2 rounded-full bg-[#14B8A6]" />Income</span>
            <span className="flex items-center gap-1.5"><i className="w-2 h-2 rounded-full bg-[#0284C7]" />Spend</span>
          </span>
        </div>
        <div className="h-48">
          <ResponsiveContainer width="100%" height="100%">
            <BarChart key={tf} data={DATA[tf]} barGap={3} barCategoryGap="22%" margin={{ left: 0, right: 0, top: 6, bottom: 0 }}>
              <XAxis dataKey="n" interval={0} tick={{ fill: "#64748B", fontSize: 11 }} axisLine={false} tickLine={false} />
              <Tooltip
                cursor={{ fill: "rgba(14,165,233,0.08)", radius: 8 }}
                formatter={(v: number) => peso(v)}
                contentStyle={{
                  background: "#FFFFFF",
                  border: "1px solid rgba(14,56,78,0.08)",
                  borderRadius: 14,
                  color: "#0B1220",
                  fontSize: 12,
                  boxShadow: "0 10px 24px rgba(12,42,64,0.12)",
                }}
                itemStyle={{ color: "#0B1220", fontWeight: 600 }}
                labelStyle={{ color: "#64748B", fontWeight: 600 }}
              />
              <Bar dataKey="inc" name="Income" fill="#14B8A6" radius={[6, 6, 6, 6]} maxBarSize={14} />
              <Bar dataKey="spend" name="Spend" fill="#0284C7" radius={[6, 6, 6, 6]} maxBarSize={14} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      </div>

      {/* Category Allocation Bento Grid (inspired by Insights reference!) */}
      <div className="glass p-4 mb-4">
        <p className="text-[#0B1220] text-[14px]" style={{ fontWeight: 800 }}>Category allocation</p>
        <p className="text-[#5B6B7C] text-[11.5px] mb-3">Where your wallet balance goes</p>
        <div className="grid grid-cols-12 gap-2.5 mb-4">
          {CATS.map((c, idx) => (
            <div
              key={c.name}
              className={`${idx === 0 ? "col-span-7" : idx === 1 ? "col-span-5" : idx === 2 ? "col-span-7" : "col-span-5"} ${c.bg} rounded-[20px] p-3.5 flex flex-col justify-between min-h-[96px]`}
            >
              <div>
                <p className="text-[#0B1220] text-[12px]" style={{ fontWeight: 700 }}>{c.name}</p>
                <p className="text-[#5B6B7C] text-[10.5px] mt-0.5">{peso((spend * c.pct) / 100)}</p>
              </div>
              <p className={`${c.fg} text-[24px] leading-none mt-2`} style={{ fontWeight: 800 }}>
                {c.pct}%
              </p>
            </div>
          ))}
        </div>

        <div className="space-y-2.5">
          {CATS.map((c) => (
            <div key={c.name}>
              <div className="flex justify-between text-[11.5px] text-[#475569] mb-1">
                <span style={{ fontWeight: 600 }}>{c.name}</span>
                <span className="text-[#0B1220]" style={{ fontWeight: 700 }}>{c.pct}%</span>
              </div>
              <div className="h-1.5 rounded-full bg-[#E5EFF3]">
                <div className="h-full rounded-full" style={{ width: `${Math.min(100, c.pct * 2)}%`, background: c.bar }} />
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
