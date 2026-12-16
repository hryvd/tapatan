# tap@tan Ecosystem — Complete Technical & Architectural Documentation

> **Thesis Foundation**: *"A Dual-Layered Security Defense System for NFC-Based Hardware Key Online Banking using CNN-LSTM for Phishing Detection"*  
> **Version**: App `v3.0.0+3` (`tapatan_app`) · Applet `TapatMFAApplet v2.0 (Lean)` · Card Protocol `TCW2` · Sar-E POS `v1.0.0+1` · Backend `tapatan-account-backend v1.0.0`

---

## 1. Executive Summary & Ecosystem Map

**tap@tan** (consumer client codenamed **Bantay / tap@tan**) paired with **Sar-E** (`pos_app`, merchant Smart POS) is a hardware-backed mobile banking, offline-capable NFC payment, and sari-sari store POS ecosystem. Instead of storing static credentials or relying purely on SMS/app OTPs, every user account binds cryptographically to an **NXP JCOP4 J3R150** dual-interface Java Card smart card running **`TapatMFAApplet v2.0 (Lean)`**.

### Key Problems Solved
1. **Phishing & Account Takeover Mitigation**: Authenticates both users and payments via mutual challenge-response APDU proofs (`0x84` / `0x88`) paired with a Layer-2 **CNN-LSTM** phishing URL and behavioral anomaly detection model.
2. **Offline-First Merchant & P2P Money Movement**: Allows an armed smart card (`TCW2` `ACTIVE` state) to execute balance-verified NFC checkouts on **Sar-E POS** and transfer money via signed **`TPTX-XXXXX-XXXXX-XXXXX`** vouchers to another `tapatan_app` phone even in zero-connectivity rural areas, reconciling safely with monotonic sequence counters (`walletSeq`) and an anti-replay ledger when online.
3. **Configurable Multi-Account Backend**: Guarantees zero hardcoded/placeholder fallback (`"richard@tapat.ph"` explicitly blocked) across sign-outs and device reboots through authoritative persistence in `tapatan_backend`.

### Repository Directory Map

| Module | Path | Language / Framework | Purpose |
| :--- | :--- | :--- | :--- |
| **Consumer Mobile App** | [`tapatan_app/`](../tapatan_app/) | Flutter (`3.44.0`, Dart `^3.7.0`, Riverpod) | Card Forge onboarding, eKYC (ID scan + ML Kit face liveness), PIN/NFC unlock, 3D JCOP4 card stage, offline vouchers, Sar-E storefront simulator, Analytics, Security Center. |
| **Merchant POS App** | [`pos_app/`](../pos_app/) | Flutter (Dart `^3.5.0`, Riverpod, SQLite, Firebase, TFLite) | Offline-first sari-sari store checkout, barcode + TFLite camera item recognition, Listahan customer credit ledger, analytics/PDF reports, and `PosNfcService` card checkout. |
| **Account & Settlement Server** | [`tapatan_backend/`](../tapatan_backend/) | Node.js (`>= 18.0.0`, zero npm runtime deps) | Configurable account registration, salted SHA-256 PIN verification, card UID/`cardId` login resolution, profile/card/transaction sync, `TPTX` voucher settlement ledger, and idempotent POS debit settlement. |
| **JavaCard Applet & Tools** | [`tapatan_card_applet/`](../tapatan_card_applet/) | JavaCard `TapatMFAApplet.java` + PC/SC Java | On-chip APDU state machine, OwnerPIN lock, hardware TRNG, Turing Multi-Tape Composition cipher, 128B EEPROM slot, GlobalPlatform installer (`install_applet.bat`), and PC/SC test harness. |
| **CI/CD Pipeline** | [`.github/workflows/build-ios.yml`](../.github/workflows/build-ios.yml) | GitHub Actions (`ubuntu-latest` + `macos-15`) | Runs static analysis, 31 `tapatan_app` tests, `pos_app` protocol tests, `node -c server.js`, Android release APK build, and macOS unsigned iOS `.ipa` build. |
| **Terminal & Maya Plan** | [`docs/TERMINAL_AND_MAYA_INTEGRATION_PLAN.md`](TERMINAL_AND_MAYA_INTEGRATION_PLAN.md) | Architecture Blueprint | End-to-end plan connecting card-bound account slots (`TCW2`) to Sar-E, SmartPOS, USB PC/SC readers, and automated Maya Business / QRPh / InstaPay / Vault rails. |
| **Generational Leap Plan** | [`docs/TAPATAN_GENERATIONAL_LEAP_INNOVATION_PLAN.md`](TAPATAN_GENERATIONAL_LEAP_INNOVATION_PLAN.md) | Product & Innovation Blueprint | 4-phase consumer, MSME Business OS, deep-tech JCOP4/Biometric/CNN-LSTM, and open-loop BIN/SDK roadmap + implementation status. |

