# POS Terminal & Automated Maya Business Integration Plan

**Target Ecosystem**: `tapatan_app` (Consumer Wallet), `pos_app` (Sar-E Merchant POS), `tapatan_card_applet` (`JCOP4 J3R150` / `TCW2`), and `tapatan_backend` (Node.js Hub)  
**Scope**: How physical/mobile POS terminals securely access and charge accounts bound to a tap@tan JCOP4 card—from **Sar-E offline-first Android SoftPOS**, to **automated Maya Business / QRPh / InstaPay settlement in the backend**, through **SmartPOS hardware (Maya Terminal / Sunmi / PAX)** and **universal retail EMV interoperability**.

---

## 1. Architectural Principle: Why the Card Never Holds Bank or Maya Secrets

A tap@tan smart card has only **128 bytes** of active user slot storage on `TapatMFAApplet v2.0 (Lean)` and operates over contactless ISO 14443-4 NFC. Putting raw bank account numbers, Maya OAuth tokens, or customer credentials on the card creates cloning, replay, and PCI-DSS scope hazards.

Instead, tap@tan separates identity on silicon from real-money rails in the backend:

| Layer | Data Held | Cryptographic Scope |
| :--- | :--- | :--- |
| **JCOP4 Card (`TCW2` 64-byte State)** | `cardId` (<=25B), hardware UID, `status` (`IDLE`/`ACTIVE`/`OFFLINE_XFER`), `accountSlot` (`0..15`), `accountHash` (4B SHA-256 prefix), `handle` (12B), `balanceCentavos`, `spendLimitCentavos`, `activeUntilEpoch`, `walletSeq`, `posStateTag` (8B HMAC-SHA256) | Authenticated locally by mutual Turing `0x88` proof (`TapatMFAApplet`) + `K_POS_WALLET` HMAC tag (`pos_app`) |
| **Consumer Phone (`tapatan_app`)** | Full account profile (`name`, `email`, `phone`), virtual cards, offline voucher escrow ledger, backend URL/session | Authorizes funding/slot selection via 6-digit PIN + KYC + Card tap; pushes `TCW2` active allowance to card (`STORE DATA 0xE2`) |
| **POS Terminal (`pos_app` / SmartPOS / Bridge)** | Registered `terminalId`, `merchantId`, merchant API key/HMAC device secret, `K_POS_WALLET`, local SQLite offline queue | Reads UID + mutual Turing proof + `TCW2` state; settles online via `tapatan_backend` OR debits card EEPROM offline with `walletSeq + 1` |
| **Backend (`tapatan_backend` Ledger + Funding Rail Orchestrator)** | Authoritative account balances, `accountSlots[0..15]` mapping to **Tapatan Ledger**, **Maya Vault Token**, or **QRPh Payout**, Maya Business API secrets, idempotent `posSettlements`, webhook dedupe log | Resolves `(cardId, uid, accountSlot, accountHash)` to bound funding rails; executes real-money **Maya Business** debits/payouts and prevents double-spending |

> [!IMPORTANT]
> Only **`tapatan_backend`** (and never `pos_app` or the JCOP4 card) holds Maya Secret API keys (`MAYASEC` / OAuth2 client credentials) or Webhook signing secrets. The POS terminal sends a signed hardware proof + checkout request; the backend performs the real-money rail call.

---

## 2. How a POS Terminal Accesses Accounts Bound to a Card

Today, `TCW2` already reserves **`accountSlot` (`0..15` stored in byte 1 low nibble)** alongside `cardId`, `jcopCardUid`, `accountHash` (4 bytes derived from `SHA-256("TAPAT_ACCT|" + email)`), `handle`, `balanceCentavos`, `spendLimitCentavos`, `activeUntilEpoch`, and `walletSeq`.

### Account Resolution Pipeline (Online & Offline)

1. **Card Selection & Hardware Authentication (Physical Layer)**  
   Terminal executes:
   - `00 A4 04 00 0A F07461706174616E0101 00` -> verifies `TPT4` + 8-byte `cardNonce`.
   - `00 88 00 00 ...` (`INTERNAL AUTHENTICATE`) -> mutual 16-byte Turing Composition proof (`cardNonce + posNonce`), producing a fresh session `cryptogramHex`.
   - `00 CA 00 00 00` (`GET DATA`) -> retrieves `'T','M'` encrypted `TCW2` JSON envelope (`{"t": cardId, "w": base64url(64B)}`).
