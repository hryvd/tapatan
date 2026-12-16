# tap@tan Generational Leap — Product & Innovation Architecture Plan

> **Thesis Foundation**: *"A Dual-Layered Security Defense System for NFC-Based Hardware Key Online Banking using CNN-LSTM for Phishing Detection"*  
> **Document Scope**: Product Evolution Blueprint from Prototype v3.0 to Commercial Consumer, MSME, Deep-Tech & Open-Loop Scale (`tapatan_app`, `pos_app`, `tapatan_backend`, `tapatan_card_applet`)  
> **Related Docs**: [`TAPATAN_FULL_DOCUMENTATION.md`](TAPATAN_FULL_DOCUMENTATION.md) · [`TERMINAL_AND_MAYA_INTEGRATION_PLAN.md`](TERMINAL_AND_MAYA_INTEGRATION_PLAN.md)

---

## 1. Executive Vision — *"The Card That Evolves With You"*

Everyday transit cards like **beep**, **Suica**, and **T-money** solve speed (~100 ms closed-loop gate taps) but trap funds in single-purpose silos with weak identity recovery. Traditional mobile banking apps and QR wallets require phone battery, mobile data, and fragile SMS/OTP flows. Apple Pay / Google Wallet require expensive smartphones and bank/network tokenization at the point of tap.

**tap@tan** unifies **all three worlds** into a single physical **NXP JCOP4 J3R150 Dual-Interface Smart Card** paired with a commercial **Flutter** companion (`tapatan_app`) and **Sar-E SoftPOS** (`pos_app`):

1. **For Everyday Commuters & Consumers**: Instant **Express Transit Micro-Slot** taps without phone unlocking, smart category **Auto-Routing** across linked cards, and zero-signal **Offline Tap-to-Split** bill settlement over cryptographically sealed **`TPTX`** vouchers.
2. **For Unbanked & Semi-Banked Households**: Hardware-signed offline P2P and merchant payments (`TCW2` 64-byte state + `WalletSeq` anti-replay + escrow reclaim) that reconcile safely whenever connectivity returns.
3. **For Micro-Entrepreneurs, Fleet Operators & CFOs (`tap@tan Business OS`)**: Instant **Personal ↔ Business** single-card mode flip, **Programmable Staff / Fleet / Allowance Cards** (daily caps, allowed category locks, active time windows), **BIR-Ready Digital e-OR** VAT receipts & CSV ledger exports, and **Zero-Hardware SoftPOS** (`pos_app`).

---

## 2. Competitive Matrix — tap@tan vs. Existing Payment Rails

| Capability Dimension | **beep Card** | **Suica / T-money** | **Bank ATM / EMV Tap** | **GCash / Maya App** | **Apple Pay / Google Wallet** | **tap@tan (Dual-Layer Ecosystem)** |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Offline P2P Money Transfer** | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ Cryptographic `TPTX` card vouchers (`K_APP_XFER`) |
| **Zero-Battery Physical Card** | ✅ | ✅ | ✅ | ❌ (Phone req.) | ❌ (Phone req.) | ✅ JCOP4 ISO 14443-4 passive smart card |
| **Multi-Account / Multi-Card Switch** | ❌ | ❌ | ❌ (1 BIN/card) | ⚠️ App-only | ✅ Phone-only | ✅ Up to 16 `accountSlot` profiles bound to 1 card |
| **Express Sub-200ms Gate Tap** | ✅ (Fixed) | ✅ (Battery-free) | ⚠️ CVM limits | ❌ (QR/Data) | ✅ (Express Transit) | ✅ **Dual-Zone Card**: Capped Express Slot + Vault |
| **Default-Locked High-Value Vault** | ❌ (Always live) | ❌ (Always live) | ❌ (Static PAN) | ✅ (App lock) | ✅ (Biometric) | ✅ **IDLE by default**, 5-min timer or Single-Tap Auto-Lock |
| **AI Phishing & Behavioral Defense** | ❌ | ❌ | ⚠️ Issuer rules | ⚠️ Server rules | ⚠️ Device risk | ✅ On-device **CNN-LSTM** scoring + Adaptive Step-Up |
| **Programmable Staff / Allowance Rules** | ❌ | ❌ | ⚠️ Corp-only | ❌ | ⚠️ Issuer-only | ✅ Self-serve category, daily cap & schedule guardrails |
| **Automated BIR Digital e-OR & VAT** | ❌ | ❌ | ❌ | ⚠️ Basic history | ❌ | ✅ Itemized **12% VAT e-OR** + RFC-4180 BIR CSV |
| **Zero-Hardware Merchant SoftPOS** | ❌ | ❌ | ❌ (EDC/MPoC) | ✅ (QR only) | ❌ (Needs reader) | ✅ Android NFC SoftPOS (`pos_app` / Sar-E) |
| **Identity Loss Recovery** | ❌ Balance lost | ⚠️ Registered only | ✅ Reissue | ✅ SIM/Account | ✅ Cloud token | ✅ Cloud ledger + JCOP4 card revocation + escrow reclaim |