---

## 2. End-to-End System Architecture

```mermaid
flowchart TD
    Card["NXP JCOP4 J3R150 Smart Card (AID F07461706174616E0101)"]
    Consumer["tapatan_app (Android IsoDep / iOS CoreNFC)"]
    POS["pos_app Sar-E POS (Android IsoDep NFC + SQLite + TFLite)"]
    Backend["tapatan_backend (Node.js HTTP Port 4000 / accounts_db.json)"]
    PCSC["PC/SC USB Tools (gp.jar + test_applet_pcsc.java)"]
    Maya["Planned External Rails: Maya Business / QRPh / InstaPay"]

    Consumer -- "ISO 7816-4 APDUs (Turing Frame 'T','M' + TCW2)" --> Card
    POS -- "ISO-DEP APDUs (SELECT, AUTH 0x88, GET DATA 0xCA, STORE DATA 0xE2)" --> Card
    PCSC -- "GlobalPlatform CAP Install & Hardware Telemetry" --> Card

    Consumer -- "REST JSON: Register, Login-Card, Sync, Voucher & POS Settle" --> Backend
    POS -. "Online-First Terminal Auth & Offline Settle Sync (Planned Extension)" .-> Backend
    Backend -. "Automated Maya Checkout / Vault / Disbursements (Planned)" .-> Maya
```

---

## 3. Hardware Smart Card Layer (`tapatan_card_applet`)

The physical security root runs **`TapatMFAApplet v2.0 (Lean)`** ([`TapatMFAApplet.java`](../tapatan_card_applet/src/com/tapatan/card/TapatMFAApplet.java)) installed on **NXP JCOP4 J3R150** (and compatible Feitian JavaCard) smart cards via GlobalPlatformPro.

### 3.1 Applet Constants
- **Applet AID**: `F0 74 61 70 61 74 61 6E 01 01` (`"F0tapat\x61n\x01\x01"`)
- **Primary EEPROM Slot**: `storedData` byte array of `MAX_TOKEN_SIZE = 128` bytes
- **Factory Unprovisioned Payload**: `{"tapatan_id":"TAPAT_JCOP4_8821"}` (notably has ASCII `'t'` at byte offset `2`, enabling zero-reflash fast detection)
- **Hardware OwnerPIN**: `PIN_MAX_TRIES = 5`, `PIN_MAX_SIZE = 8`, factory default `'123456'`
- **Telemetry Counters**: 16-bit `writeCounter` (incremented on `0xE2`) and 16-bit `authCounter` (incremented on `0x88`)

### 3.2 ISO 7816-4 APDU Command Set

| Instruction | INS | P1 | P2 | Input Data (`Lc`) | Response Payload | Purpose |
| :--- | :---: | :---: | :---: | :--- | :--- | :--- |
| **`SELECT`** | `0xA4` | `0x04` | `0x00` | AID (10B) | `"TPT4"` (4B) + `cardNonce` (8B) | Selects applet & emits 12-byte Turing handshake banner (`Le=00`). |
| **`SELECT` (Fast Identity)** | `0xA4` | `0x04` | `0x01` | AID (10B) | `'T','M'` Turing frame (identity / `TCW2`) | Single-tap read optimization (`P2=0x01`); falls back to `DEFAULT_IDENTITY_JSON` if `storedData[2] != 't'`. |
| **`GET CHALLENGE`** | `0x84` | `0x00` | `0x00` | — (`Le=0x08`) | `cardNonce` (8B TRNG) | Generates fresh 8-byte hardware random challenge (`ALG_SECURE_RANDOM`). |
| **`INTERNAL AUTHENTICATE`** | `0x88` | `0x00` | `0x00` | `'T','M'` frame of `cardNonce(8B) + termNonce(8B)` | `'T','M'` frame re-sealing the 16B challenge | Proves physical possession of `TURING_KEY` and increments `authCounter`. |
| **`VERIFY PIN`** | `0x20` | `0x00` | `0x80` | `Lc=0` (query) or PIN ASCII bytes | Empty (`SW=9000`) or `0x63Cx` / `0x6983` | Verifies hardware OwnerPIN (`0x63C0 | triesLeft` on mismatch or `Lc=0`). |
| **`CHANGE PIN`** | `0x24` | `0x00` | `0x00` | 4–8 ASCII PIN bytes | Empty (`SW=9000`) or `0x6700` | Updates OwnerPIN in EEPROM and resets retry counter. |
| **`STORE DATA`** | `0xE2` | `0x00`/`0x01` | `0x00` | `'T','M'` Turing frame (`<=128B` plain) | Empty (`SW=9000`) or `0x6982` | Verifies TMAC, decrypts into `storedData` EEPROM, increments `writeCounter`. |
| **`GET DATA`** | `0xCA` | `0x00`/`0x01` | `0x00` | — (`Le=0x00`) | `'T','M'` Turing frame of `storedData` | Reads encrypted `TCW2` wallet or identity (`P1=0x01` allows factory fallback). |
| **`GET DATA` (Telemetry)** | `0xCA` | `0x03` | `0x00` | — (`Le=0x00`) | `'T','M'` frame of 8 telemetry bytes | Returns `[major(0x02), minor(0x00), hasData, pinTries, writeHi, writeLo, authHi, authLo]`. |

