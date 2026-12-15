import { motion, AnimatePresence, LayoutGroup } from "motion/react";
import { Home, CreditCard, Store, BarChart2, User } from "./icons";
import { Provider, useApp } from "./store";
import { useCallback, useState } from "react";
import { LandingScreen } from "./LandingScreen";
import AuthScreen from "./AuthScreen";
import ReturningUserScreen from "./ReturningUserScreen";
import { HomeScreen } from "./HomeScreen";
import { CardsScreen } from "./CardsScreen";
import { SarEScreen } from "./SarEScreen";
import { AnalyticsScreen } from "./AnalyticsScreen";
import { ProfileScreen } from "./ProfileScreen";
import { Overlays } from "./Overlays";
import { SplashIntro } from "./TapatanBrand";

const tabs = [
  { l: "Home", i: Home },
  { l: "Cards", i: CreditCard },
  { l: "Sar-E", i: Store },
  { l: "Analytics", i: BarChart2 },
  { l: "Profile", i: User },
];
const screens = [HomeScreen, CardsScreen, SarEScreen, AnalyticsScreen, ProfileScreen];

function Shell() {
  const { user, rememberedUser, tab, setTab, toast } = useApp();
  const Screen = screens[tab];
  const [stage, setStage] = useState<"landing" | "in" | "up">("landing");
  const [showSplash, setShowSplash] = useState(true);
  const hideSplash = useCallback(() => setShowSplash(false), []);

  return (
    <div className="min-h-screen bg-[#E4EEF3] flex items-center justify-center p-0 sm:p-6">
      <div
        className="aurora relative w-full sm:w-[393px] bg-[#F2F7F9] flex flex-col overflow-hidden sm:rounded-[3rem] sm:shadow-[0_28px_72px_-18px_rgba(12,42,64,0.22)] sm:ring-[6px] sm:ring-white/85"
        style={{ height: "100dvh", maxHeight: "852px" }}
      >
        {/* Zero-footprint SVG optical refraction filter for Liquid Glass light-warp */}
        <svg className="absolute w-0 h-0 pointer-events-none" aria-hidden="true">
          <defs>
            <filter id="liquid-glass-warp" x="-10%" y="-10%" width="120%" height="120%" colorInterpolationFilters="sRGB">
              <feTurbulence type="fractalNoise" baseFrequency="0.008 0.022" numOctaves="1" seed="5" result="noise" />
              <feGaussianBlur in="noise" stdDeviation="2" result="smoothNoise" />
              <feDisplacementMap in="SourceGraphic" in2="smoothNoise" scale="14" xChannelSelector="R" yChannelSelector="G" />
            </filter>
          </defs>
        </svg>

        {/* Light-mode iOS status bar */}
        <div className="relative z-20 flex-shrink-0 h-12 flex items-center justify-between px-7 pt-1">
          <span className="text-[#0B1220] text-[15px]" style={{ fontWeight: 600 }}>9:41</span>
          <div className="absolute left-1/2 -translate-x-1/2 top-2 w-[104px] h-[28px] bg-[#0B1220] rounded-full" />
          <div className="flex items-center gap-1.5">
            <div className="flex gap-0.5 items-end">
              {[4, 6, 8, 10].map((h) => (
                <div key={h} className="w-[3px] bg-[#0B1220] rounded-sm" style={{ height: h }} />
              ))}
            </div>
            <div className="w-6 h-3 rounded-[4px] border border-[#0B1220]/35 p-[1.5px]">
              <div className="h-full w-[80%] bg-[#0B1220] rounded-[2px]" />
            </div>
          </div>
        </div>

        <LayoutGroup>
          {user ? (
            <div key={"app" + tab} className="relative z-10 flex-1 overflow-y-auto overflow-x-hidden no-scrollbar pb-28">
              <motion.div initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.24 }}>
                <Screen />
              </motion.div>
            </div>
          ) : rememberedUser && stage === "landing" ? (
            <div className="relative z-10 flex-1 min-h-0">
              <ReturningUserScreen onUseAnotherAccount={() => setStage("landing")} onReplaySplash={() => setShowSplash(true)} />
            </div>
          ) : (
            <div key={stage} className="relative z-10 flex-1 min-h-0">
              {stage === "landing" ? <LandingScreen onStart={setStage} /> : <AuthScreen key={stage} initial={stage} onBack={() => setStage("landing")} />}
            </div>
          )}
        </LayoutGroup>

        {user && (
          <div className="absolute z-30 left-5 right-5 bottom-4">
            <div className="liquid-glass h-[60px] flex items-center justify-around p-1.5">
              {tabs.map(({ l, i: Icon }, n) => {
                const on = tab === n;
                return (
                  <button
                    key={l}
                    onClick={() => setTab(n)}
                    aria-label={l}
                    title={l}
                    className="relative h-full flex-1 flex items-center justify-center rounded-full"
                  >
                    {on && (
                      <motion.div
                        layoutId="lens"
                        transition={{ type: "spring", stiffness: 380, damping: 28, mass: 0.9 }}
                        className="liquid-glass-lens absolute inset-0"
                      />
                    )}
                    <Icon
                      weight="Bold"
                      className={`relative w-[23px] h-[23px] transition-all duration-200 ${
                        on ? "text-[#0D9488] scale-[1.08]" : "text-[#475569] hover:text-[#0B1220]"
                      }`}
                    />
                  </button>
                );
              })}
            </div>
          </div>
        )}

        <Overlays />
        {toast && (
          <motion.div
            initial={{ y: -20, opacity: 0 }}
            animate={{ y: 0, opacity: 1 }}
            className="absolute z-[90] top-14 left-1/2 -translate-x-1/2 max-w-[340px] truncate bg-[#0B1220] rounded-full px-4 py-2 text-white text-[12px] shadow-lg whitespace-nowrap"
            style={{ fontWeight: 600 }}
          >
            {toast}
          </motion.div>
        )}
        <div className="absolute z-[95] bottom-1 left-1/2 -translate-x-1/2 w-32 h-1 rounded-full bg-[#0B1220]/20 pointer-events-none" />

        <AnimatePresence>
          {showSplash && <SplashIntro onDone={hideSplash} />}
        </AnimatePresence>
      </div>
    </div>
  );
}

export default function App() {
  return <Provider><Shell /></Provider>;
}