2. **Offline Edge Validation (Immediate Verification on POS)**  
   `PosCardWalletCodec.decodeAndVerifyPosState()` checks:
   - Card is not `legacy_card`, not `card_revoked`, and `posTagValid == true` under `K_POS_WALLET`.
   - Card `status` is `ACTIVE` or `ACTIVE + OFFLINE_XFER`, `posAllowed == true`, `activeUntilEpoch >= now`, `balanceCentavos >= amount`, and `spendLimitCentavos >= amount` (if non-zero).
3. **Backend Account-Slot Resolution (Online Terminal Flow)**  
   When the POS terminal has internet connectivity, it calls **`POST /api/terminals/authorize`** with `(terminalId, cardId, uid, accountSlot, accountHash, walletSeq, amountCentavos, cryptogramHex)`.  
   The backend resolves the cardholder account using the priority chain (`cardId` -> `jcopCardUid` -> `accountHash`) and inspects **`account.accountSlots[accountSlot]`**:
   - **Slot 0 (Default — Tapatan Internal Wallet)**: Instant atomic ledger debit in `tapatan_backend` + optional automated **Maya Disbursement / InstaPay** batch or instant payout to the merchant's Maya Business Wallet / Bank Account.
   - **Slot 1..15 (Bound External Rail — e.g. Maya Vault Token / Linked Wallet)**: Calls the bound **Maya Vault / Payment Token** asynchronously or via MIT (Merchant-Initiated Transaction / stored token), or falls back to Slot 0 pre-funded balance if configured!
4. **EEPROM Write-Back on Card (Anti-Replay Sync)**  
   - **Online flow**: Backend returns `{ approved, authId, newBalanceCentavos, serverSignedTcw2? }` -> POS writes updated `walletSeq + 1` balance back via `00 E2 01 00 ...` before the customer lifts the card (or in single-tap mode records settlement atomically via `(cardId, walletSeq)`).
   - **Offline flow (Existing Sar-E Behavior + Queued Sync)**: POS executes `PosCardWalletCodec.buildDebitedEnvelope()` and writes `walletSeq + 1` back to card EEPROM (`00 E2 01 00`), enqueues the signed `(cardId, uid, walletSeq, amount, cryptogram, merchant)` record in SQLite `pos_sync_queue`, and posts `/api/pos/settle` as soon as either the merchant POS or customer phone regains connectivity.

---

## 3. End-to-End Flow Architecture

```mermaid
flowchart LR
    Card["NXP JCOP4 Card (TapatMFAApplet v2.0 / TCW2)"]
    ConsumerApp["tapatan_app (Owner Phone)"]
    SarE["pos_app (Sar-E Android SoftPOS)"]
    SmartPOS["Android SmartPOS (Sunmi P2 / PAX A920 / Maya ECR)"]
    UsbBridge["PC/SC USB Reader Bridge (Desktop POS)"]
    Backend["tapatan_backend (Ledger + Rail Orchestrator)"]
    MayaPG["Maya Business Payment Gateway (Checkout / QRPh / Vault)"]
    MayaDisb["Maya Business Disbursement (InstaPay / Wallet Payout)"]

    ConsumerApp -- "1. Activate slot and load funds" --> Backend
    MayaPG -- "2. Webhook PAYMENT_SUCCESS" --> Backend
    ConsumerApp -- "3. NFC APDU 0x20/0xE2 write TCW2 Active" --> Card

    Card -- "4. NFC Tap: 0xA4, 0x88, 0xCA, 0xE2" --> SarE
    Card -- "4b. NFC Tap via Hardware SDK" --> SmartPOS
    Card -- "4c. PC/SC APDU" --> UsbBridge

    SarE -- "5. Online Auth OR Offline Queue -> /api/terminals/authorize or /api/pos/settle" --> Backend
    SmartPOS -- "5b. Online Auth / ECR Sync" --> Backend
    UsbBridge -- "5c. Local REST -> Backend" --> Backend

    Backend -- "6. Charge Maya Vault Token (if Slot N = Vault)" --> MayaPG
    Backend -- "7. Auto Merchant Settlement Payout" --> MayaDisb
```