### 3.3 Hardware Installation & PC/SC Verification
- **Flashing**: [`tapatan_card_applet/install_applet.bat`](../tapatan_card_applet/install_applet.bat) invokes `java --add-modules java.smartcardio -cp scratch/gp.jar scratch/upload_applet.java` to load [`deliverables/TapatMFAApplet.cap`](../tapatan_card_applet/deliverables/TapatMFAApplet.cap).
- **Diagnostics**: [`tapatan_card_applet/test_applet_pcsc.java`](../tapatan_card_applet/test_applet_pcsc.java) tests `SELECT (0xA4)`, writes/reads a **117-byte `TCW2` envelope**, verifies unauthenticated payloads return `0x6982`, validates `0x88` mutual authentication, checks `P1=0x03` telemetry (`v2.0`), and restores factory identity.

---

## 4. Cryptographic Protocols

### 4.1 Turing Multi-Tape State-Transition Composition ($\mathcal{T}$)
Implemented identically across **JavaCard** (`TapatMFAApplet.java`), **PC/SC Tester** (`test_applet_pcsc.java`), **Consumer App** (`turing_composition_cipher.dart`), and **POS App** (`pos_nfc_service.dart`):

$$\mathcal{T} = \delta_{\text{MAC}} \circ \delta_{\text{tape}} \circ \delta_{\text{init}}$$

- **Wire Frame (`14 + N` bytes)**:
  - Bytes `0..1`: Magic header `'T'`, `'M'` (`0x54, 0x4D`)
  - Bytes `2..9`: 8-byte per-transmission random `nonce`
  - Bytes `10..13`: 4-byte `TMAC` derived from XOR composition of the final 8-byte Turing state `[S0^S4^0x54, S1^S5^0x50, S2^S6^0x54, S3^S7^0x34]`
  - Bytes `14..14+N-1`: Duplex stream-encrypted & state-feedback ciphertext
- **Reject Policy**: Any forged `STORE DATA` or mutated frame byte triggers `SW_SECURITY_STATUS_NOT_SATISFIED` (`0x6982`) on the card and `null` decode on mobile/POS.

### 4.2 Zero-Reflash `TCW2` Card-as-Wallet & Offline Transfer Protocol
Defined in [`tapatan_app/lib/services/card_wallet_protocol.dart`](../tapatan_app/lib/services/card_wallet_protocol.dart) and mirrored in read/debit-only form inside [`pos_app/lib/application/card_wallet_protocol.dart`](../pos_app/lib/application/card_wallet_protocol.dart).

To stay strictly inside the card's **128-byte** slot while retaining compatibility with `P2=0x01` (`storedData[2] == 't'`), all wallet state packs into a **64-byte binary record** Base64URL-encoded (no `=`, 86 chars) inside `{"t":"<cardId<=25B>","w":"<86B>"}` (total `<= 128` UTF-8 bytes):

