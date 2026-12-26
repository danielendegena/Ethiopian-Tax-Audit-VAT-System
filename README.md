# Ethiopian Tax Audit, MoR VAT & IFRS Accounting System

## Project Overview
A cross-platform (Android & Windows) offline **multi-company** accounting, Ethiopian Ministry of Revenue (MoR) tax compliance, and IFRS financial reporting application designed for modern double-entry bookkeeping.

## Main Modules
1. **System Activation & Security**
   - Unique device-bound 6-digit Request Code generation and 1-year renewable activation gate.
2. **Multi-Company Information Setup & Switcher**
   - Create, edit, and switch seamlessly between multiple companies/businesses with isolated records (`company_id`).
   - Full taxpayer profile per company: Company Name, TIN No, VAT Registration No, Taxpayer Category (Category A or B), Business Entity (PLC, Sole Proprietorship, Partnership, Share Company, NGO, Public Sector, Cooperative), Business Type, Address, Phone, Email, Paid-in Capital, and Non-Current Liabilities.
3. **Maintain (Master Records & Setup)**
   - **Chart of Accounts (COA - 16 Standard Account Types)**: Starts clean/blank so accountants can define custom accounts ordered by IFRS liquidity (Less Liquid to Higher Liquid).
   - **Customers / Prospects**: TIN, VAT registration, contact details, and beginning balances.
   - **Vendors**: TIN and Business License tracking for 3% vs. 30% Withholding Tax (WHT).
   - **Inventory Items**: Item IDs, unit costs, selling prices, stock on hand, and VAT classifications (15% Taxable, 0% Zero-Rated, VAT Exempt).
   - **Fixed & Intangible Assets**: Ethiopian tax depreciation pools (25% Computers & Software, 20% Vehicles & Machinery, 5% Buildings, and 10% Intangible Straight-Line).
   - **Employees**: Payroll master records with Basic Salary and Taxable vs. Non-Taxable allowances.
4. **Tasks (Daily Accounting Transactions)**
   - **Sales / Invoicing**: Standard 15%, Zero-Rated 0%, and Exempt VAT; 3% WHT Receivable; Cash, Bank, and Credit/Note Receivable; E-Invoice QR Code preview and 7-account COA double-entry posting.
   - **Purchases / Receive Inventory**: Input VAT (15%), 3% / 30% WHT Payable, Merchandise Purchases, Operating Expenses, and 7-account COA double-entry posting.
   - **Payroll Registration Sheet**: Updated Ethiopian Employment Income Tax brackets (2,000+ ETB exempt threshold) and 7% Employee + 11% Employer Pension.
   - **General Journal Entry**: Balanced double-entry Debit/Credit vouchers (`7 accounts`) with source document references.
5. **Reports & Financial Statements (MoR & IFRS)**
   - **VAT & WHT Declarations** (Monthly & Annual) formatted with MoR standard headers.
   - **VAT Audit, General Ledger & Trial Balance Reports** (Monthly, Annual, and Multi-Year) with A4 Print/PDF and Excel (`.xlsx`) export.
   - **Statement of Comprehensive Income**:
     - **Category B**: `<= 100,000` (2%), `<= 500,000` (3%), `<= 1,000,000` (5%), `<= 1,500,000` (7%), `<= 2,000,000` (9%) of Total Revenues.
     - **Category A**: `30%` of Business Profit Before Tax.
   - **IFRS Statement of Financial Position (SFP)** ordered from Less Liquidity to Higher Liquidity (Non-Current Assets, Current Assets, Capital, Non-Current Liabilities, Current Liabilities).
   - **Statement of Cash Flows & Statement of Changes in Equity (IFRS)**.

## Technology Stack
- Flutter & Dart (Material 3)
- SQLite (`sqflite` & `sqflite_common_ffi` for Android and Windows)
- A4 PDF Generation & Excel Export (`pdf`, `printing`, `excel`, `share_plus`, `qr_flutter`)
- Automated CI/CD builds via GitHub Actions
