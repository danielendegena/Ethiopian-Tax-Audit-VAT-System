# Ethiopian Tax Audit, MoR VAT & Peachtree IFRS Accounting System

## Project Overview
A cross-platform (Android & Windows) offline accounting, Ethiopian Ministry of Revenue (MoR) tax compliance, and IFRS financial reporting application modeled after Peachtree (Sage 50) Accounting architecture.

## Main Modules (Peachtree Architecture)
1. **System Activation & Security**
   - Unique 6-digit Request Code generation and formula-based activation gate.
2. **Company Information Setup**
   - Full taxpayer profile: Company Name, TIN No, VAT Registration No, Taxpayer Category (Category A or B), Business Entity (PLC, Sole Proprietorship, Partnership, Share Company, NGO, Public Sector, Cooperative), Business Type, Address, Phone, Email, Paid-in Capital, and Non-Current Liabilities.
3. **Maintain (Peachtree Master Setup)**
   - **Chart of Accounts (COA)**: Ordered by IFRS liquidity (Less Liquid to Higher Liquid).
   - **Customers / Prospects**: TIN, VAT registration, credit limits, and beginning balances.
   - **Vendors**: TIN and Business License tracking for 3% vs. 30% Withholding Tax (WHT).
   - **Inventory Items**: Item IDs, unit costs, selling prices, stock on hand, and VAT classifications.
   - **Fixed Assets**: Ethiopian tax depreciation pools (25%, 20%, 5%).
   - **Employees**: Payroll master records and allowances.
4. **Tasks (Daily Accounting Transactions)**
   - **Sales / Invoicing**: Standard 15%, Zero-Rated 0%, and Exempt VAT; 3% WHT Receivable; Cash, Bank, and Credit/Note Receivable.
   - **Purchases / Receive Inventory**: Input VAT (15%), 3% / 30% WHT Payable, Merchandise Purchases, and Operating Expenses.
   - **Payroll Entry**: Updated Ethiopian Employment Income Tax brackets (2,000+ ETB exempt threshold) and 7% Employee + 11% Employer Pension.
   - **General Journal Entry**: Double-entry Debit/Credit vouchers with source document references.
5. **Reports & Financial Statements (MoR & IFRS)**
   - **VAT & WHT Declarations** (Monthly & Annual) formatted with MoR standard headers.
   - **VAT Audit & General Transaction Audit Reports** (Monthly, Annual, and Multi-Year).
   - **Statement of Comprehensive Income** (Category A: 30% Business Profit Tax | Category B: 2%–9% of Total Revenue per amended Ethiopian tax proclamation).
   - **IFRS Statement of Financial Position (SFP)** ordered from Less Liquidity to Higher Liquidity (Non-Current Assets, Current Assets, Capital, Non-Current Liabilities, Current Liabilities).

## Technology Stack
- Flutter & Dart (Material 3)
- SQLite (`sqflite` & `sqflite_common_ffi` for Android and Windows)
- Automated CI/CD builds via GitHub Actions
