import type { ComponentPropsWithoutRef, CSSProperties, ReactElement } from "react";
import type { Icon as SolarRawIcon } from "@solar-icons/react/lib/types";

import { AddIcon as AddBD } from "@solar-icons/react/bold-duotone/add";
import { AddIcon as AddLN } from "@solar-icons/react/linear/add";
import { AltArrowDownIcon as AltArrowDownBD } from "@solar-icons/react/bold-duotone/alt-arrow-down";
import { AltArrowDownIcon as AltArrowDownLN } from "@solar-icons/react/linear/alt-arrow-down";
import { AltArrowLeftIcon as AltArrowLeftBD } from "@solar-icons/react/bold-duotone/alt-arrow-left";
import { AltArrowLeftIcon as AltArrowLeftLN } from "@solar-icons/react/linear/alt-arrow-left";
import { AltArrowRightIcon as AltArrowRightBD } from "@solar-icons/react/bold-duotone/alt-arrow-right";
import { AltArrowRightIcon as AltArrowRightLN } from "@solar-icons/react/linear/alt-arrow-right";
import { AltArrowUpIcon as AltArrowUpBD } from "@solar-icons/react/bold-duotone/alt-arrow-up";
import { AltArrowUpIcon as AltArrowUpLN } from "@solar-icons/react/linear/alt-arrow-up";
import { ArrowLeftDownIcon as ArrowLeftDownBD } from "@solar-icons/react/bold-duotone/arrow-left-down";
import { ArrowLeftDownIcon as ArrowLeftDownLN } from "@solar-icons/react/linear/arrow-left-down";
import { ArrowRightUpIcon as ArrowRightUpBD } from "@solar-icons/react/bold-duotone/arrow-right-up";
import { ArrowRightUpIcon as ArrowRightUpLN } from "@solar-icons/react/linear/arrow-right-up";
import { BackspaceIcon as BackspaceBD } from "@solar-icons/react/bold-duotone/backspace";
import { BackspaceIcon as BackspaceLN } from "@solar-icons/react/linear/backspace";
import { Bag3Icon as Bag3B } from "@solar-icons/react/bold/bag-3";
import { Bag4Icon as Bag4BD } from "@solar-icons/react/bold-duotone/bag-4";
import { Bag4Icon as Bag4LN } from "@solar-icons/react/linear/bag-4";
import { Bag4Icon as Bag4B } from "@solar-icons/react/bold/bag-4";
import { BankIcon as BankBD } from "@solar-icons/react/bold-duotone/bank";
import { BankIcon as BankLN } from "@solar-icons/react/linear/bank";
import { Banknote2Icon as Banknote2BD } from "@solar-icons/react/bold-duotone/banknote-2";
import { Banknote2Icon as Banknote2LN } from "@solar-icons/react/linear/banknote-2";
import { BarcodeIcon as BarcodeBD } from "@solar-icons/react/bold-duotone/barcode";
import { BarcodeIcon as BarcodeLN } from "@solar-icons/react/linear/barcode";
import { BellIcon as BellBD } from "@solar-icons/react/bold-duotone/bell";
import { BellIcon as BellLN } from "@solar-icons/react/linear/bell";
import { BoltIcon as BoltBD } from "@solar-icons/react/bold-duotone/bolt";
import { BoltIcon as BoltLN } from "@solar-icons/react/linear/bolt";
import { BottleIcon as BottleB } from "@solar-icons/react/bold/bottle";
import { BrainIcon as BrainBD } from "@solar-icons/react/bold-duotone/brain";
import { BrainIcon as BrainLN } from "@solar-icons/react/linear/brain";
import { CameraIcon as CameraBD } from "@solar-icons/react/bold-duotone/camera";
import { CameraIcon as CameraLN } from "@solar-icons/react/linear/camera";
import { Card2Icon as Card2BD } from "@solar-icons/react/bold-duotone/card-2";
import { Card2Icon as Card2LN } from "@solar-icons/react/linear/card-2";
import { Card2Icon as Card2B } from "@solar-icons/react/bold/card-2";
import { CardReceiveIcon as CardReceiveBD } from "@solar-icons/react/bold-duotone/card-receive";
import { CardReceiveIcon as CardReceiveLN } from "@solar-icons/react/linear/card-receive";
import { CardReceiveIcon as CardReceiveB } from "@solar-icons/react/bold/card-receive";
import { CardSendIcon as CardSendBD } from "@solar-icons/react/bold-duotone/card-send";
import { CardSendIcon as CardSendLN } from "@solar-icons/react/linear/card-send";
import { CardSendIcon as CardSendB } from "@solar-icons/react/bold/card-send";
import { Chart2Icon as Chart2BD } from "@solar-icons/react/bold-duotone/chart-2";
import { Chart2Icon as Chart2LN } from "@solar-icons/react/linear/chart-2";
import { Chart2Icon as Chart2B } from "@solar-icons/react/bold/chart-2";
import { CheckIcon as CheckBD } from "@solar-icons/react/bold-duotone/check";
import { CheckIcon as CheckLN } from "@solar-icons/react/linear/check";
import { CheckCircleIcon as CheckCircleBD } from "@solar-icons/react/bold-duotone/check-circle";
import { CheckCircleIcon as CheckCircleLN } from "@solar-icons/react/linear/check-circle";
import { ClockCircleIcon as ClockCircleBD } from "@solar-icons/react/bold-duotone/clock-circle";
import { ClockCircleIcon as ClockCircleLN } from "@solar-icons/react/linear/clock-circle";
import { CloseIcon as CloseBD } from "@solar-icons/react/bold-duotone/close";
import { CloseIcon as CloseLN } from "@solar-icons/react/linear/close";
import { CookieIcon as CookieB } from "@solar-icons/react/bold/cookie";
import { CopyIcon as CopyBD } from "@solar-icons/react/bold-duotone/copy";
import { CopyIcon as CopyLN } from "@solar-icons/react/linear/copy";
import { CourseUpIcon as CourseUpBD } from "@solar-icons/react/bold-duotone/course-up";
import { CourseUpIcon as CourseUpLN } from "@solar-icons/react/linear/course-up";
import { CpuIcon as CpuBD } from "@solar-icons/react/bold-duotone/cpu";
import { CpuIcon as CpuLN } from "@solar-icons/react/linear/cpu";
import { CupHotIcon as CupHotB } from "@solar-icons/react/bold/cup-hot";
import { CupPaperIcon as CupPaperB } from "@solar-icons/react/bold/cup-paper";
import { CupStarIcon as CupStarBD } from "@solar-icons/react/bold-duotone/cup-star";
import { CupStarIcon as CupStarLN } from "@solar-icons/react/linear/cup-star";
import { DangerTriangleIcon as DangerTriangleBD } from "@solar-icons/react/bold-duotone/danger-triangle";
import { DangerTriangleIcon as DangerTriangleLN } from "@solar-icons/react/linear/danger-triangle";
import { DatabaseIcon as DatabaseBD } from "@solar-icons/react/bold-duotone/database";
import { DatabaseIcon as DatabaseLN } from "@solar-icons/react/linear/database";
import { DonutBittenIcon as DonutBittenB } from "@solar-icons/react/bold/donut-bitten";
import { EyeIcon as EyeBD } from "@solar-icons/react/bold-duotone/eye";
import { EyeIcon as EyeLN } from "@solar-icons/react/linear/eye";
import { EyeClosedIcon as EyeClosedBD } from "@solar-icons/react/bold-duotone/eye-closed";
import { EyeClosedIcon as EyeClosedLN } from "@solar-icons/react/linear/eye-closed";
import { FaceScanCircleIcon as FaceScanCircleBD } from "@solar-icons/react/bold-duotone/face-scan-circle";
import { FaceScanCircleIcon as FaceScanCircleLN } from "@solar-icons/react/linear/face-scan-circle";
import { FingerprintIcon as FingerprintBD } from "@solar-icons/react/bold-duotone/fingerprint";
import { FingerprintIcon as FingerprintLN } from "@solar-icons/react/linear/fingerprint";
import { FlaskIcon as FlaskBD } from "@solar-icons/react/bold-duotone/flask";
import { FlaskIcon as FlaskLN } from "@solar-icons/react/linear/flask";
import { GitBranchIcon as GitBranchBD } from "@solar-icons/react/bold-duotone/git-branch";
import { GitBranchIcon as GitBranchLN } from "@solar-icons/react/linear/git-branch";
import { GraphNewUpIcon as GraphNewUpBD } from "@solar-icons/react/bold-duotone/graph-new-up";
import { GraphNewUpIcon as GraphNewUpLN } from "@solar-icons/react/linear/graph-new-up";
import { Home2Icon as Home2BD } from "@solar-icons/react/bold-duotone/home-2";
import { Home2Icon as Home2LN } from "@solar-icons/react/linear/home-2";
import { Home2Icon as Home2B } from "@solar-icons/react/bold/home-2";
import { InfoCircleIcon as InfoCircleBD } from "@solar-icons/react/bold-duotone/info-circle";
import { InfoCircleIcon as InfoCircleLN } from "@solar-icons/react/linear/info-circle";
import { KeyIcon as KeyBD } from "@solar-icons/react/bold-duotone/key";
import { KeyIcon as KeyLN } from "@solar-icons/react/linear/key";
import { LadleIcon as LadleB } from "@solar-icons/react/bold/ladle";
import { LayersIcon as LayersBD } from "@solar-icons/react/bold-duotone/layers";
import { LayersIcon as LayersLN } from "@solar-icons/react/linear/layers";
import { LightbulbBoltIcon as LightbulbBoltB } from "@solar-icons/react/bold/lightbulb-bolt";
import { LockIcon as LockBD } from "@solar-icons/react/bold-duotone/lock";
import { LockIcon as LockLN } from "@solar-icons/react/linear/lock";
import { LockKeyholeIcon as LockKeyholeBD } from "@solar-icons/react/bold-duotone/lock-keyhole";
import { LockKeyholeIcon as LockKeyholeLN } from "@solar-icons/react/linear/lock-keyhole";
import { Login2Icon as Login2BD } from "@solar-icons/react/bold-duotone/login-2";
import { Login2Icon as Login2LN } from "@solar-icons/react/linear/login-2";
import { Logout2Icon as Logout2BD } from "@solar-icons/react/bold-duotone/logout-2";
import { Logout2Icon as Logout2LN } from "@solar-icons/react/linear/logout-2";
import { MagnifierIcon as MagnifierBD } from "@solar-icons/react/bold-duotone/magnifier";
import { MagnifierIcon as MagnifierLN } from "@solar-icons/react/linear/magnifier";
import { MapPointIcon as MapPointBD } from "@solar-icons/react/bold-duotone/map-point";
import { MapPointIcon as MapPointLN } from "@solar-icons/react/linear/map-point";
import { MapPointIcon as MapPointB } from "@solar-icons/react/bold/map-point";
import { MinusIcon as MinusBD } from "@solar-icons/react/bold-duotone/minus";
import { MinusIcon as MinusLN } from "@solar-icons/react/linear/minus";
import { PenNewSquareIcon as PenNewSquareBD } from "@solar-icons/react/bold-duotone/pen-new-square";
import { PenNewSquareIcon as PenNewSquareLN } from "@solar-icons/react/linear/pen-new-square";
import { PlateIcon as PlateB } from "@solar-icons/react/bold/plate";
import { Pulse2Icon as Pulse2BD } from "@solar-icons/react/bold-duotone/pulse-2";
import { Pulse2Icon as Pulse2LN } from "@solar-icons/react/linear/pulse-2";
import { QrCodeIcon as QrCodeBD } from "@solar-icons/react/bold-duotone/qr-code";
import { QrCodeIcon as QrCodeLN } from "@solar-icons/react/linear/qr-code";
import { RefreshIcon as RefreshBD } from "@solar-icons/react/bold-duotone/refresh";
import { RefreshIcon as RefreshLN } from "@solar-icons/react/linear/refresh";
import { RestartIcon as RestartBD } from "@solar-icons/react/bold-duotone/restart";
import { RestartIcon as RestartLN } from "@solar-icons/react/linear/restart";
import { Scanner2Icon as Scanner2BD } from "@solar-icons/react/bold-duotone/scanner-2";
import { Scanner2Icon as Scanner2LN } from "@solar-icons/react/linear/scanner-2";
import { SendSquareIcon as SendSquareBD } from "@solar-icons/react/bold-duotone/send-square";
import { SendSquareIcon as SendSquareLN } from "@solar-icons/react/linear/send-square";
import { Server2Icon as Server2BD } from "@solar-icons/react/bold-duotone/server-2";
import { Server2Icon as Server2LN } from "@solar-icons/react/linear/server-2";
import { SettingsIcon as SettingsBD } from "@solar-icons/react/bold-duotone/settings";
import { SettingsIcon as SettingsLN } from "@solar-icons/react/linear/settings";
import { ShieldCheckIcon as ShieldCheckBD } from "@solar-icons/react/bold-duotone/shield-check";
import { ShieldCheckIcon as ShieldCheckLN } from "@solar-icons/react/linear/shield-check";
import { ShieldWarningIcon as ShieldWarningBD } from "@solar-icons/react/bold-duotone/shield-warning";
import { ShieldWarningIcon as ShieldWarningLN } from "@solar-icons/react/linear/shield-warning";
import { Shop2Icon as Shop2BD } from "@solar-icons/react/bold-duotone/shop-2";
import { Shop2Icon as Shop2LN } from "@solar-icons/react/linear/shop-2";
import { Shop2Icon as Shop2B } from "@solar-icons/react/bold/shop-2";
import { SimCardIcon as SimCardB } from "@solar-icons/react/bold/sim-card";
import { SmartphoneVibrationIcon as SmartphoneVibrationBD } from "@solar-icons/react/bold-duotone/smartphone-vibration";
import { SmartphoneVibrationIcon as SmartphoneVibrationLN } from "@solar-icons/react/linear/smartphone-vibration";
import { SnowflakeIcon as SnowflakeBD } from "@solar-icons/react/bold-duotone/snowflake";
import { SnowflakeIcon as SnowflakeLN } from "@solar-icons/react/linear/snowflake";
import { StarsIcon as StarsBD } from "@solar-icons/react/bold-duotone/stars";
import { StarsIcon as StarsLN } from "@solar-icons/react/linear/stars";
import { TargetIcon as TargetBD } from "@solar-icons/react/bold-duotone/target";
import { TargetIcon as TargetLN } from "@solar-icons/react/linear/target";
import { UserPlusIcon as UserPlusBD } from "@solar-icons/react/bold-duotone/user-plus";
import { UserPlusIcon as UserPlusLN } from "@solar-icons/react/linear/user-plus";
import { UserRoundedIcon as UserRoundedBD } from "@solar-icons/react/bold-duotone/user-rounded";
import { UserRoundedIcon as UserRoundedLN } from "@solar-icons/react/linear/user-rounded";
import { UserRoundedIcon as UserRoundedB } from "@solar-icons/react/bold/user-rounded";
import { WalletMoneyIcon as WalletMoneyBD } from "@solar-icons/react/bold-duotone/wallet-money";
import { WalletMoneyIcon as WalletMoneyLN } from "@solar-icons/react/linear/wallet-money";
import { WalletMoneyIcon as WalletMoneyB } from "@solar-icons/react/bold/wallet-money";
import { WiFiHighIcon as WiFiHighBD } from "@solar-icons/react/bold-duotone/wi-fi-high";
import { WiFiHighIcon as WiFiHighLN } from "@solar-icons/react/linear/wi-fi-high";
import { WiFiHighIcon as WiFiHighB } from "@solar-icons/react/bold/wi-fi-high";