---

## 4. Terminal Integration Options (From Today to Production Scale)

### Option A — Live Backend-Connected `pos_app` (Sar-E Android SoftPOS) *(Ready Now)*
- **Target Hardware**: Any NFC-capable Android merchant smartphone running `pos_app`.
- **What changes in `pos_app`**:
  1. Add terminal settings (`terminalId`, `merchantId`, `backendBaseUrl`, `terminalSecret`, `autoSettleMode`: `online_first | offline_capable`).
  2. When internet is reachable during checkout (`scanner_screen.dart`), `PosNfcService` calls `POST /api/terminals/authorize` immediately after `GET DATA (0xCA)` + `INTERNAL AUTHENTICATE (0x88)` (so **real live server balance** and **Maya-backed slots** can be checked, not just cached EEPROM!).
  3. On approval, `PosNfcService` writes updated `TCW2` (`walletSeq + 1`) to the card via `STORE DATA (0xE2)` (or commits idempotently with `(cardId, walletSeq)` if card already lifted).
  4. When offline, `PosNfcService` uses its current `PosCardWalletCodec` offline debit path, inserts the settlement payload into SQLite `pending_pos_settlements`, and syncs via `sync_provider.dart` calling `POST /api/pos/settle` in bulk on reconnect.

### Option B — Android SmartPOS Hardware (Sunmi P2 / PAX A920 / Maya Terminal ECR)
- **Target Hardware**: Dedicated Android merchant terminals with built-in EMV/NFC antennas, thermal receipt printers, and optionally Maya merchant acquiring software.
- **Two Integration Sub-Modes**:
  1. **Direct APK Deployment on Sunmi/PAX**: Install `pos_app` directly as the store terminal app if the device exposes standard Android `NfcAdapter` / `IsoDep` (or Sunmi/PAX vendor contactless reader SDK wrapped behind a `PosCardReaderTransport` interface alongside `NfcManager`). Print thermal receipts automatically after `approved: true`.
  2. **Maya Terminal ECR (Electronic Cash Register) Integration**:
     - For stores that **already use a Maya-issued PAX A920 or Sunmi P2 terminal**, `pos_app` (or a merchant ECR host) acts as the cash register and sends payment requests to the Maya Terminal via USB/Bluetooth/LAN using **Maya's ECR Integration Kit** (which requires a registered Maya Business account and signed NDA via `business.support@maya.ph` plus UAT test cases).
     - Use Maya Terminal ECR for **standard Visa/Mastercard/QRPh/Maya Wallet** customers, while **tap@tan JCOP4 cards** either settle through `tapatan_backend -> Maya Business` OR trigger a linked **QRPh / Maya Vault** settlement on the ECR!

### Option C — USB PC/SC Desktop / Countertop Terminal Bridge *(Great for Thesis Demo & Kiosks)*
- **Target Hardware**: ACR122U / Identiv uTrust / Omnikey USB contactless reader connected to a store PC running a Web POS or Electron/Desktop POS.
- **How it works**:
  - A tiny local bridge service (Node.js `nfc-pcsc` or Java `javax.smartcardio` HTTP/WebSocket daemon on `http://127.0.0.1:8765`, reusing the exact Turing Composition & APDU routines already proven in `tapatan_card_applet/test_applet_pcsc.java`) exposes `/tap-and-pay`.
  - Browser POS clicks **Tap Card** -> PC/SC reader executes `0xA4`, `0x84`, `0x88`, `0xCA`, `0xE2` against the physical JCOP4 card -> forwards signed proof to `tapatan_backend/api/terminals/authorize` -> returns receipt to the POS UI.