| Byte Range | Size | Field | Encoding & Semantics |
| :---: | :---: | :--- | :--- |
| `0` | 1B | `verStatus` | High nibble: protocol version `0x2`. Low nibble: `0x0=IDLE`, `0x1=ACTIVE`, `0x2=OFFLINE_XFER`, `0x3=ACTIVE_AND_XFER`, `0xF=REVOKED`. |
| `1` | 1B | `acctFlags` | Low nibble: `accountSlot` (`0..15`). High nibble bits: `0x10=posAllowed`, `0x20=tapToPay`, `0x40=singleTapAutoLock`, `0x80=pinVerified`. |
| `2..5` | 4B | `accountHash` | `SHA-256("TAPAT_ACCT|" + email.trim().toLowerCase())[0..3]` |
| `6..17` | 12B | `handle` | Null-padded ASCII `@handle` (without leading `@`, lowercase `[a-z0-9._-]`) |
| `18..21` | 4B | `balanceCentavos` | `uint32` big-endian spendable card balance in centavos |
| `22..25` | 4B | `spendLimitCentavos` | `uint32` big-endian per-transaction or active-window cap (0 = unlimited) |
| `26..29` | 4B | `activeUntilEpoch` | `uint32` big-endian UTC Unix seconds (default 5-minute window when armed) |
| `30..31` | 2B | `walletSeq` | `uint16` big-endian monotonic anti-replay counter |
| `32..47` | 16B | `maskedVoucher` | `plainVoucher[16] XOR mask[16]`, where `plainVoucher = txId(8B) + amountCentavos(4B) + expiresAtEpoch(4B)` (opaque to POS) |
| `48..55` | 8B | `appTxTag` | `HMAC-SHA256(K_APP_XFER, "TAPAT_OFFLINE_V2" + normUid + cardId + bytes[2..17] + plainVoucher)[0..7]` |
| `56..63` | 8B | `posStateTag` | `HMAC-SHA256(K_POS_WALLET, "TAPAT_POS_STATE_V2" + normUid + cardId + bytes[0..31])[0..7]` |

#### Cryptographic Key Separation
- **`K_POS_WALLET`** (`SHA-256("TAPAT_POS_WALLET_DOMAIN_KEY_V2_2026")`): Shared between `tapatan_app` and `pos_app`. Authorizes Sar-E POS to validate active state and rewrite `[0..31]` + `[56..63]` on checkout while leaving `[32..55]` untouched.
- **`K_APP_XFER`** (`SHA-256("TAPAT_APP_EXCLUSIVE_XFER_KEY_V2_2026")`): Present **exclusively inside `tapatan_app`** (omitted from `pos_app` and `PosCardWalletCodec`), guaranteeing offline money transfer vouchers (`TPTX-XXXXX-XXXXX-XXXXX`, 15 Crockford Base32 chars carrying 8-byte random `txId` + 1-byte checksum) can only be forged-checked and claimed inside `tapatan_app`.

#### Offline Reconciliation & Anti-Replay Ledger
- [`OfflineVoucherLedger`](../tapatan_app/lib/services/offline_voucher_ledger.dart) persists:
  1. `redeemedEntries`: prevents any device from claiming the same `TPTX` code twice offline, synced remotely via `POST /api/vouchers/settle`.
  2. `escrowedVouchers`: tracks outgoing vouchers loaded on the sender's physical card so unclaimed money can be refunded (`reclaimOfflineTransferFromCard()`).
  3. `snapshots`: stores `{ cardId, balanceCentavos, walletSeq }` on the phone so the next NFC tap automatically computes `reconciledCentavos = snapshot.balanceCentavos - cardRecord.balanceCentavos` when `cardRecord.walletSeq > snapshot.walletSeq`, deducting offline POS spend cleanly from the owner's `UserNotifier` & backend ledger and reporting idempotently to `POST /api/pos/settle`.

---

## 5. Consumer Mobile Application (`tapatan_app` — v3.0.0+3)

### 5.1 Visual System (UI v2.0 Design Language)
- **Palette ([`tokens.dart`](../tapatan_app/lib/ui/tokens.dart))**: Light-mode frosted ocean canvas (`T.bg = #F2F7F9`, `T.obsidian = #080D14`, `T.teal = #0D9488`, `T.sky = #0EA5E9`), translucent frosted `Glass` cards (`GlassKind.glass | strong | tint | pill`), and `BtnLiquidGradient`.
- **Bundled Offline Typography**: Static `.ttf` weights registered in [`pubspec.yaml`](../tapatan_app/pubspec.yaml) for **`PlusJakartaSans`** (w400–w800 UI sans) and **`JetBrainsMono`** (w400–w700 technical/PIN/APDU labels), with **`Etna.otf`** reserved strictly for the staggered `tap @ tan` brand lockup.
- **Choreographed Motion & Hero Card Flights**:
  - [`SplashIntro`](../tapatan_app/lib/ui/tapatan_brand.dart): Single-controller `2400ms` vault door split painted directly over the live light-mode `AuthScreen` (`_splashReveal`).
  - [`TapatCard3D`](../tapatan_app/lib/ui/tapat_card_3d.dart): Hardware-tilting 3D Obsidian JCOP4 card with interpolated `CardCameraPose`, damped pointer spring-back, animated 6-pad 24k EMV contact pads, gyro/touch parallax, and shared **`Hero(tag: 'tapat-hero-card')`** Shuttle flight (`buildCardHeroFlightShuttle` + `CardFlightPageRoute` in [`motion.dart`](../tapatan_app/lib/ui/motion.dart)).

