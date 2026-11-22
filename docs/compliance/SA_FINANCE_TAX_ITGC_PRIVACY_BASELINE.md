# AegisMaint Enterprise — SA System Audit & Compliance Gap Analysis

**22 November 2026 | Pre-implementation control-design assessment | Overall risk HIGH**

This is an internal readiness and design assessment, **not** a statutory audit, professional opinion, tax certification or assertion of CA(SA)/IRBA registration. Production finance and forensic export are not approved.

## 1. Executive summary

| Domain | Assessment | Principal gap |
|---|---|---|
| Financial/IFRS | Not demonstrated | No accepted GL, Capex/Opex, inventory costing, financial close or P2P controls |
| SARS tax | Not demonstrated | No accepted VAT engine, vendor tax verification or statutory retention controls |
| ITGC | Partially compliant at prototype level | Synthetic RBAC/audit evidence exists; independent WORM, DR, change management and production controls unverified |
| POPIA/PAIA | Not demonstrated | No accepted processing inventory, operator agreements, rights workflows or retention schedule |

The current PHP/PostgreSQL 17 scaffold has identity, asset and work-order migrations; inventory, procurement, budgets and invoices appear in the **design blueprint**, not verified deployed modules. `compose.yaml` exposes HTTP port 8088 by default; production TLS has not been accepted. Earlier MariaDB-primary/PostgreSQL-analytics requirements differ from ADR-0003 PostgreSQL-primary recommendation; obtain formal architecture approval. A11 and Security Gate 11 remain OPEN.

## 2. Financial and accounting controls

| ID | Requirement | Acceptance evidence | Status |
|---|---|---|---|
| FIN-01 | Tenant/property/cost-centre chart-of-accounts mapping; approved, idempotent journals; subledger-to-GL daily reconciliation; period locks | Mappings, posting batches, balanced reconciliation, exception report | OPEN |
| FIN-02 | IAS 16 / IFRS for SMEs Section 17 repair-versus-improvement decision tree; capitalization threshold; component replacements; Finance approval | Work order classifications, decisions, journal evidence | OPEN |
| FIN-03 | IAS 2 / SMEs Section 13 FIFO or weighted-average policy, stock movement ledger, stocktakes, obsolescence, write-offs; assess major spares as PPE where applicable | Valuation replay, count variance approvals, stock-to-GL reconciliation | OPEN |
| FIN-04 | Independent PO approval, GRN confirmation, supplier invoice three-way match, duplicate detection and tolerance-controlled exceptions | PO/GRN/invoice cases, blocked mismatches, override audit | OPEN |
| FIN-05 | IAS 16 depreciation/componentization/disposal, IAS 36 impairment indicators and IAS 37 qualifying provisions; finance asset register tie-out | Asset reconciliation, impairment and provision review | OPEN |

Companies Act sections 28–29 require reliable accounting records and appropriate financial reporting. A technician's maintenance classification is not sufficient accounting authorization. Tax deductibility under Income Tax Act section 11(d) must be distinguished from capital expenditure and any applicable sections 11(e)/12C allowances based on the facts.

## 3. ITGC and audit-trail integrity

| ID | Control | Required evidence | Status |
|---|---|---|---|
| ITGC-01 | Segregate vendor creation, bank edits, PO approval, GRN, invoice approval and payment release; JML, privileged access, periodic review | Denied conflicting-duty attempts and approved RBAC matrix | OPEN |
| ITGC-02 | Actor, tenant, timestamp, before/after, approvals and override provenance; tamper evidence and independent immutable/WORM retention | Signed records, access denials, off-system immutable copy, restore | OPEN |
| ITGC-03 | Git branch protections, independent change approval, CI, release rollback, encrypted backup, off-site restore and RPO/RTO | PR/release evidence, isolated restore, recovery metrics | OPEN |
| ITGC-04 | Hosting provider and subprocessor risk, shared-responsibility assessment, relevant ISAE 3402/SOC 1 or SOC 2 Type II reports | Contracts, control mapping, exception follow-up | OPEN |

Frameworks: ISA 315 (Revised), ISA 330, ISA 402, COBIT, ISO/IEC 27001 and King IV Principle 12. SOC/ISAE reports are service assurance evidence, **not** automatic CMMS certifications. The applicable corporate governance code/edition must be confirmed.

## 4. SARS tax compliance