---

## 3. System & Protocol Evolution Diagrams

### 3.1 Four-Phase Ecosystem Architecture

```mermaid
flowchart TD
    Card["NXP JCOP4 J3R150 / Future Biometric Pro Metal Card"]
    ExpressZone["Phase 1: Dual-Zone Express Micro-Slot (Capped PHP 50-300)"]
    VaultZone["Phase 1: Default-Locked Vaulted Rails (PIN + Timer + Auto-Lock)"]
    AutoRouter["Phase 1: Smart Category Auto-Routing & Fallback Engine"]
    TapSplit["Phase 1: Offline TPTX Tap-to-Split Mesh"]
    BizFlip["Phase 2: Personal <-> Business Flip & Allowance/Fleet Rules"]
    DigitalOR["Phase 2: BIR 12% VAT Digital e-OR & CSV Export"]
    SarEPOS["Phase 2: pos_app Zero-Hardware SoftPOS + AI Credit OS"]
    DeepTech["Phase 3: ECDSA P-256 + HKDF Keys + Adaptive CNN-LSTM Guardian"]
    OpenLoop["Phase 4: Visa/Mastercard BIN + tap@tan Connect SDK + ASEAN Roaming"]

    Card --> ExpressZone
    Card --> VaultZone
    ExpressZone --> AutoRouter
    VaultZone --> AutoRouter
    AutoRouter --> TapSplit
    AutoRouter --> BizFlip
    BizFlip --> DigitalOR
    BizFlip --> SarEPOS
    DeepTech --> Card
    DigitalOR --> SarEPOS
    SarEPOS --> OpenLoop
```

### 3.2 Dual-Zone Express Tap vs. Vaulted Flow + Offline Tap-to-Split

```mermaid
sequenceDiagram
    participant User as Cardholder Phone (tapatan_app)
    participant Card as JCOP4 Card (TapatMFAApplet v2.0)
    participant POS as Merchant / Transit Gate (pos_app)
    participant Peers as Friends' Cards (Offline)

    Note over User,Card: Zone 1 — Express Micro-Slot (Enabled with PHP 150 cap)
    Card->>POS: SELECT F07461706174616E0101 + Turing Auth (0x88)
    POS->>Card: Check Express Cap Remaining >= Fare (PHP 35)
    Card-->>POS: Debit & WalletSeq++ (Sub-200ms, Vault Remains Locked)

    Note over User,POS: Zone 2 — Vaulted Payment (> Express Cap or Express Off)
    User->>User: Adaptive CNN-LSTM Risk Check + PIN / 6-Pad Solder
    User->>Card: Arm ACTIVE (TCW2 slot 0..15, 5-min window or Single-Tap Auto-Lock)
    Card->>POS: Authorized Checkout + Itemized Digital e-OR Issued

    Note over User,Peers: Offline Tap-to-Split (Zero Signal)
    User->>User: Split PHP 1,200 / 4 = PHP 300.00 per friend
    Peers->>User: Sequential NFC Taps -> Claim TPTX-XXXXX-XXXXX-XXXXX
    User->>User: Reconcile to Online Ledger + Anti-Replay /api/vouchers/settle
```