export type SolarWeight =
  | "BoldDuotone"
  | "LineDuotone"
  | "Bold"
  | "Linear"
  | "Outline"
  | "Broken";

export type SolarIconProps = Omit<ComponentPropsWithoutRef<"svg">, "color"> & {
  size?: number | string;
  weight?: SolarWeight;
  color?: string;
  strokeWidth?: number | string;
  secondaryOpacity?: number;
};

export type SolarIconComponent = (props: SolarIconProps) => ReactElement;

function makeSolarIcon(
  BoldDuotoneComp: SolarRawIcon,
  LinearComp: SolarRawIcon,
  defaultWeight: SolarWeight = "BoldDuotone",
  extraStyle?: CSSProperties,
  BoldComp?: SolarRawIcon
): SolarIconComponent {
  return function SolarIcon({
    weight = defaultWeight,
    style,
    secondaryOpacity = 0.42,
    ...rest
  }: SolarIconProps) {
    const useLinear =
      weight === "Linear" ||
      weight === "LineDuotone" ||
      weight === "Outline" ||
      weight === "Broken";
    const useSolidBold = weight === "Bold";
    const Comp = useLinear ? LinearComp : useSolidBold && BoldComp ? BoldComp : BoldDuotoneComp;
    return (
      <Comp
        secondaryOpacity={useLinear ? undefined : useSolidBold ? (BoldComp ? undefined : 1) : secondaryOpacity}
        style={extraStyle ? { ...extraStyle, ...style } : style}
        {...rest}
      />
    );
  };
}