### 5.2 Screen & User Flow Architecture

| Screen | File | Responsibilities |
| :--- | :--- | :--- |
| **Auth, Splash & Card Forge** | [`auth_screen.dart`](../tapatan_app/lib/screens/auth_screen.dart) | Vault-split intro; 3-slide swipeable landing carousel; dedicated remembered-account **Quick Unlock** (direct 6-digit PIN auto-submit OR passive JCOP4 NFC tap); multi-account **Hardware Sign In** (`Switch`); **4-Stage Card Forge Sign Up** (1: `@handle` engrave, 2: Silicon X-Ray layer blueprint, 3: 6-pad gold PIN solder + confirm, 4: KYC capture + Face liveness + NFC bind). |
| **Main App Shell** | [`main_shell.dart`](../tapatan_app/lib/screens/main_shell.dart) | Bottom pill glass navigation (`Home`, `Cards`, `Sar-E`, `Analytics`, `Profile`), directional transitions, `HeroMode` gating, and animated overlays (`NfcUnlockScreen`, `NfcFlowScreen`). |
| **Home & Wallet Pocket** | [`home_screen.dart`](../tapatan_app/lib/screens/home_screen.dart) | Stitched Ocean-Teal `_WalletPocketHero` containing the sliding `TapatCard3D` (`Tap to Activate Card` / armed 5:00 countdown / `Hold · Tuck` disarm), Cash In, Send / Claim Offline `TPTX` Transfers (`ChipWalletSheet`), Activity list, and Quick Links. |
| **Cards Stage** | [`virtual_cards_screen.dart`](../tapatan_app/lib/screens/virtual_cards_screen.dart) | Swipeable 3D physical JCOP4 + virtual Visa/Mastercard stack, tap-to-flip back face with CVV/UID/token reveal timer, Silicon X-Ray exploded view, card freeze, and slot/chip management. |
| **Arm / Unlock Flow** | [`nfc_unlock_screen.dart`](../tapatan_app/lib/screens/nfc_unlock_screen.dart) | 6-digit PIN OR JCOP4 APDU activation (`activateCardWallet`), reconciling any offline POS spends automatically. |
| **Tap-to-Pay Checkout** | [`nfc_flow_screen.dart`](../tapatan_app/lib/screens/nfc_flow_screen.dart) | Risk-tiered payment authorization (`< ₱100` micro, `₱100–499` low PIN, `₱500–999` medium PIN, `>= ₱1000` high OTP + PIN), mutual Turing handshake & APDU token write. |
| **Sar-E Storefront & Profile & Analytics** | [`sare_screen.dart`](../tapatan_app/lib/screens/sare_screen.dart), [`analytics_screen.dart`](../tapatan_app/lib/screens/analytics_screen.dart), [`profile_screen.dart`](../tapatan_app/lib/screens/profile_screen.dart) | In-app store cart checkout with tap@tan card, fl_chart analytics, single-tap auto-lock setting, PIN change, backend settings modal, and sign-out (`AuthScreen` Quick Unlock preserve). |
| **Security Center** | [`security_info_screen.dart`](../tapatan_app/lib/screens/security_info_screen.dart) | Interactive Overview, STRIDE matrix, NFC Key hardware details, and CNN-LSTM model architecture & metrics viewer. |

### 5.3 On-Device eKYC Pipeline
- **ID Document Capture & Verification** ([`camera_capture_overlay.dart`](../tapatan_app/lib/screens/camera_capture_overlay.dart) + [`id_document_analyzer.dart`](../tapatan_app/lib/services/id_document_analyzer.dart)): Positions scan controls cleanly below the ID frame; runs isolate-based luminance, contrast, glare ratio, dark ratio, and 4-neighbor Laplacian sharpness checks, followed by Google ML Kit `TextRecognizer` (keywords/MRZ/structured IDs/dates) + `FaceDetector` portrait ratio screening (accepts government IDs & passports, rejects blurry/glared/dark captures and selfies).
- **Live Face Liveness** ([`face_liveness_screen.dart`](../tapatan_app/lib/screens/face_liveness_screen.dart)): Stepwise ML Kit face-detection check (`Center -> Blink -> Smile / Confirm`).