---

## 4. Phase 1 — Everyday People (*"One Card Replaces Everything"*)

### 4.1 Dual-Zone Card Architecture (Express Transit Micro-Slot + Vaulted Main Rails)
- **Design Rationale**: Solving the core trade-off between **Suica/beep speed** and **EMV/hardware banking safety**:
  - **Zone 1 (`ExpressTransitConfig`)**: User-configurable micro-tap allowance (`₱50`, `₱150`, `₱300` caps; off by default). Permits low-value transit turnstiles, toll booths, and vending machines to settle immediately up to the daily cap without exposing main wallet savings or requiring interactive phone unlock.
  - **Zone 2 (`Vaulted Main Rails`)**: Remains **`IDLE` / Locked by default**. Requires 6-digit OwnerPIN or hardware unlock (`CardNfcScanStage`), enforced by a 5-minute window countdown or **`singleTapAutoLock`**, and protected by the `TCW2` `posStateTag`.
- **Android OS Home-Screen Tap Trigger ([`CardTapPopupActivity.kt`](../tapatan_app/android/app/src/main/kotlin/com/sare/secure_nfc_pay/CardTapPopupActivity.kt))**: Tapping the JCOP4 card directly on an unlocked Android home screen surfaces a translucent glass prompt ([`card_tap_popup_screen.dart`](../tapatan_app/lib/screens/card_tap_popup_screen.dart)) to arm or sync whichever card is selected in the circular-arc wallet without cold-booting navigation.

### 4.2 Smart Category Auto-Routing & Fallback (`SmartRoutingEngine`)
- Users link bank debit accounts, tokenized Visa/Mastercard cards, loyalty passes, and their physical JCOP4 card inside [`VirtualCardsScreen`](../tapatan_app/lib/screens/virtual_cards_screen.dart).
- Instead of manually digging through cards at checkout, `SmartRoutingEngine` binds merchant/expense categories (`Commute & Transit`, `Food & Sar-E`, `Groceries`, `Utilities & Bills`, `Fuel & Fleet`, `Business Supplies`) to a preferred wallet card:
  - Evaluates **`ProgrammableCardGuard`** (not frozen, daily limit available, allowed category match, active schedule window).
  - If the preferred card is frozen, over cap, or outside schedule, **`fallbackEnabled`** automatically routes cleanly to the first eligible active card in the wallet while logging the routing decision.

### 4.3 Offline Tap-to-Split (`TapToSplitCalculator` + `TPTX`)
- Turns dinner bills, barkada commutes, and event shares into an instant offline NFC experience:
  - Host enters total bill, participant count (`2–8`), and whether host share is deducted (`includeHost`).
  - `TapToSplitCalculator` computes exact centavo-safe shares and collectible targets.
  - Friends sequentially tap their JCOP4 smart cards against the host phone to transfer cryptographically signed `TPTX-XXXXX-XXXXX-XXXXX` offline vouchers verified via `K_APP_XFER`, immediately crediting the host ledger and syncing idempotently via `/api/vouchers/settle` once back online.

### 4.4 Multi-Credential Physical Card (`accountSlot 0..15` + Passes)
- Combines up to 16 `TCW2` payment slots alongside **QR / Barcode passes** (building ID, gym pass, boarding pass, store loyalty) in one synchronized circular-arc [`ShipbitsWallet`](../tapatan_app/lib/ui/shipbits_wallet.dart) shared identically between Home and Cards.

---

## 5. Phase 2 — Business Persons & MSMEs (*"tap@tan Business OS"*)

### 5.1 Instant Personal ↔ Business Mode Flip
- A single tap in [`HomeScreen`](../tapatan_app/lib/screens/home_screen.dart) flips the active operating profile between **Personal** (`WorkspaceMode.personal`) and **Business** (`WorkspaceMode.business`) using the same physical obsidian smart card.
- Every Cash In, Tap-to-Split collection, offline card send/claim, or POS spend automatically inherits the active workspace tag (with one-tap reclassification on any individual receipt if needed).
- Eliminates mixed receipts, shoebox bookkeeping, and carrying separate personal vs. corporate cards.

