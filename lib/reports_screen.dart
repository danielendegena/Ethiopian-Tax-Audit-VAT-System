  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('MoR Declarations, Audits & IFRS'),
          backgroundColor: const Color(0xFF004D40),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amber,
            tabs: [
              Tab(text: '1. VAT & WHT Declaration'),
              Tab(text: '2. VAT & General Audit'),
              Tab(text: '3. Income Statement'),
              Tab(text: '4. IFRS Financial Position'),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              color: Colors.teal.shade50,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: ['Monthly', 'Annual', 'Multi-Year'].map((t) {
                      bool sel = _periodType == t;
                      return ChoiceChip(
                        label: Text(t, style: TextStyle(color: sel ? Colors.white : Colors.black87, fontSize: 12)),
                        selected: sel,
                        selectedColor: const Color(0xFF004D40),
                        onSelected: (v) {
                          if (v) {
                            setState(() => _periodType = t);
                            _loadReports();
                          }
                        },
                      );
                    }).toList(),
                  ),
                  if (_periodType == 'Monthly')
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        DropdownButton<int>(
                          value: _selectedYear,
                          items: List.generate(12, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(value: y, child: Text('Year: $y')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedYear = v);
                              _loadReports();
                            }
                          },
                        ),
                        const SizedBox(width: 20),
                        DropdownButton<int>(
                          value: _selectedMonth,
                          items: List.generate(12, (i) => i + 1)
                              .map((m) => DropdownMenuItem(value: m, child: Text('Month: $m')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedMonth = v);
                              _loadReports();
                            }
                          },
                        ),
                      ],
                    ),
                  if (_periodType == 'Annual')
                    DropdownButton<int>(
                      value: _selectedYear,
                      items: List.generate(12, (i) => 2020 + i)
                          .map((y) => DropdownMenuItem(value: y, child: Text('Fiscal Year: $y')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _selectedYear = v);
                          _loadReports();
                        }
                      },
                    ),
                  if (_periodType == 'Multi-Year')
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('From: '),
                        DropdownButton<int>(
                          value: _startYear,
                          items: List.generate(12, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _startYear = v);
                              _loadReports();
                            }
                          },
                        ),
                        const SizedBox(width: 20),
                        const Text('To: '),
                        DropdownButton<int>(
                          value: _endYear,
                          items: List.generate(12, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _endYear = v);
                              _loadReports();
                            }
                          },
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('MoR VAT & WHT Declaration', _buildVatWhtLines()),
                            _morReportHeader('VALUE ADDED TAX (VAT) DECLARATION FORM'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('SECTION A: OUTPUT VAT (SALES)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                                    const Divider(),
                                    _lineRow('Line 10: Standard Rated Sales (15%)', _data['taxableSales'] ?? 0),
                                    _lineRow('Line 20: Zero-Rated Sales (0%)', _data['zeroRatedSales'] ?? 0),
                                    _lineRow('Line 30: Exempt Sales', _data['exemptSales'] ?? 0),
                                    _lineRow('Line 40: Total Sales Revenue', _data['totalRevenue'] ?? 0, bold: true),
                                    _lineRow('Line 50: Output VAT Collected (15%)', _data['outputVat'] ?? 0, bold: true),
                                    const SizedBox(height: 10),
                                    const Text('SECTION B: INPUT VAT (PURCHASES)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal)),
                                    const Divider(),
                                    _lineRow('Line 60: Deductible Input VAT (15%)', _data['inputVat'] ?? 0, bold: true),
                                    const Divider(),
                                    _lineRow(
                                      (_data['netVatPayable'] ?? 0) >= 0
                                          ? 'Line 70: Net VAT Payable to MoR'
                                          : 'Line 80: VAT Credit Carried Forward',
                                      (_data['netVatPayable'] ?? 0).abs(),
                                      bold: true,
                                      color: (_data['netVatPayable'] ?? 0) >= 0 ? Colors.red.shade700 : Colors.green.shade700,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _morReportHeader('WITHHOLDING TAX (WHT) DECLARATION FORM'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _lineRow('WHT Withheld on Our Sales (3% Receivable)', _data['whtReceivable'] ?? 0, color: Colors.green.shade700),
                                    _lineRow('WHT Deducted from Licensed Vendors (3%)', _data['whtPayable3'] ?? 0),
                                    _lineRow('WHT Deducted from Unlicensed Vendors (30%)', _data['whtPayable30'] ?? 0),
                                    const Divider(),
                                    _lineRow('Total WHT Payable to MoR', _data['totalWhtPayable'] ?? 0, bold: true, color: Colors.red.shade700),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('VAT & General Transaction Audit Report', _buildVatWhtLines()),
                            _morReportHeader('VAT AUDIT & GENERAL TRANSACTION AUDIT REPORT'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('1. VAT AUDIT SCHEDULE (${_salesRows.length} Sales Invoices)', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    if (_salesRows.isEmpty)
                                      const Text('No sales invoices recorded in this period.')
                                    else
                                      ..._salesRows.map((s) => Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 3),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(child: Text('${s['date']} | ${s['customer_name']} (${s['invoice_no'] ?? '-'})', style: const TextStyle(fontSize: 12))),
                                                Text('VAT: ${(s['vat_amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          )),
                                    const Divider(),
                                    _lineRow('Total Audited Output VAT', _data['outputVat'] ?? 0, bold: true),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('2. GENERAL PURCHASE & WHT AUDIT (${_purchaseRows.length} Bills)', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    if (_purchaseRows.isEmpty)
                                      const Text('No purchase bills recorded in this period.')
                                    else
                                      ..._purchaseRows.map((p) => Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 3),
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(child: Text('${p['date']} | ${p['vendor_name']} (${p['category']})', style: const TextStyle(fontSize: 12))),
                                                Text('InVAT: ${(p['vat_amount'] as num).toStringAsFixed(2)} | WHT: ${(p['wht_amount'] as num).toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                          )),
                                    const Divider(),
                                    _lineRow('Total Audited Input VAT', _data['inputVat'] ?? 0, bold: true),
                                    _lineRow('Total Audited WHT Payable', _data['totalWhtPayable'] ?? 0, bold: true),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                                                ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('Statement of Comprehensive Income', _buildIncomeStatementLines()),
                            _morReportHeader('STATEMENT OF COMPREHENSIVE INCOME'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _lineRow('Total Revenue (Sales)', _data['totalRevenue'] ?? 0, bold: true),
                                    _lineRow('Less: Cost of Goods Sold (COGS)', -(_data['cogs'] ?? 0)),
                                    const Divider(),
                                    _lineRow('Gross Profit', _data['grossProfit'] ?? 0, bold: true),
                                    const SizedBox(height: 6),
                                    _lineRow('Operating & Admin Expenses', -(_data['operatingExpenses'] ?? 0)),
                                    _lineRow('Payroll & Employer Pension (11%)', -(_data['payrollAndPension'] ?? 0)),
                                    _lineRow('Tax Depreciation Expense', -(_data['depreciation'] ?? 0)),
                                    const Divider(),
                                    _lineRow('NI / Loss Before Tax', _data['niBeforeTax'] ?? 0, bold: true, color: Colors.indigo),
                                    _lineRow(
                                      (_data['taxCategory'] == 'Category B')
                                          ? 'Business Profit Tax (${((_data['appliedTaxRate'] ?? 0.02) * 100).toStringAsFixed(0)}% of Total Revenue - Cat B)'
                                          : 'Business Profit Tax (30% - Cat A)',
                                      -(_data['businessProfitTax'] ?? 0),
                                      color: Colors.red.shade700,
                                    ),
                                    const Divider(thickness: 1.5),
                                    _lineRow(
                                      'NI / Loss After Business Profit Tax',
                                      _data['niAfterTax'] ?? 0,
                                      bold: true,
                                      color: (_data['niAfterTax'] ?? 0) >= 0 ? Colors.teal.shade900 : Colors.red.shade800,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),

                          ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            _exportActionBar('IFRS Statement of Financial Position', _buildSfpLines()),
                            _morReportHeader('IFRS STATEMENT OF FINANCIAL POSITION'),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('ASSETS (Less Liquidity -> Higher Liquidity)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    const Text('1. Non-Current Assets (Fixed Assets)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Land & Buildings (Net)', _data['buildingsNet'] ?? 0),
                                    _lineRow('  • Machinery & Vehicles (Net)', _data['machineryVehiclesNet'] ?? 0),
                                    _lineRow('  • Office Furniture & Computers (Net)', _data['furnitureComputersNet'] ?? 0),
                                    _lineRow('Total Non-Current Assets', _data['totalNonCurrentAssets'] ?? 0, bold: true),
                                    const SizedBox(height: 8),
                                    const Text('2. Current Assets (Less Liquid -> More Liquid)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Merchandise Inventory', _data['endingInventory'] ?? 0),
                                    _lineRow('  • Note & Accounts Receivable', _data['noteAndAcctsReceivable'] ?? 0),
                                    _lineRow('  • Withholding Tax Receivable (3%)', _data['whtReceivable'] ?? 0),
                                    _lineRow('  • Cash on Hand & at Bank', _data['cashAndBank'] ?? 0),
                                    _lineRow('Total Current Assets', _data['totalCurrentAssets'] ?? 0, bold: true),
                                    const Divider(thickness: 1.5),
                                    _lineRow('TOTAL ASSETS', _data['totalAssets'] ?? 0, bold: true, color: Colors.teal.shade900),
                                                                        const SizedBox(height: 14),
                                    const Text('CAPITAL & LIABILITIES (Less Liquidity -> Higher Liquidity)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo)),
                                    const Divider(),
                                    const Text('1. Capital (Equity)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Paid-in Capital', _data['paidInCapital'] ?? 0),
                                    _lineRow('  • Retained Earnings (NI After Tax)', _data['retainedEarnings'] ?? 0),
                                    _lineRow('Total Capital', _data['totalCapital'] ?? 0, bold: true),
                                    const SizedBox(height: 8),
                                    const Text('2. Non-Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Long-Term Loans & Notes', _data['totalNonCurrentLiabilities'] ?? 0),
                                    _lineRow('Total Non-Current Liabilities', _data['totalNonCurrentLiabilities'] ?? 0, bold: true),
                                                                        const SizedBox(height: 8),
                                    const Text('3. Current Liabilities', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    _lineRow('  • Accounts Payable', _data['accountsPayable'] ?? 0),
                                    _lineRow('  • Net VAT Payable (15%)', (_data['netVatPayable'] ?? 0) > 0 ? (_data['netVatPayable'] ?? 0) : 0.0),
                                    _lineRow('  • WHT & Payroll Tax Payable', (_data['totalWhtPayable'] ?? 0) + (_data['payrollTaxPayable'] ?? 0)),
                                    _lineRow('  • Pension Payable (7% + 11%)', _data['pensionPayable'] ?? 0),
                                    _lineRow('  • Business Profit Tax Payable', _data['businessProfitTax'] ?? 0),
                                    _lineRow('Total Current Liabilities', _data['totalCurrentLiabilities'] ?? 0, bold: true),
                                    const Divider(thickness: 1.5),
                                    _lineRow('TOTAL CAPITAL & LIABILITIES', _data['totalCapitalAndLiabilities'] ?? 0, bold: true, color: Colors.teal.shade900),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}


                        
                        