| ID | Required control | Acceptance evidence | Status |
|---|---|---|---|
| TAX-01 | Valid VAT invoice fields, supplier/recipient details, supplier VAT number, recipient VAT number where required for full invoices, tax period cut-off, tax code and prohibited input-tax claims | VAT Act sections 16/20 rule tests; invoice image; blocked claims | OPEN |
| TAX-02 | Supplier VAT/TCS status where relevant, independent banking-change verification, duplicate vendor prevention | Supplier verification, callback log, two-person approval | OPEN |
| TAX-03 | Credit/debit note linkage, VAT reversals, original electronic documents, SARS-readable exports, record retention and legal holds | Tax reports, original records, retrieval demonstration | OPEN |

VAT full tax invoice requirements generally apply above R5,000 consideration; confirm current thresholds and all statutory particulars before hard-coding. SARS retention is generally at least five years in ordinary cases, subject to extensions for audits, disputes, unsubmitted returns and other statutory circumstances; legal/tax owners must approve the actual schedule. Electronic records must remain accessible and reproducible.

## 5. POPIA and PAIA compliance matrix

| ID | Control | Acceptance evidence | Status |
|---|---|---|---|
| PRIV-01 | Processing register and data minimization for employees, contractors, suppliers, tenants, visitors; classify IDs, contact data, bank details, biometrics and access logs | Data map, purpose/lawful basis, access matrix | OPEN |
| PRIV-02 | POPIA section 19 safeguards, section 22 incident notification workflow, section 72 transfer assessment; TLS, encryption at rest, operator agreements, hosting location | Security tests, incident playbook, signed contracts | OPEN |
| PRIV-03 | POPIA rights and PAIA requests, identity checks, response tracking, lawful rectification/deletion, exemptions, retention and legal holds | Request register, decisions, export/rectification evidence | OPEN |

Apply POPIA's eight lawful-processing conditions and PAIA access rules. Deletion must not override statutory retention, legal holds or other lawful preservation duties. A PAIA request is not an unconditional right to delete records.

## 6. Audit testing program — mandatory before go-live

| Test | Control objective | System test step | Evidence required |
|---|---|---|---|
| T01 | Accurate GL | Post sample PO/GRN/invoice/stock issue; reconcile GL and subledger | Journal IDs, balanced reconciliation, exceptions |
| T02 | Capex/Opex | Classify repair, replacement and enhancement WOs; test Finance-only approval | IAS 16 decisions, accounting policy, journals |
| T03 | Inventory | Replay receipts/issues under approved costing method and stocktake adjustment | Cost layers/average, movement ledger, approved variance |
| T04 | Three-way match | Test mismatched quantity/price, duplicate invoice, missing GRN | Blocks, tolerance policy, overrides |
| T05 | SoD | Attempt vendor bank edit, PO approval, receipt and payment by same actor | Denied actions, SoD matrix, access log |
| T06 | Audit | Attempt audit change/delete and verify off-system retained evidence | Denial, signature/anchor, immutable archive |
| T07 | Change/DR | Trace change request to release and restore isolated backup | PR approvals, CI, restore log, RPO/RTO |
| T08 | VAT | Test valid/invalid invoice, blocked input tax, credit note and period lock | VAT report, validation failures, source invoices |
| T09 | SARS records | Retrieve historic invoice with original and metadata; apply legal hold | Readable export, retention/hold trail |
| T10 | POPIA/PAIA | Simulate access/rectification request, breach and cross-border assessment | Request log, incident record, operator contracts |

**Immediate red flags:** no approved GL integration, unsegregated supplier/banking/payment privileges, unvalidated VAT deductions, no accepted stock valuation, no independent immutable audit archive, untested backup restoration, HTTP-only deployment, undefined retention, undocumented cross-border operators, and no Information Officer rights-request workflow.

## Fieldwork questions and stop/go

Finance/IT/Tax/Legal must confirm: legal entity and IFRS basis; VAT registration and tax calendar; ERP/GL and cost-centre mappings; capitalization thresholds; stock costing; PO/invoice tolerances; supplier/bank-change approval owners; production hosting and subprocessor locations; Information Officer/PAIA manual; retention schedule; RPO/RTO; independent WORM and key custody; release and audit sign-off owners.

**STOP:** No financial posting, payment authorization, VAT filing or forensic export enabled merely because this baseline is documented. Require implemented controls, independently witnessed test evidence and owner sign-off. Legal/tax thresholds must be checked against current primary authority before production configuration.