### 5.2 Programmable Staff, Fleet & Family Allowance Cards (`ProgrammableCardGuard`)
- Inside `VirtualCardsScreen`'s **Add Card Studio**, users and MSME owners mint rule-bound **Business**, **Allowance**, or **Fleet** virtual/sub-cards with hardware-enforced metadata persisted in `WalletCardMeta`:
  - **Role Classification**: `personal` | `business` | `allowance` | `fleet`.
  - **Daily Spend Cap**: Slider from `₱200` to `₱20,000`.
  - **Category Whitelists**: Lock a driver's Fleet card strictly to `Fuel & Fleet` + `Commute & Transit`, or a cashier's petty-cash card strictly to `Business Supplies`.
  - **Schedule Window Enforcement**: `Always`, `Mon–Fri · 8AM–6PM` (weekday shift hours), `Daily · 6AM–9PM`, or `Weekends Only`.

### 5.3 BIR-Ready Digital e-OR Receipts & Accounting Export (`DigitalReceiptBuilder`)
- Tapping any transaction opens [`digital_receipt_sheet.dart`](../tapatan_app/lib/ui/digital_receipt_sheet.dart) displaying an itemized Digital Official Receipt (`OR-YYYY-XXXXXX`):
  - Separates **Gross Total (PHP)**, **VATable Sales (`gross / 1.12`)**, and **12% VAT (`gross - vatable`)** for commercial outflows, while accurately treating Cash In / transfers as non-VATable (`₱0.00` VAT).
  - Embeds configurable **Business Name & BIR TIN** (`BusinessProfile` in Settings), card rail/account used, and Personal/Business workspace tag.
- [`AnalyticsScreen`](../tapatan_app/lib/screens/analytics_screen.dart) filters charts and allocation meters by **`All` / `Personal` / `Business`** and provides one-tap **Export BIR CSV** (RFC-4180 compliant headers & escaping for instant spreadsheet/bookkeeper import).

### 5.4 Zero-Hardware SoftPOS & Supplier Restock Loop (`pos_app` / Sar-E)
- Any sari-sari store, market vendor, café, or delivery rider running `pos_app` accepts NFC JCOP4 taps with zero extra EDC dongle rental (`₱0` terminal CAPEX), pairing on-device TFLite product recognition + Listahan credit tracking with planned **Maya Business Disbursements / InstaPay** automated sweeps ([`TERMINAL_AND_MAYA_INTEGRATION_PLAN.md`](TERMINAL_AND_MAYA_INTEGRATION_PLAN.md)).
- Consolidated digital e-OR cashflow velocity unlocks **AI-underwritten inventory working-capital lines** in future backend releases.

---

## 6. Phase 3 — Deep-Tech Hardware & AI Moat

1. **JCOP4 Asymmetric ECDSA P-256 & HKDF Key Diversification**:
   - Upgrade from prototype shared symmetric Turing keys (`TURING_KEY`, `K_POS_WALLET`) to per-card **HKDF-SHA256 diversified keys** injected via GlobalPlatform SCP03 HSM personalization, plus **hardware ECDSA P-256 signatures** (`KeyPair.ALG_EC_FP` `256-bit` natively accelerated on NXP JCOP4) so merchants verify card authenticity offline using public keys without holding shared secrets.
2. **Adaptive CNN-LSTM Risk-Step-Up Engine**:
   - Extends the thesis Layer-2 **CNN-LSTM** phishing & behavioral anomaly model (`94.1%` F1, `96.3%` AUC-ROC, `< 500 ms` latency in [`SecurityInfoScreen`](../tapatan_app/lib/screens/security_info_screen.dart)) with a user-configurable **Adaptive Risk Step-Up Threshold** (`₱500`, `₱1,000`, `₱2,500`, `₱5,000`) wired directly into `NfcFlowScreen` (`highRiskThreshold`). High-value or anomalous transactions automatically step up to a physical JCOP4 card tap challenge (completely replacing Email/SMS OTP for faster, offline-resilient deployment).
