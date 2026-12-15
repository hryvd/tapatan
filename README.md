# tap@tan Ecosystem — Hardware-Backed NFC Payment & Sar-E POS Suite

> **"A Dual-Layered Security Defense System for NFC-Based Hardware Key Online Banking using CNN-LSTM for Phishing Detection"**
>
> Complete ecosystem combining an NXP **JCOP4 J3R150** Java Card applet (`TapatMFAApplet v2.0`), the **`tapatan_app`** consumer wallet (Flutter, Android & iOS CoreNFC), the **`pos_app` (Sar-E)** offline-first merchant POS (Flutter + SQLite + TFLite + NFC), and the **`tapatan_backend`** configurable account & settlement service (Node.js).

---

## Documentation Index

| Document | Audience | Contents |
| :--- | :--- | :--- |
| [**Full Project Documentation**](docs/TAPATAN_FULL_DOCUMENTATION.md) | Thesis Panel, Engineers, Security Auditors | Complete architecture, JCOP4 JavaCard applet & APDU specs, Turing Composition cipher, `TCW2` Card-as-Wallet & offline transfer protocol, mobile & POS apps, backend APIs, STRIDE & CNN-LSTM security evaluation, CI/CD, and integration overview. |
| [**POS Terminal & Automated Maya Business Integration Plan**](docs/TERMINAL_AND_MAYA_INTEGRATION_PLAN.md) | Backend, POS, Payments & Compliance Engineers | Deep-dive blueprint for linking card-bound accounts (`accountSlot` / `accountHash`) to live POS terminals (`pos_app`, Sunmi/PAX SmartPOS, Maya ECR NDA kit, PC/SC USB bridge) and automating Philippine rails via **Maya Business** (Checkout, Pay with Maya / QRPh, Vault tokenization, Webhooks, InstaPay/Maya Disbursements). |
| [**Backend Quick Reference**](tapatan_backend/README.md) | Backend Developers | Configurable `account_rules.json` options and local Node.js server endpoints. |
| [**Sar-E POS Quick Reference**](pos_app/README.md) | POS Developers | Sar-E POS overview, SQLite DAOs, Listahan credit ledger, and TFLite scanner setup. |
| [**JCOP4 NFC Hardware Plan**](JCOP_NFC_Implementation_Plan.md) | Smart-Card Engineers | Hardware personalization and APDU integration notes for JCOP4 J3R150. |

---

## Repository Structure

```text
THESIS/
├── tapatan_app/                  # Consumer Wallet & MFA App (Flutter 3.44 / Dart ^3.7.0, v3.0.0+3)
│   ├── lib/
│   │   ├── main.dart             # App theme (PlusJakartaSans) & Hero card route config
│   │   ├── providers/            # Riverpod UserNotifier (balance, TCW2 slots, escrow, snapshots)
│   │   ├── screens/              # Auth (SplashIntro, 4-stage Card Forge, Quick Unlock), Home, Cards, Sar-E, Analytics, Profile, Security, NFC flows, KYC
│   │   ├── services/             # JcopApduService, NfcService, TuringCompositionCodec, CardWalletProtocol (TCW2), OfflineVoucherLedger, AccountBackendService, IdDocumentAnalyzer
│   │   └── ui/                   # UI v2.0 tokens, frosted glass widgets, 3D Obsidian JCOP4 card, CardFace, motion shuttles
│   ├── test/                     # 31 automated tests (account backend, TCW2, ID analyzer, iOS CoreNFC config, widgets)
│   └── android/ & ios/           # ISO-DEP NFC permissions + CoreNFC Info.plist / Runner.entitlements
│
├── pos_app/                      # Sar-E Smart POS & Store Manager (Flutter, v1.0.0+1)
│   ├── lib/
│   │   ├── application/          # PosNfcService, PosCardWalletCodec, AI scan, Cart, Inventory, Listahan, Sync
│   │   ├── data/local/           # SQLite database & DAOs (products, transactions, customers, credit, user)
│   │   └── screens/              # Scanner, Inventory, Listahan, Transactions, Analytics, Settings, Profile
│   └── test/                     # PosCardWalletCodec verification & decline code tests
│
├── tapatan_backend/              # Configurable Account & Settlement HTTP Server (Node.js >= 18)
│   ├── server.js                 # Zero-dependency REST server on port 4000 (accounts, bind, sync, vouchers, pos/settle)
│   ├── config/account_rules.json # Live configurable security/balance rules
│   ├── data/accounts_db.json     # Atomic file-backed DB (accounts, redeemedVouchers, posSettlements)
│   └── test_smoke.js             # End-to-end backend smoke test
│
├── tapatan_card_applet/          # NXP JCOP4 J3R150 JavaCard Applet
│   ├── src/com/tapatan/card/TapatMFAApplet.java
│   ├── deliverables/TapatMFAApplet.cap
│   ├── install_applet.bat        # GlobalPlatformPro (gp.jar) applet installation
│   └── test_applet_pcsc.java     # PC/SC hardware verification & 117B TCW2 test suite
│
├── docs/                         # Master project docs & Maya/Terminal integration blueprint
├── builds/                       # Pre-built release/debug Android APKs (excluded from git)
└── .github/workflows/build-ios.yml # CI/CD for Release Android APK & Unsigned iOS IPA (macOS)
```