### Option D — Universal Retail Terminal Interoperability (Long-Term Commercial Path)
- Existing unmodified store terminals (BDO, BPI, Maya/PayMaya commercial PAX terminals) ONLY run certified **EMV Contactless Kernels** (Visa payWave AID `A0000000031010`, Mastercard PayPass `A0000000041010`, BancNet, etc.) and reject custom proprietary AIDs like `F07461706174616E0101`.
- Therefore, making a physical tap@tan card tap at **any retail store terminal** requires a commercial **BIN Sponsor + Card Issuer Processor (e.g., Visa/Mastercard prepaid/virtual card issuing partner in PH)**:
  1. Provision a virtual/physical prepaid PAN via Issuer Processor mapped 1-to-1 to the user's `tapatan_backend` account.
  2. Dual-applet smart card or issuer-personalized EMV applet holds the certified EMV AID (`A0000000041010` / `A0000000031010`), while `TapatMFAApplet` remains in the second logical AID slot on JCOP4 J3R150.
  3. **Zero-balance JIT (Just-In-Time) Funding Webhook**: When the retail terminal taps EMV, the Issuer Processor asks `tapatan_backend` via JIT Authorization webhook whether `(panToken, amount, cardActiveStatus)` is approved -> `tapatan_backend` checks if the user's Tapatan `ACTIVE` flag/PIN/balance permits it and approves/declines in real time!

---

## 5. Automated Maya Business Integration Architecture

Below are the **three practical Maya Business workflows** that automate real PHP funds between the cardholder, `tapatan_backend`, and Sar-E merchants.

### Model 1 (Recommended Immediately) — Hybrid Tapatan Ledger + Automated Maya Business Top-Up & Merchant Payout
This model gives **100% deterministic offline & online tap-to-pay speed (<500ms)** on the JCOP4 card while automating **all real PHP cash-in and merchant payouts via Maya Business APIs**:

1. **Automated Customer Cash-In (`Maya Checkout` / `Pay with Maya` / Dynamic `QRPh`)**:
   - Customer taps **Cash In** in `tapatan_app` -> calls `POST /api/funding/maya/checkout`.
   - `tapatan_backend` calls Maya **Checkout / Pay with Maya** API (`POST /payby/v2/paymaya/payments` or Checkout v1, authenticated via Basic Auth with **Public Key**) using an idempotency `requestReferenceNumber` (`TPT-TOPUP-<uuid>`).
   - Customer pays via **Maya Wallet, QRPh (GCash/BPI/UnionBank/Maya), or Debit/Credit Card**.
   - Maya calls **`POST /api/webhooks/maya`** with event `PAYMENT_SUCCESS`. Backend verifies webhook source/signature, checks idempotency (`mayaWebhookEvents`), credits `account.balance` in `tapatan_backend`, and updates active slot availability.
2. **Instant POS Spend at Any Registered Terminal (`pos_app` / SmartPOS)**:
   - Customer activates card (`ACTIVE`, PIN verified, spend limit set) in `tapatan_app`, then taps at Sar-E `pos_app`.
   - Online terminal hits `/api/terminals/authorize` -> debits customer `account.balance` atomically and credits `merchant.pendingSettlementBalance`.
   - Offline terminal deducts card EEPROM (`walletSeq + 1`), then reconciles later via `/api/pos/settle`.
3. **Automated Merchant Settlement (`Maya Disbursement / InstaPay`)**:
   - On schedule (e.g., hourly / end-of-day cron `settlementScheduler`) or on **Instant Cashout** button in `pos_app`, `tapatan_backend` aggregates settled `posSettlements` into a **`settlementBatch`** and executes Maya **Disbursements / Remittance / Unified Transfer API** to the merchant's registered **Maya Wallet** or **Philippine Bank Account (InstaPay / PESONet)**!

