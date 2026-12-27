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

## 2. Default Demo Logins & Credentials
- **Default Demo Company**: `NKK Fish Comission Agents` (Quick Demo Sign-In button on Login screen)
- **Owner / Admin**:
  - Email: `owner@meenflow.app`
  - Password: `demo1234`
  - Permissions: Full access to all tabs & Company Settings
- **Salesperson 1**:
  - Email: `rashid@meenflow.app`
  - Password: `demo1234`
  - Permissions: `createSales`, `manageCustomers`
- **Salesperson 2**:
  - Email: `nizar@meenflow.app`
  - Password: `demo1234`
  - Permissions: `createSales`, `manageCustomers`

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
├── main.dart                                   # App shell, 80px white AppBar + 68px logo, role-based tabs
├── core/
│   ├── auth/
│   │   ├── auth_service.dart                   # Offline-safe session & Company Name update
│   │   └── user_directory_service.dart         # Micro-level AppRole & AppUser CRUD
│   ├── connectivity/connectivity_service.dart  # Network monitor
│   ├── market/
│   │   ├── market_operations_service.dart      # LR/Vehicle consignments, box allocations, bottom price, unsold return
│   │   ├── masters_service.dart                # Fish Items, Suppliers, Origins, Main Customers, Sub-Customers
│   │   └── crate_service.dart                  # Numbered crates (auto CR-101+), dispatch & collect
│   ├── notifications/whatsapp_service.dart     # wa.me deep links (Invoices, Payment Reminders, Price Approvals)
│   ├── sync/sync_outbox.dart                   # Offline-first outbox & CloudSyncAdapter
│   └── theme/app_theme.dart                    # Deep Teal (#0F4C5C) & Coral (#FF5733)
├── data/
│   ├── local/local_wholesale_repository.dart   # SharedPreferences + SyncOutbox
│   └── firebase/firebase_sync_adapter.dart     # Phase 1 Firestore adapter template
├── domain/entities/                            # FishLot, SaleInvoice, LedgerEntry, VehicleConsignment, AppRole, AppUser, UserSession
└── presentation/screens/
    ├── login_screen.dart                       # Multi-tenant login + Quick Demo Sign-In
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

## 5. Verification & Build Commands
```bash
cd "/Users/sameer/Documents/MeenFlow"
flutter analyze
flutter test
flutter build web --release --no-tree-shake-icons
```