// Primary navigation & brand
export const Home = makeSolarIcon(Home2BD, Home2LN, "BoldDuotone", undefined, Home2B);
export const CreditCard = makeSolarIcon(Card2BD, Card2LN, "BoldDuotone", undefined, Card2B);
export const Store = makeSolarIcon(Shop2BD, Shop2LN, "BoldDuotone", undefined, Shop2B);
export const BarChart2 = makeSolarIcon(Chart2BD, Chart2LN, "BoldDuotone", undefined, Chart2B);
export const User = makeSolarIcon(UserRoundedBD, UserRoundedLN, "BoldDuotone", undefined, UserRoundedB);

// NFC & Contactless (Solar WiFi wave rotated 90° for horizontal NFC contactless emblem, plus upright Wifi)
export const Nfc = makeSolarIcon(
  WiFiHighBD,
  WiFiHighLN,
  "BoldDuotone",
  { transform: "rotate(90deg) scale(1.18)" },
  WiFiHighB
);
export const NfcPhone = makeSolarIcon(SmartphoneVibrationBD, SmartphoneVibrationLN);
export const Wifi = makeSolarIcon(WiFiHighBD, WiFiHighLN, "BoldDuotone", undefined, WiFiHighB);

// Finance, Wallet & Commerce
export const Banknote = makeSolarIcon(Banknote2BD, Banknote2LN);
export const WalletMoney = makeSolarIcon(WalletMoneyBD, WalletMoneyLN, "BoldDuotone", undefined, WalletMoneyB);
export const Send = makeSolarIcon(CardSendBD, CardSendLN, "BoldDuotone", undefined, CardSendB);
export const Receive = makeSolarIcon(CardReceiveBD, CardReceiveLN, "BoldDuotone", undefined, CardReceiveB);
export const SendSquare = makeSolarIcon(SendSquareBD, SendSquareLN);
export const ScanLine = makeSolarIcon(Scanner2BD, Scanner2LN);
export const ShoppingBasket = makeSolarIcon(Bag4BD, Bag4LN, "BoldDuotone", undefined, Bag4B);
export const Landmark = makeSolarIcon(BankBD, BankLN);
export const QrCode = makeSolarIcon(QrCodeBD, QrCodeLN);
export const Barcode = makeSolarIcon(BarcodeBD, BarcodeLN);
export const TrendingUp = makeSolarIcon(CourseUpBD, CourseUpLN);
export const GraphUp = makeSolarIcon(GraphNewUpBD, GraphNewUpLN);