### 5.4 Cross-Platform NFC Configuration
- **Android** ([`AndroidManifest.xml`](../tapatan_app/android/app/src/main/AndroidManifest.xml)): `android.permission.NFC`, `CAMERA`, `INTERNET`; `IsoDepAndroid` (`NfcPollingOption.iso14443`) foreground Reader Mode. Note: `usesCleartextTraffic="true"` is enabled during local development for `http://<LAN-IP>:4000` backend testing.
- **iOS CoreNFC** ([`Info.plist`](../tapatan_app/ios/Runner/Info.plist) + [`Runner.entitlements`](../tapatan_app/ios/Runner/Runner.entitlements)): Declares `TAG` and `NDEF` session formats, `NFCReaderUsageDescription`, and `com.apple.developer.nfc.readersession.iso7816.select-identifiers` (`F07461706174616E0101` + GlobalPlatform `A000000151000000`), with fallback verification in `JcopApduService._verifyPreselectedIosApplet` when CoreNFC restricts explicit `00 A4 04` re-selection.

---

## 6. Merchant POS Application (`pos_app` / Sar-E v1.0.0+1)

[`pos_app/`](../pos_app/) is the dedicated **merchant terminal application** for sari-sari stores:

- **Offline-First Storage**: **SQLite (`sqflite`)** database with DAOs (`product_dao`, `transaction_dao`, `customer_dao`, `credit_dao`, `user_dao`) and background **Firebase Firestore** sync (`sync_provider`) when connectivity resumes.
- **AI Product Scanning**: On-device **TFLite (`tflite_flutter ^0.11.0`)** product classification paired with **`mobile_scanner`** live barcodes and fallback manual entry.
- **Listahan (Utang / Credit Ledger)**: Customer-level credit tracking, partial payments, and repayment logs.
- **NFC Checkout Enforcement ([`PosNfcService`](../pos_app/lib/application/pos_nfc_service.dart) + [`PosCardWalletCodec`](../pos_app/lib/application/card_wallet_protocol.dart))**:
  1. Executes `SELECT (0xA4)` -> `GET CHALLENGE (0x84)` / `INTERNAL AUTH (0x88)` mutual Turing check -> `GET DATA (0xCA)` -> verifies `posTagValid` under `K_POS_WALLET`.
  2. Enforces 7 explicit outcome codes: `approved`, `legacy_card`, `tampered_state`, `card_revoked`, `card_inactive`, `activation_expired`, `insufficient_balance`, `spend_limit_exceeded`.
  3. On approval with positive checkout amount, deducts `debitCentavos` on the card EEPROM (`STORE DATA 0xE2`, incrementing `walletSeq`, keeping opaque voucher `[32..55]` intact, and clearing `activeUntilEpoch` if `singleTapAutoLock` is set).

---

## 7. Account & Settlement Backend (`tapatan_backend`)

[`tapatan_backend/server.js`](../tapatan_backend/server.js) provides an atomic HTTP/JSON API listening on `0.0.0.0:4000` (with CORS headers, 2 MB JSON cap, timing-safe SHA-256 PIN verification, and temp-file atomic rename writes to `data/accounts_db.json`).

### 7.1 Configurable Policy Rules (`config/account_rules.json`)
`port (4000)`, `initialWalletBalance (5000.0 PHP)`, `pinMinLength (4)`, `pinMaxLength (6)`, `maxPinRetries (5)`, `requirePinOnEmailLogin (true)`, `autoCreateAccountOnUnknownEmailLogin (false)`, `strictCardToAccountBinding (true)`, `allowCardRebindOnSignup (true)`, `syncCardHolderNameWithAccount (true)`, and `blockedPlaceholderNames/Emails` (`richard`, `cardholder`, `richard@tapat.ph`).

### 7.2 REST API Endpoints (Implemented)

| Method & Path | Purpose | Key Behavior |
| :--- | :--- | :--- |
| `GET /api/health` | Service status | Returns service name, `accountCount`, and active `config`. |
| `GET /api/config`, `PUT /api/config` | Read / update rules | Persists live rule edits to `config/account_rules.json`. |
| `GET /api/accounts` | Account directory | Returns account summaries without exposing `pinHash`/`pinSalt`. |
| `POST /api/accounts/register` | Create account | Validates name/email/PIN, enforces card binding policy, creates primary `Tapat JCOP4` card and initial ledger tx. |
| `POST /api/accounts/login` | Email + PIN sign-in | Constant-time PIN verification, retry lockout (`423`), restores full account + synced virtual cards. |
| `POST /api/accounts/login-card` | Card UID / ID login | Resolves account in strict priority: `cardId` -> `jcopCardUid` -> `ownerEmail` -> demo `TAPAT_JCOP4_8821`. Never fabricates fallback accounts. |
| `GET /api/accounts/:email` | Fetch account | Returns sanitized account object by normalized email. |
| `PUT /api/accounts/:email/sync` | Sync wallet state | Updates name, phone, balance, `cardId`, `jcopCardUid`, transactions, cards, PIN retries. |
| `POST /api/accounts/:email/change-pin` | Rotate PIN | Verifies `currentPin`, saves new random salt + SHA-256 hash. |
| `POST /api/accounts/:email/bind-card` | Bind hardware card | Unbinds card from prior owners if present, sets `ENROLLED`, syncs card holder name. |
| `DELETE /api/accounts/:email` | Remove account | Deletes account record from `accounts_db.json`. |
| `POST /api/vouchers/settle` | Claim `TPTX` voucher | Global anti-replay check on `tptxId` (returns `409 alreadyRedeemed` if previously claimed). |
| `GET /api/vouchers/:tptxId` | Lookup voucher | Reports `{ redeemed, settlement }` for status verification. |
| `POST /api/pos/settle` | Settle POS debit | Idempotently records offline/online card debit keyed by `${cardId}:${walletSeq}`. |

