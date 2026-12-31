# MeenFlow — Complete Project Handoff & Architecture Guide

## 1. Project Identity & Live URLs
- **Project Name**: **MeenFlow** (Fish Wholesale & Market Operations)
- **Local Path**: `/Users/sameer/Documents/MeenFlow`
- **GitHub Repository**: `https://github.com/empireoffice2026-boop/meenflow` (branch: `master`)
- **Live Web App (Firebase Hosting)**: `https://meenflow.web.app/`
- **Firebase Project**: `MeenFlow` (Project ID: `meenflow-8a39f`)
- **Auto-Deploy**: Every `git push origin master` triggers `.github/workflows/deploy-firebase.yml` and deploys `build/web` to `https://meenflow.web.app/` (using GitHub Secret `FIREBASE_SERVICE_ACCOUNT_MEENFLOW_8A39F`).
- **Cache Policy**: `firebase.json` sets `Cache-Control: no-cache, no-store, must-revalidate` on `**/*.@(html|js)`, and `web/index.html` unregisters stale service workers automatically.

---

## 2. Logins & Access
- Sign-in is Firebase Authentication (email + password). There are no demo logins in the app and no passwords in this repo.
- A login only works if `members/{uid}` exists and is active. The owner adds and disables people in the **Roles** tab.
- The first owner is created once in the Firebase console: a login, `companies/{id}` (`name`), and `members/{uid}` with `companyId, name, email, roleId: "role-owner", billCode, active: true`.
- Local test logins are in `firestore_tests/seed.mjs` (emulators only).

---

## 3. Strict Product & UI Rules
1. **Never mention "SaaS"** anywhere in the UI.
2. **Never add a manual Offline/Online toggle button** (offline-first sync runs silently in the background; only a subtle banner appears if the device actually loses internet).
3. **Mobile-First Web & Android**: Max 2 fields per row on forms, `isExpanded: true` on all dropdowns, `NavigationDestinationLabelBehavior.onlyShowSelected` on mobile bottom bar.
4. **User-Wise Auto-Customizable UI**: Navigation tabs and screens dynamically adapt based on the signed-in user's `AppRole.permissions`.

---

## 4. Architecture & File Map
```
lib/
├── main.dart                                   # Startup, app shell, 80px white AppBar + 68px logo, role-based tabs
├── core/
│   ├── app_services.dart                       # Creates all services and connects them to the signed-in company
│   ├── auth/
│   │   ├── auth_service.dart                   # Follows the login and its company membership
│   │   ├── current_access.dart                 # What the signed-in user may see and do
│   │   └── user_directory_service.dart         # Company name, roles, staff, bill codes
│   ├── cloud/
│   │   ├── cloud_backend.dart                  # Interfaces: CloudBackend, RecordStore, RecordWrite
│   │   ├── cloud_service.dart                  # Base class mirroring shared collections
│   │   └── write_queue.dart                    # Background sending; keeps bills until the server accepts them
│   ├── export/                                 # Owner's CSV copies of bills, balances, ledger (read from the server)
│   ├── connectivity/connectivity_service.dart  # Network monitor
│   ├── market/
│   │   ├── market_operations_service.dart      # LR/Vehicle consignments, box allocations, bottom price, unsold return
│   │   ├── billing_service.dart                # Bills (MF-R-1001 per person), payments, balances
│   │   ├── masters_service.dart                # Fish Items, Suppliers, Origins, Main Customers, Sub-Customers
│   │   └── crate_service.dart                  # Numbered crates (auto CR-101+), dispatch & collect
│   ├── notifications/whatsapp_service.dart     # wa.me deep links (Invoices, Payment Reminders, Price Approvals)
│   └── theme/app_theme.dart                    # Deep Teal (#0F4C5C) & Coral (#FF5733)
├── data/firebase/                              # Firebase implementation of CloudBackend + public web config
├── domain/entities/                            # SaleInvoice, LedgerEntry, VehicleConsignment, AppRole, AppUser, UserSession
└── presentation/screens/
    ├── login_screen.dart                       # Email + password sign-in, forgot password
    ├── no_access_screen.dart                   # Login without company access
    ├── dashboard_screen.dart                   # Drill-down KPIs, Vehicle Arrivals, Salesperson Stock, Return Unsold
    ├── lr_screen.dart                          # New LR (auto LR-1001+, Date, Supplier->Origin, Item batching) + 2-level drill-down LR Reports
    ├── intake_screen.dart                      # Default "With LR" matching + "Without LR" option, Bottom Price, Box Allocation
    ├── sales_screen.dart                       # Main Customer -> Sub-Customer -> Item -> Weight -> Rate, Bottom Price guard, WhatsApp Invoice
    ├── masters_screen.dart                     # 5 tabs (Fish Items, Suppliers, Origins, Main Customers, Sub-Customers) with Edit & Guarded Delete
    ├── crates_screen.dart                      # Auto CR- generation, All/Available/Dispatched filters, Dispatch & Collect
    ├── ledger_screen.dart                      # New Payment + Ledger Reports + WhatsApp Payment Reminders
    ├── users_roles_screen.dart                 # Company Settings + Micro-level Roles & Users
    └── procedure_chart_screen.dart             # Desktop QuickBooks-style flowchart + Mobile vertical pipeline
```

---

### Shared data rules
- Access is enforced by `firestore.rules`, not by the app. Change both together and run the rule tests. Deploying the site does **not** publish the rules.
- A bill, its stock deduction and its ledger entry are one atomic batch. Bills and ledger entries can never be edited or deleted.
- Each person has their own bill series (`MF-<billCode>-<n>`), so offline phones cannot clash. A refused bill stays on the device for review.
- Purchase cost is stored in `itemCosts`, readable only with View Accounts or Accept Vehicles.

---

## 5. Verification & Build Commands
```bash
cd "/Users/sameer/Documents/MeenFlow"
flutter analyze
flutter test
flutter build web --release --no-tree-shake-icons
```

Access rule tests and a full local run (needs Java and `npm install` in `firestore_tests`):
```bash
cd firestore_tests
npm test                 # rule tests; stop `npm run emulators` first
npm run emulators        # keep running, then in another terminal:
npm run seed
flutter build web --release --no-tree-shake-icons --dart-define=USE_EMULATORS=true
```
Reloading a release build signs you out with the emulators only; the plugin restores sessions before the emulator is connected.