3. **Battery-Free Biometric Metal Pro Card (Hardware Roadmap)**:
   - Dual-interface JCOP4.7 + ultra-thin FPC/IDEX capacitive fingerprint sensor powered entirely by the 13.56 MHz NFC reader RF field (`ISO 14443` energy harvesting) — zero battery, on-chip Match-on-Card template matching (`SW=9000` only for the enrolled thumb), anodized stainless/tungsten core.
4. **Dead-Man's Freeze & Multi-Guardian Recovery**:
   - Stolen/lost card lockdown via local/remote revocation list (`CardRevocationService`), automatic escrow reclaim (`reclaimOfflineTransferFromCard()`), and 2-of-3 trusted-contact co-sign re-binding onto a replacement card.

---

## 7. Phase 4 — Open-Loop Global Ecosystem Scale

1. **Visa / Mastercard BIN Sponsorship & EMV Tokenization**:
   - Dual-AID card applet configuration: `F0 74 61 70 61 74 61 6E 01 01` (**TapatMFAApplet** for offline `TPTX`, Express Micro-Slot, Sar-E SoftPOS, and hardware banking MFA) coexisting with tokenized **EMV Visa/Mastercard (`A0000000031010` / `A0000000041010`)** funded by the owner's unified tap@tan wallet and routed dynamically by active `accountSlot`.
2. **`tap@tan Connect` Open Fintech SDK & Webhooks**:
   - Drop-in hardware 2FA & Tap-to-Pay checkout kit for Philippine banks, coops, payroll apps, and e-commerce platforms — replacing vulnerable SMS OTPs with physical card APDU assertions (`0x84 / 0x88`) and webhook settlement callbacks.
3. **Cross-Border ASEAN NFC / QR Roaming**:
   - Automatic FX lock and routing over bilateral QRPh / PromptPay / PayNow / DuitNow corridors while preserving tap@tan's hardware-backed PIN verification and itemized receipt trail.

---

## 8. Implementation Status & 24-Month Execution Roadmap

| Milestone | Scope & Technical Deliverables | Current Status |
| :--- | :--- | :---: |
| **Core Hardware MFA & `TCW2` Offline Wallet** | JCOP4 `TapatMFAApplet v2.0`, Turing Composition cipher, `TCW2` 64B slot, offline `TPTX` escrow/claim/reclaim, `pos_app` debit write-back, CNN-LSTM dashboard | ✅ **Implemented (`tapatan_app` + `pos_app` + `tapatan_backend`)** |
| **Phase 1 & 2 Commercial Feature Suite** | Dual-Zone Express Micro-Slot, Smart Auto-Routing & Fallback, Programmable Business/Allowance/Fleet Guardrails, Personal ↔ Business Flip, Tap-to-Split (`TPTX`), BIR 12% VAT Digital e-OR & CSV Export, Adaptive Step-Up Threshold, OS Home-Screen Tap Popup | ✅ **Implemented in `tapatan_app` v3.1 (`generational_features.dart`)** |
| **Q1–Q2 (Hardware Hardening & Maya Rails)** | Per-card HKDF key diversification + HSM provisioning, Maya Checkout / Vault / Disbursements webhook adapter ([`TERMINAL_AND_MAYA_INTEGRATION_PLAN.md`](TERMINAL_AND_MAYA_INTEGRATION_PLAN.md)), PostgreSQL migration & TLS cert pinning | 🚧 **Next Engineering Sprint** |
| **Q3–Q4 (Compliance & Closed-Loop Pilot)** | BSP Operator of Payment System (OPS) registration, PCI-MPoC Software POS certification for `pos_app`, Campus/Coop closed-loop Express Transit + Sar-E pilot (5,000 active cards) | 📋 **Planned Pilot** |
| **Q5–Q8 (Biometric Card & Open-Loop Scale)** | Dual-AID JCOP4 + EMV BIN sponsorship, battery-free Match-on-Card Pro batch (`target BOM < $14/card at 50k MOQ`), `tap@tan Connect` SDK partner launch, ASEAN corridor roaming | 📋 **Commercial Expansion** |