---

## 8. Security Architecture, Dual-Layer AI & Production Hardening

### 8.1 Dual-Layer Defense Model (as Documented in [`SecurityInfoScreen`](../tapatan_app/lib/screens/security_info_screen.dart))
- **Layer 1 (Hardware Element)**: JCOP4 J3R150 + `TapatMFAApplet` prevents unauthorized passive cards, APDU tampering, and PIN brute-forcing (`OwnerPIN` retry lockout).
- **Layer 2 (CNN-LSTM Heuristics)**: Convolutional lexical URL feature extractor + LSTM transaction sequence anomaly screening, evaluated on PhishTank + UCI phishing datasets (`80/20` stratified split) with target metrics reported in `SecurityInfoScreen`: **Precision 93.2%**, **Recall 95.1%**, **F1 Score 94.1%**, **AUC-ROC 96.3%**, **Latency < 500 ms**.
- **STRIDE Coverage**: Covers Spoofing (unique session nonces + TLS pinning), Tampering (Turing TMAC + `TCW2` HMAC tags), Repudiation (monotonic `walletSeq` + signed settlements), Information Disclosure (short ~4 cm NFC range + masked offline vouchers), DoS (applet auto-reset on `SELECT`), and Elevation of Privilege (CNN-LSTM scanner + server validation).

### 8.2 Essential Hardening Before Production Money Launch
1. **Per-Card Diversified Keys**: Currently `TURING_KEY`, `K_POS_WALLET`, and `K_APP_XFER` use shared thesis prototype secrets. Production cards must inject per-card diversified keys derived via `HKDF(MasterHSMKey, cardUid)` during GlobalPlatform SCP personalization, paired with authenticated backend signature validation.
2. **TLS & Database Migration**: Disable `android:usesCleartextTraffic="true"`, enforce HTTPS/TLS 1.3 + certificate pinning, and migrate `accounts_db.json` to ACID **PostgreSQL** with row-level locking.
3. **Production Firebase / Server Auth**: Replace local client PIN checks during online operations with short-lived signed JWT/OIDC session tokens.

---

## 9. POS Terminal & Automated Maya Business Integration Summary

To move from prototype wallets to live **Sar-E POS terminal access to card-bound accounts and automated PHP settlement via Maya Business**, the architecture avoids storing Maya/bank secrets on the 128-byte smart card and instead uses `TCW2`'s **`accountSlot` (`0..15`)** + **`cardId` / `jcopCardUid`** + **`cryptogramHex`**:

1. **Terminal Access Flow**: Any registered terminal (`pos_app` Android SoftPOS, Sunmi P2 / PAX A920 SmartPOS, Maya ECR kit under NDA, or USB PC/SC reader bridge) authenticates the card via `0xA4 -> 0x88 -> 0xCA`, enforces local `TCW2` status (`ACTIVE`), and sends `POST /api/terminals/authorize` with `accountSlot` & Turing proof. When offline, `pos_app` deducts card EEPROM (`walletSeq + 1`) and queues idempotent sync to `/api/pos/settle`.
2. **Automated Maya Business Rails**:
   - **Customer Cash-In (Slot 0 Ledger)**: **Maya Checkout / Pay with Maya / Dynamic QRPh** generates checkout URLs -> **`POST /api/webhooks/maya`** verifies `PAYMENT_SUCCESS` (re-querying Maya with Secret Key + deduplicating IDs) and credits `account.balance`.
   - **Bound Stored Card Pull (Slot 1..15)**: **Maya Vault** tokenizes customer Visa/Mastercard references cleanly server-side so an online POS tap on `accountSlot = 1` triggers a live Maya Vault MIT payment within the cardholder's active spend limit.
   - **Automated Merchant Settlement**: Scheduled cron or instant cashout sweeps merchant `pendingPayableCentavos` via **Maya Business Disbursements / InstaPay** directly to the sari-sari store's Maya Wallet or Philippine bank account.

