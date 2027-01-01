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
│   ├── connectivity/connectivity_service.dart  # Network monitor
│   ├── market/
│   │   ├── market_operations_service.dart      # LRs (not stock), intake into lots, allocations, bottom price, unsold return
│   │   ├── billing_service.dart                # Bills (MF-R-1001 per person), payments, balances
│   │   ├── masters_service.dart                # Fish Items, Suppliers, Origins, Main Customers, Sub-Customers
│   │   └── crate_service.dart                  # Fish boxes coming back (boxMoves), numbered crates (auto CR-101+), supplier boxes
│   ├── notifications/whatsapp_service.dart     # wa.me deep links (Invoices, Payment Reminders, Price Approvals)
│   ├── print/                                  # Printed bills and statements (web)
│   └── theme/app_theme.dart                    # Colours taken from the logo: Deep Teal (#10555D) & Coral (#FD5535)
├── data/firebase/                              # Firebase implementation of CloudBackend + public web config
├── domain/entities/                            # SaleInvoice, LedgerEntry, LrEntry, VehicleConsignment, BoxMove (who has boxes), AppRole, AppUser
├── presentation/widgets/                       # ui_kit.dart = shared building blocks (FormAndList, FormCard, FieldPair, PickField, SearchList, dialogs)
└── presentation/screens/
    ├── login_screen.dart                       # Email + password sign-in, forgot password
    ├── no_access_screen.dart                   # Login without company access
    ├── dashboard_screen.dart                   # Drill-down KPIs, Vehicle Arrivals, Salesperson Stock, Return Unsold
    ├── lr_screen.dart                          # New LR (auto LR-1001+), edit/delete until received + drill-down LR Reports
    ├── intake_screen.dart                      # Default "With LR" matching + "Without LR" option, Bottom Price, Box Allocation
    ├── sales_screen.dart                       # Main Customer -> Sub-Customer -> Item -> Weight -> Rate, Bottom Price guard, WhatsApp Invoice
    ├── masters_screen.dart                     # 6 tabs (Fish Items, Suppliers, Origins, Locations, Main Customers, Sub-Customers) with Edit & Guarded Delete
    ├── crates_screen.dart                      # 3 tabs: Fish Boxes (who has how many, Collect), Numbered Crates, Supplier Boxes
    ├── collection_screen.dart                  # A payment collector's customers and dues, by location
    ├── ledger_screen.dart                      # New Payment + Ledger Reports + WhatsApp Payment Reminders
    ├── users_roles_screen.dart                 # Company Settings + Micro-level Roles & Users
    └── procedure_chart_screen.dart             # Desktop QuickBooks-style flowchart + Mobile vertical pipeline
```

---

### Market workflow (one role per job)
1. `createLR`: LRs are typed in from WhatsApp (`lrs`). An LR is **not** stock.
2. `acceptVehicles`: intake counts and ticks each LR line, or receives without an LR. This creates a `consignments` record with the **same id as the LR**, so an LR is received only once and is then locked. Supplier box codes go to `supplierBoxes`.
3. Every LR line is its own lot ("Neymeen 22kg • LR-1001 • 31 Dec"). Masters only hold the plain fish name; lots keep it in `fish`.
4. `allocateBoxes` / `setBottomPrice`: share lots with salespeople and fix the lowest price.
5. `manageCrates`: give numbered crates to a salesperson (and customer), collect them, return supplier boxes, collect fish boxes.
6. `manageCustomers` is the office: only it adds customers. Every main customer needs a location (`locations`: name + `collectorIds`); sub-customers follow their main customer.
7. `collectPayments`: a collector sees only customers in their own locations and records payments there (`collection_screen.dart`). The payment carries `mainCustomerId` so the rules can check the location.

### Boxes follow the fish
- Every LR line / lot has a `boxType` (Crate, Thermocol or a typed one). Records without it count as Crate.
- Allocating moves the boxes to the salesperson. On the bill, "Customer is taking the boxes" saves `boxesTaken`; otherwise the empties stay with the salesperson.
- `boxMoves` records boxes coming back: the box keeper collects for the company, a salesperson only from customers into their own count.
- Nobody stores a balance: `boxHoldings()` in `box_move.dart` works out who has what from allocations, bills and moves.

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
GitHub builds with the pinned Flutter 3.24.3, the same as local. Newer versions rename theme classes (`CardThemeData` etc.), so upgrade both together.
`test/app_driver.dart` holds the shared helpers; `layout_test.dart` opens every tab of every job at 5 screen sizes.

Access rule tests and a full local run (needs Java and `npm install` in `firestore_tests`):
```bash
cd firestore_tests
npm test                 # rule tests; stop `npm run emulators` first
npm run emulators        # keep running, then in another terminal:
npm run seed
flutter build web --release --no-tree-shake-icons --dart-define=USE_EMULATORS=true
```
Reloading a release build signs you out with the emulators only; the plugin restores sessions before the emulator is connected.