// Solid Full-Color Sar-E Product Icons
export const CoffeeCup = makeSolarIcon(CupHotB, CupHotB, "Bold", undefined, CupHotB);
export const SnackRing = makeSolarIcon(DonutBittenB, DonutBittenB, "Bold", undefined, DonutBittenB);
export const SodaCup = makeSolarIcon(CupPaperB, CupPaperB, "Bold", undefined, CupPaperB);
export const Biscuit = makeSolarIcon(CookieB, CookieB, "Bold", undefined, CookieB);
export const GrainBag = makeSolarIcon(Bag3B, Bag3B, "Bold", undefined, Bag3B);
export const DishPlate = makeSolarIcon(PlateB, PlateB, "Bold", undefined, PlateB);
export const NoodleBowl = makeSolarIcon(LadleB, LadleB, "Bold", undefined, LadleB);
export const SauceBottle = makeSolarIcon(BottleB, BottleB, "Bold", undefined, BottleB);
export const SimLoad = makeSolarIcon(SimCardB, SimCardB, "Bold", undefined, SimCardB);
export const UtilityBolt = makeSolarIcon(LightbulbBoltB, LightbulbBoltB, "Bold", undefined, LightbulbBoltB);

// Security & Hardware Telemetry
export const ShieldCheck = makeSolarIcon(ShieldCheckBD, ShieldCheckLN);
export const ShieldAlert = makeSolarIcon(ShieldWarningBD, ShieldWarningLN);
export const Lock = makeSolarIcon(LockBD, LockLN);
export const LockKeyhole = makeSolarIcon(LockKeyholeBD, LockKeyholeLN);
export const Key = makeSolarIcon(KeyBD, KeyLN);
export const Fingerprint = makeSolarIcon(FingerprintBD, FingerprintLN);
export const ScanFace = makeSolarIcon(FaceScanCircleBD, FaceScanCircleLN);
export const Brain = makeSolarIcon(BrainBD, BrainLN);
export const Cpu = makeSolarIcon(CpuBD, CpuLN);
export const Database = makeSolarIcon(DatabaseBD, DatabaseLN);
export const Activity = makeSolarIcon(Pulse2BD, Pulse2LN);
export const GitBranch = makeSolarIcon(GitBranchBD, GitBranchLN);
export const Target = makeSolarIcon(TargetBD, TargetLN);
export const FlaskConical = makeSolarIcon(FlaskBD, FlaskLN);
export const Server = makeSolarIcon(Server2BD, Server2LN);