```mermaid
sequenceDiagram
    autonumber
    actor User as Cardholder (tapatan_app)
    participant Card as JCOP4 Card (TCW2)
    participant POS as Sar-E POS (pos_app)
    participant API as tapatan_backend
    participant MayaPay as Maya Checkout / QRPh API
    participant MayaPayout as Maya Disbursement API

    Note over User,MayaPay: Step A — Automated Funding into Card-Bound Wallet
    User->>API: POST /api/funding/maya/checkout (amount PHP)
    API->>MayaPay: Create Checkout / Pay-with-Maya / QRPh request
    MayaPay-->>User: Redirect or QRPh scan payment
    MayaPay-->>API: Webhook PAYMENT_SUCCESS (requestReferenceNumber)
    API->>API: Credit user account.balance (Slot 0) idempotently

    Note over User,Card: Step B — Arm Card for Terminal Access
    User->>Card: NFC APDU VERIFY + STORE DATA (TCW2 status=ACTIVE, slot=0, balance, limit, exp)

    Note over Card,API: Step C — POS Terminal Reads Card & Accesses Account
    User->>POS: Tap JCOP4 card on POS
    POS->>Card: SELECT (0xA4) + INTERNAL AUTH (0x88) + GET DATA (0xCA)
    alt POS is Online
        POS->>API: POST /api/terminals/authorize (cardId, uid, slot, walletSeq, cryptogram, amount)
        API->>API: Resolve account via (cardId/uid/accountHash), check Active & balance
        API->>API: Debit user slot 0 -> Credit merchant payable ledger
        API-->>POS: APPROVED (authId, remainingBalance)
        POS->>Card: STORE DATA (0xE2) updated TCW2 (walletSeq+1, remainingBalance)
    else POS is Offline
        POS->>POS: Verify posStateTag (K_POS_WALLET), Active window, balance
        POS->>Card: STORE DATA (0xE2) debited TCW2 (walletSeq+1)
        POS->>POS: Queue in SQLite -> later POST /api/pos/settle
    end

    Note over API,MayaPayout: Step D — Automated Merchant Settlement
    API->>MayaPayout: Batch/Scheduled InstaPay or Maya Wallet Disbursement to Merchant
    MayaPayout-->>API: Transfer SUCCEEDED webhook -> Mark settlementBatch PAID
```

---

### Model 2 — Automated Bound Card Pull (`Maya Vault` Mapped to `accountSlot 1..15`)
For users who prefer keeping **no idle balance inside Tapatan** and instead want their card tap to pull automatically from a **tokenized Visa/Mastercard stored in Maya Vault**:

1. In `tapatan_app` (**Cards** tab -> **Bind External Funding Rail to Slot 1**):
   - User completes a one-time **Maya Vault tokenization** session via `POST /api/funding/maya/vault/link` (backend creates customer in Maya Vault using Secret Key -> returns customer token / card-token link flow).
   - Maya returns a `paymentTokenId` (tokenized card reference — Tapatan never sees the raw 16-digit PAN or CVV!).
   - Backend stores `{ slot: 1, provider: "maya_vault", customerId, paymentTokenId, maskedLast4, label: "Maya Visa ••4412" }` inside `account.accountSlots["1"]` and writes a `TCW2` card activation with `accountSlot = 1`, `balance = dailySpendCap` (`spendLimitCentavos`), `status = ACTIVE`.
2. At the POS terminal:
   - Terminal calls `POST /api/terminals/authorize` with `accountSlot: 1`.
   - Backend checks active card status + spend limit -> calls **Maya Vault Create Payment** (`POST /payments/v1/customers/{customerId}/payments` with **Secret Key Basic Auth**) for the exact PHP checkout amount!
   - If Maya approves, backend marks the transaction `CAPTURED` and returns `APPROVED` to POS in ~1–2s!

> [!WARNING]
> **Vault vs. Offline Mode**: A `Maya Vault` (Slot 1+) requires the POS terminal (or an edge relay) to be **online** to execute the live card charge, OR requires a pre-authorized **micro-escrow hold** (Maya Authorize + Capture) backed by the customer's deposit when going offline. Therefore, **Slot 0 (Pre-funded Ledger)** handles both offline & online taps, while **Slot 1..N (Maya Vault / Linked Account)** handles live online auto-pull!

---

## 6. Maya Business API Authentication, Sandbox & Onboarding Guide