---

## Quick Start

### 1. Start the Backend Server

```powershell
cd tapatan_backend
node server.js
# Listening on http://0.0.0.0:4000 (DB: tapatan_backend/data/accounts_db.json)

# Run backend smoke test:
npm test
```

### 2. Verify / Run the Consumer App (`tapatan_app`)

```powershell
cd tapatan_app
flutter pub get
dart analyze
flutter test
flutter build apk --release
```

### 3. Verify / Build the Sar-E POS App (`pos_app`)

```powershell
cd pos_app
flutter pub get
flutter test test/card_wallet_protocol_test.dart
flutter build apk --release
```

### 4. Personalize / Verify a Physical JCOP4 Card (PC/SC Reader)

```powershell
cd tapatan_card_applet
.\install_applet.bat
javac -cp . test_applet_pcsc.java
java -cp . test_applet_pcsc
```

---

## Implemented Capabilities Snapshot

- **Hardware Security (`TapatMFAApplet v2.0 Lean`)**: Mutual challenge-response (`0x84` / `0x88`) using Turing Multi-Tape Composition (`'T','M'` frames with 8-byte random nonce and 4-byte TMAC), 128-byte encrypted EEPROM slot, PIN retries (`0x20`/`0x24`), and hardware telemetry (`GET DATA P1=0x03`).
- **Zero-Reflash Card-as-Wallet (`TCW2`)**: 64-byte compact wallet + offline transfer state stored inside a `<= 128`-byte JSON envelope on the card, authenticated with separated domain keys (`K_POS_WALLET` shared with `pos_app`; `K_APP_XFER` exclusive to `tapatan_app`).
- **Offline Tap-to-Pay & Offline Voucher Transfer**: `tapatan_app` activates the card (`ACTIVE` + expiry + spend limit + `singleTapAutoLock`), `pos_app` validates and deducts balance onto the card EEPROM cleanly without connectivity, and users can escrow `TPTX-XXXXX-XXXXX-XXXXX` offline vouchers to another `tapatan_app` phone via NFC or QR/code.
- **Automated CI/CD**: GitHub Actions (`.github/workflows/build-ios.yml`) validates `tapatan_app` static analysis + 31 tests, `pos_app` protocol tests, `node -c tapatan_backend/server.js`, builds the Android release APK (`tapatan-app-v3-android-apk`), and compiles an unsigned iOS `.ipa` (`tapatan-app-v3-ios-ipa`) on `macos-15`.