// Actions, Navigation & UI Controls
export const Bell = makeSolarIcon(BellBD, BellLN);
export const Eye = makeSolarIcon(EyeBD, EyeLN);
export const EyeOff = makeSolarIcon(EyeClosedBD, EyeClosedLN);
export const Plus = makeSolarIcon(AddBD, AddLN, "Linear");
export const Minus = makeSolarIcon(MinusBD, MinusLN, "Linear");
export const X = makeSolarIcon(CloseBD, CloseLN, "Linear");
export const Check = makeSolarIcon(CheckBD, CheckLN, "Linear");
export const CheckCircle = makeSolarIcon(CheckCircleBD, CheckCircleLN);
export const ChevronLeft = makeSolarIcon(AltArrowLeftBD, AltArrowLeftLN, "Linear");
export const ChevronRight = makeSolarIcon(AltArrowRightBD, AltArrowRightLN, "Linear");
export const ChevronUp = makeSolarIcon(AltArrowUpBD, AltArrowUpLN, "Linear");
export const ChevronDown = makeSolarIcon(AltArrowDownBD, AltArrowDownLN, "Linear");
export const ArrowDownLeft = makeSolarIcon(ArrowLeftDownBD, ArrowLeftDownLN, "Linear");
export const ArrowRightUp = makeSolarIcon(ArrowRightUpBD, ArrowRightUpLN, "Linear");
export const ArrowUpRight = makeSolarIcon(ArrowRightUpBD, ArrowRightUpLN, "Linear");
export const RotateCcw = makeSolarIcon(RestartBD, RestartLN, "Linear");
export const RotateCw = makeSolarIcon(RefreshBD, RefreshLN, "Linear");
export const RefreshCw = makeSolarIcon(RefreshBD, RefreshLN, "Linear");
export const Layers = makeSolarIcon(LayersBD, LayersLN);
export const Zap = makeSolarIcon(BoltBD, BoltLN);
export const Snowflake = makeSolarIcon(SnowflakeBD, SnowflakeLN);
export const Copy = makeSolarIcon(CopyBD, CopyLN, "Linear");
export const Search = makeSolarIcon(MagnifierBD, MagnifierLN, "Linear");
export const MapPin = makeSolarIcon(MapPointBD, MapPointLN, "BoldDuotone", undefined, MapPointB);
export const Delete = makeSolarIcon(BackspaceBD, BackspaceLN, "Linear");
export const Camera = makeSolarIcon(CameraBD, CameraLN);
export const UserPlus = makeSolarIcon(UserPlusBD, UserPlusLN);
export const LogIn = makeSolarIcon(Login2BD, Login2LN);
export const LogOut = makeSolarIcon(Logout2BD, Logout2LN);
export const Settings = makeSolarIcon(SettingsBD, SettingsLN);
export const Pencil = makeSolarIcon(PenNewSquareBD, PenNewSquareLN);
export const OctagonAlert = makeSolarIcon(DangerTriangleBD, DangerTriangleLN);
export const AlertTriangle = makeSolarIcon(DangerTriangleBD, DangerTriangleLN);
export const Clock = makeSolarIcon(ClockCircleBD, ClockCircleLN);
export const Award = makeSolarIcon(CupStarBD, CupStarLN);
export const Info = makeSolarIcon(InfoCircleBD, InfoCircleLN);
export const Sparkles = makeSolarIcon(StarsBD, StarsLN);