### 6.1 Enrolling in Maya Business Manager & Generating Keys
1. Register a merchant profile in **Maya Business Manager (`https://pbm.paymaya.com/`)** (Sandbox portal for development, Production portal after DTI/SEC + Mayor's Permit + BIR KYB approval).
2. Retrieve two distinct key pairs inside **API Keys**:
   - **Public API Key (`pk-...`)**: Used with **HTTP Basic Auth** (`Base64(publicKey + ":")`) when creating Checkout / Pay with Maya payment intents.
   - **Secret API Key (`sk-...`)**: Used with **HTTP Basic Auth** (`Base64(secretKey + ":")`) for Vault customer/token charges, Payment status retrieval, Voids, Refunds, and Webhook configuration.
3. For **Maya Connect / Disbursement APIs**: Configure **OAuth 2.0 Client Credentials Grant** (`client_id` + `client_secret`) to obtain short-lived **Bearer access tokens** (valid ~3,600 seconds) with automatic backend token caching & 5-minute preemptive refresh.

### 6.2 Sandbox Endpoints & Test Credentials (Pre-Production Verification)
Per official Maya Developer Hub guidance:
- **Sandbox Payment Credentials**:
  - **Maya Wallet test login**: Mobile `+639900100900` with mock OTP `123456`.
  - **Test Cards**: Official Visa/Mastercard sandbox PANs (success, insufficient funds, 3DS challenge, declined scenarios).
  - **QRPh Sandbox Note**: Interoperable cross-wallet QRPh (e.g., GCash/bank live scan) and **Maya Terminal ECR Kit** require production onboarding or coordination with your assigned Maya Relationship Manager / `business.support@maya.ph`.
- **Environment Variable Template for `tapatan_backend`**:

```dotenv
PORT=4000
NODE_ENV=development
TAPATAN_ENV=sandbox

# Maya Business API Credentials (NEVER commit to git; NEVER ship in APK/IPA)
MAYA_API_BASE_URL=https://pg-sandbox.paymaya.com
MAYA_DISBURSE_BASE_URL=https://api-sandbox.paymaya.com
MAYA_PUBLIC_KEY=pk-sandbox-replace-me
MAYA_SECRET_KEY=sk-sandbox-replace-me
MAYA_CONNECT_CLIENT_ID=
MAYA_CONNECT_CLIENT_SECRET=
MAYA_WEBHOOK_ALLOWLIST_IPS=
MAYA_WEBHOOK_HMAC_SECRET=

# Security Keys (move off hardcoded prototypes into env/HSM in production)
POS_WALLET_HMAC_KEY=replace-with-32-byte-secret
BACKEND_TERMINAL_JWT_SECRET=replace-with-32-byte-secret
```

### 6.3 Webhook Handling & Anti-Replay Requirements
Configure the following webhooks inside Maya Manager pointing to `https://<your-domain>/api/webhooks/maya`:
- Events: `PAYMENT_SUCCESS`, `PAYMENT_FAILED`, `PAYMENT_EXPIRED`, `CHECKOUT_DROPOUT`, and transfer/disbursement completion events.
- **Mandatory Server Guards**:
  1. **Source Verification**: Validate Maya webhook signature / IP allowlist (`X-PayMaya-Signature` or Maya source IP ranges over TLS) BEFORE parsing trust.
  2. **Source-of-Truth Re-Query**: Before crediting PHP money to any user account on `PAYMENT_SUCCESS`, verify amount + status via authenticated `GET /payments/v1/payments/{paymentId}` using the **Secret Key** to eliminate spoofing risk.
  3. **Idempotency**: Store `paymentId` / `requestReferenceNumber` in `db.mayaWebhookEvents` so duplicate webhook deliveries NEVER double-credit a wallet.

---

## 7. Philippine Payment Rail Comparison Matrix

| Rail / Partner | Supports Maya Wallet? | Supports QRPh (GCash/Banks)? | Automated Merchant Payouts? | Stored Token Pull (MIT)? | Android Terminal Kit (ECR)? | Recommended Role in tap@tan |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Maya Business (Direct)** | Native | Native (Dynamic QRPh) | Yes (Maya Disbursements / InstaPay / PESONet) | Yes (**Maya Vault**) | Yes (PAX A920 / Sunmi P2 under NDA) | **Primary Partner** — Checkout cash-in, Vault Slot binding, Merchant Payouts |
| **PayMongo** | Yes | Yes | Via Partner Payouts / Settlement | Limited / Card intents | Via POS partner apps | Backup Checkout aggregator for GCash/GrabPay/Cards |
| **Xendit PH** | Yes | Yes | Yes (Disbursement API to PH Banks/Wallets) | Yes (Tokenization) | Software QR | Strong alternative Disbursement & eWallet aggregator |
| **Brankas / Direct Bank Open Finance** | No | Separate | Yes (InstaPay Direct) | Consent-based Debit | No | Direct bank-to-wallet Top-Up (BPI / UnionBank / RCBC / LandBank) |
| **Maya Tap to Phone** | Native | Yes | Same-day Maya Business | N/A | Android 12+ Built-in App | Side-by-side Micro-Merchant fallback for Visa/MC contactless |

---

## 8. Proposed Backend Schema & New REST Endpoints (`tapatan_backend`)

All routes below extend `tapatan_backend/server.js` cleanly while keeping backward compatibility with the existing `/api/accounts/*`, `/api/vouchers/settle`, and `/api/pos/settle` endpoints.

### 8.1 Data Structures to Add to `accounts_db.json` (and Future PostgreSQL Migration)

```json
{
  "terminals": {
    "TERM_SARE_001": {
      "terminalId": "TERM_SARE_001",
      "merchantId": "MERCH_SARE_MANILA_01",
      "merchantName": "Aling Nena Sar-E Store",
      "terminalType": "android_softpos",
      "secretHash": "<hmac_secret_hash>",
      "payoutChannel": "maya_disbursement",
      "payoutDestination": { "type": "MAYA_WALLET", "account": "+63917XXXXXXX", "bankCode": "MAYA" },
      "pendingPayableCentavos": 125000,
      "status": "ACTIVE"
    }
  },
  "accountSlots": {
    "maria@tapat.ph": {
      "0": { "rail": "tapatan_ledger", "label": "Tapatan Main Wallet", "currency": "PHP" },
      "1": { "rail": "maya_vault", "customerId": "cust_maya_91f2", "paymentTokenId": "tok_maya_8ab1", "last4": "4412", "dailyCapCentavos": 500000 }
    }
  },
  "terminalAuthorizations": {},
  "mayaWebhookEvents": {},
  "settlementBatches": {}
}
```

### 8.2 New API Contract Specification

| Method & Endpoint | Caller | Auth | Purpose & Key Payload Fields |
| :--- | :--- | :--- | :--- |
| `POST /api/terminals/register` | Store Admin / Onboarding | Merchant Admin Key | Provisions `terminalId`, `merchantId`, `terminalSecret`, and Maya payout destination (wallet or InstaPay bank account). |
| `POST /api/terminals/authorize` | `pos_app` / SmartPOS / USB Bridge | HMAC `X-Terminal-Id` + `X-Terminal-Sig` | **Core real-time card-to-account endpoint**. Inputs: `{ cardId, uid, accountSlot, accountHash, walletSeq, amountCentavos, currency, cryptogramHex, mode }`. Resolves account + checks `strictCardToAccountBinding` + revocations + risk/CNN-LSTM velocity -> debits Slot 0 Ledger OR triggers Maya Vault charge -> returns `{ approved, authId, railUsed, remainingBalanceCentavos, newWalletSeq }`. |
| `POST /api/terminals/void` | `pos_app` / SmartPOS | Terminal HMAC | Reverses or voids an uncommitted transaction (`authId`), issuing Maya Void/Refund automatically if Slot 1+ Vault was charged. |
| `POST /api/pos/settle` *(Enhanced)* | `pos_app` / `tapatan_app` | Terminal HMAC or Session Token | Idempotent offline settlement keyed by `(cardId, walletSeq)`. Deducts unsettled offline delta from customer balance, credits `merchant.pendingPayableCentavos`, and attaches `batchId`. |
| `POST /api/accounts/:email/slots` | `tapatan_app` | User PIN / Session | Lists or configures bindings for slots `0..15` (set default POS slot, configure per-slot spend limits, attach/detach Maya Vault token). |
| `POST /api/funding/maya/checkout` | `tapatan_app` | User PIN / Session | Calls Maya Checkout / Pay-with-Maya / QRPh API for top-up (`min ₱20`) and returns `redirectUrl` + `checkoutId` + `requestReferenceNumber`. |
| `POST /api/funding/maya/vault/link` | `tapatan_app` | User PIN / Session | Creates Maya Vault customer + tokenization URL to bind a card into `accountSlot N`. |
| `POST /api/webhooks/maya` | Maya Servers | Maya IP / Signature + Re-query | Idempotent handler for `PAYMENT_SUCCESS`, `PAYMENT_FAILED`, `PAYMENT_EXPIRED`, updating `accounts_db` balances and top-up logs. |
| `POST /api/merchants/:merchantId/payouts/run` | Cron / POS Cashout | Merchant Admin Key | Sweeps `pendingPayableCentavos` >= minimum payout threshold into a batch and executes Maya **Disbursement / InstaPay** transfer to merchant account. |

### 8.3 POS Offline vs. Online Conflict Resolution Rules
1. **Strict Monotonic Sequence Guard (`walletSeq`)**: Every card write increments 16-bit `walletSeq`. All settlements key on `${cardId}:${walletSeq}` to prevent replay.
2. **Offline Credit-Cap Guard (Risk Control)**: To eliminate uncollectible overdrafts if a card spends offline at two disconnected terminals within a 5-minute `ACTIVE` window:
   - Require `singleTapAutoLock = true` OR cap `ACTIVE` offline window allowance (`spendLimitCentavos`, e.g., max ₱1,000 offline exposure backed by reserved/locked funds in `account.reservedOfflineCentavos`!).
   - Move `account.reservedOfflineCentavos` out of spendable Vault balance during `activateCardWallet()` and release unused reserve when the card disarms (`IDLE`).

---

## 9. Phased Rollout Roadmap

| Phase | Duration Target | Deliverables & Milestones | Verification Criteria |
| :--- | :--- | :--- | :--- |
| **Phase 1: Backend Terminal & Ledger Binding** | Week 1–2 | Add `terminals`, `accountSlots`, `POST /api/terminals/register`, `POST /api/terminals/authorize`, and `reservedOfflineCentavos` hold logic to `tapatan_backend`; add slot picker UI to `tapatan_app` Wallet Activation sheet; wire online-first authorization + offline SQLite queue into `pos_app` (`scanner_screen.dart`). | Automated Node.js integration tests + `pos_app` online & offline tap tests pass end-to-end. |
| **Phase 2: Maya Business Sandbox (Top-Up & Payouts)** | Week 3–4 | Register Maya Sandbox Merchant account; implement `/api/funding/maya/checkout`, `/api/webhooks/maya`, and `POST /api/merchants/:id/payouts/run`; wire **Cash In via Maya / QRPh** inside `tapatan_app` (`home_screen.dart`) and **Cash Out Settlement** in `pos_app` (`analytics_screen` / `profile_screen`). | Sandbox `+639900100900` / OTP `123456` top-up credits user wallet via webhook -> POS tap pays merchant -> Sandbox payout completes. |
| **Phase 3: Maya Vault Slot Binding + PC/SC USB Bridge** | Week 5–6 | Add **Maya Vault** tokenization (`accountSlot 1+`) for direct pull payments; ship standalone USB PC/SC Bridge daemon (`tapatan_terminal_bridge`) reusing `TapatMFAApplet` Turing logic for desktop/kiosk demos; migrate `accounts_db.json` -> PostgreSQL + TLS certificates (remove `usesCleartextTraffic`). | Tokenized sandbox Visa/Mastercard charges cleanly on `accountSlot = 1` tap; ACR122U USB reader approves checkout in < 1.2s. |
| **Phase 4: Hardware Hardening, SmartPOS & Production Go-Live** | Week 7–10 | Migrate hardcoded `TURING_KEY`, `K_POS_WALLET`, `K_APP_XFER` to hardware-diversified keys (per-card HMAC KDF from card UID via GP SCP / server HSM); complete Maya Business KYB + production webhook TLS + NDA for **Maya Terminal ECR Kit (PAX A920 / Sunmi P2)**; publish privacy & BSP OPS/EMI compliance package. | Penetration test, PCI/BSP checklist sign-off, physical SmartPOS receipt print, live ₱10 pilot settlement into Maya Business Wallet. |