> See the full schemas, REST endpoint payloads, Maya sandbox test details (`+639900100900` / OTP `123456`), ECR NDA process, rail comparison table, and 4-phase rollout in [**`docs/TERMINAL_AND_MAYA_INTEGRATION_PLAN.md`**](TERMINAL_AND_MAYA_INTEGRATION_PLAN.md).

---

## 10. Build, Test & CI/CD Runbook

### 10.1 Automated Verification Suites

| Suite | Command | Verified Coverage |
| :--- | :--- | :--- |
| **`tapatan_app` Static & Widget Tests** | `cd tapatan_app; dart analyze; flutter test` | **31/31 tests pass**: `AccountBackendService`, `TapatanCardWalletCodec` (`TCW2`, `TPTX`, anti-replay), `IdDocumentAnalyzer` quality & OCR/portrait checks, iOS CoreNFC `Info.plist`/entitlements/APDU length, UI v2.0 tokens, `SplashIntro`, 4-stage Card Forge, Quick Unlock 6-digit PIN auto-login, `Hero` tags, `HomeScreen`, `SecurityInfoScreen`, `NfcFlowScreen`, `Card3D`. |
| **`pos_app` Protocol Tests** | `cd pos_app; flutter test test/card_wallet_protocol_test.dart` | **3/3 tests pass**: Cross-app golden vector interoperability with `tapatan_app`, all 7 checkout validation/rejection codes (`legacy_card`, `tampered_state`, `card_revoked`, `card_inactive`, `activation_expired`, `insufficient_balance`, `spend_limit_exceeded`), and `walletSeq` debit write-back preserving opaque voucher bytes `[32..55]`. |
| **`tapatan_backend` Smoke Test** | `cd tapatan_backend; node -c server.js; npm test` | Verifies account registration, balance/tx sync, re-login persistence, UID card resolution ignoring `"richard@tapat.ph"`, and clean unknown-email 404 handling. |
| **JCOP4 Hardware PC/SC Test** | `cd tapatan_card_applet; java -cp . test_applet_pcsc` | Verifies physical JCOP4 card over USB reader (`TPT4`, 117B `TCW2`, `0x6982` anti-tamper, `0x88` mutual auth, `P1=0x03` v2.0 telemetry). |

### 10.2 GitHub Actions CI/CD ([`build-ios.yml`](../.github/workflows/build-ios.yml))
Triggered automatically on pushes to `master`, `main`, and `ui-v2` modifying `tapatan_app/**`, `pos_app/**`, `tapatan_backend/**`, or `.github/workflows/build-ios.yml`:
1. **`Build Release Android APK & Protocol Checks` (`ubuntu-latest`)**: Installs Java 21 + Flutter `3.44.0`, accepts Android SDK licenses (`platforms;android-36`, `build-tools;35.0.0`), runs `tapatan_app` `flutter analyze` + `flutter test`, runs `pos_app` `card_wallet_protocol_test.dart`, checks `node -c tapatan_backend/server.js`, builds `app-release.apk` with `-Xmx3072m`, and uploads **`tapatan-app-v3-android-apk`** (latest verified size: `61,088,662` bytes on commit `bab5a4f0`).
2. **`Build Unsigned iOS IPA on macOS (v3)` (`macos-15`)**: Runs `flutter analyze` + `flutter test`, precaches iOS tools, runs `pod install --repo-update`, builds `Runner.app` (`flutter build ios --release --no-codesign`), zips `Payload/Runner.app` into `tapatan-app-v3-ios.ipa`, and uploads **`tapatan-app-v3-ios-ipa`** (latest verified size: `38,348,069` bytes on commit `bab5a4f0`).

### 10.3 Local Release Artifacts (`builds/`)
- [`builds/tapatan-app-v3-polished-release.apk`](../builds/tapatan-app-v3-polished-release.apk) (`124,452,206` bytes) — Latest release APK of `tapatan_app` with continuous vault-split `SplashIntro`, offline `PlusJakartaSans`/`JetBrainsMono`, 3D card `Hero` transitions, and `TCW2` wallet protocol.
- [`builds/tapatan-app-v3-wallet-release.apk`](../builds/tapatan-app-v3-wallet-release.apk) (`124,183,743` bytes) — Prior wallet milestone release APK.
- [`builds/pos-app-wallet-release.apk`](../builds/pos-app-wallet-release.apk) (`132,192,412` bytes) — Release APK of `pos_app` (Sar-E POS with `TCW2` debit write-back).
