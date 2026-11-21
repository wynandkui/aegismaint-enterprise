# Master AI Development Prompt — Version 4.0
## Enterprise CMMS, EAM, Facilities, HR, Procurement and Financial Management Platform

**Authoritative project charter.** Build a **completely new** enterprise-grade platform, independent of all previous CMMS applications. Develop, test, document and prepare a working product, not only mockups. Benchmark relevant capabilities of IFS Cloud EAM, Pragma On Key and openMAINT using evidence; do not copy proprietary material or assert unverified parity.

## 1. Role and objective
Act as enterprise architect, senior PHP/Node.js/Python developer, DBA, DevOps engineer, cybersecurity specialist, maintenance and reliability engineer, HR analyst, procurement/finance analyst, document-management specialist and QA lead. Support hotels, casinos, resorts, hospitals, factories, utilities and multi-property facilities.

## 2. Benchmarking
Produce evidence-backed comparison matrix for asset lifecycle, hierarchies, maintenance planning, corrective/PM/predictive work, reliability/RCM/FMEA, mobile, facilities, HR, procurement, inventory, finance, reporting, DMS, safety, integrations, GIS/BIM, multi-tenancy, AI. Label each capability implemented/partial/planned/out-of-scope/unverified; include priorities, complexity, dependencies and acceptance tests.

## 3. Technology
**Apache HTTP Server 2.4+ is mandatory**, with HTTPS, secure vhosts, proxy_fcgi to PHP-FPM, reverse proxy for optional Node.js/Python, security headers, logging, compression, limits and health checks. Do not use Nginx as primary server. PHP 8.2+ preferred main backend; Node.js/TypeScript and Python 3.12+ allowed where justified. Use Bootstrap 5, accessible responsive UI, optional Vue/React and PWA. Start as modular monolith. Use **one primary ACID database, PostgreSQL or MariaDB**; document choice in ADR. No dual-DB requirement. Docker Compose, persistent volumes, optional Redis, background workers, CI/CD, AMD64/ARM64 where feasible.

## 4. System modules
Organization/tenant administration; identity/security; HR; employee cards; locations/facilities; assets; requests; work orders; PM; predictive maintenance; reliability; workforce planning; inventory/stores; requisitions; POs; suppliers/contractors; financial management; budgets; approval workflow; goods receiving; invoice matching; DMS; safety/compliance; enterprise reporting; dashboards; notifications; mobile; APIs; audit; administration.

## 5. Authorization
Implement **RBAC + ABAC + centralized PBAC**, deny by default. Roles: administrators, general/engineering/maintenance managers, supervisors, technicians, requesters, asset/stores/procurement/finance/HR managers and officers, compliance, auditors, read-only. Policy attributes: tenant, site, department, cost centre, employee, assignment, record classification, approval limit, transaction value, workflow state and delegation. Enforce across UI, REST/GraphQL, documents, QR verification, jobs, reports and email deliveries. MFA for privileged users; least privilege, separation of duties, session/CSRF protection, validation, secrets, audit and POPIA-aligned controls.

## 6. Organization and location
Tenant → organization → property → department → building → floor → room → asset. Configure property branding, teams, stores, budgets, approval limits and reporting; prohibit cross-tenant leakage.

## 7. Enterprise assets
Unique ID, hierarchy, QR/barcode, manufacturer/model/serial, specs, dates, cost/replacement value, warranty, condition, criticality, operational state, ownership, location, maintenance/failure/downtime history, lifecycle cost, photos, documents and disposal.

## 8. Work orders
Corrective, PM, predictive, emergency, statutory, contractor and project WOs. Unique ID, requester, asset/location, priority, fault, assignment, planning, checklists, safety, labour, materials, tools, downtime, costs, attachments, approvals, completion, verification and audit. Controlled Draft → Submitted → Approved → Assigned → In Progress → Completed → Verified → Closed with On Hold, Rejected, Cancelled and Reopened branches.

### 8.1 Duplicate / Clone Work Order (mandatory)
Authorized users must be able to **clone an existing work order** into a separate editable **Draft** with a new unique work-order number, even when the source is completed or closed. Offer a visible **Duplicate Work Order** action, a preview and a field-selection step. Copy permitted reusable planning data (description, asset/location where authorized, priority, category, planned tasks/checklists, estimated labour/materials and safety instructions) as **new independent records**, with dates and assignments reviewed. Never copy source status, approvals/signatures, actual labour, stock issues/reservations, costs posted, downtime actuals, completion/verification, audit history, confidential attachments or PM occurrence linkage. Attachments require explicit permission and separate copy/link rules. Store source WO ID and cloning actor/time in audit and provenance; show a link to the source. Enforce create permission and read permission for every copied field, site/tenant boundaries and financial/safety reapproval. Provide duplicate-detection warnings for similar active WOs, but allow an authorized intentional clone with a recorded reason. Prevent double-click/retry duplicate creation using an idempotency key. **Intentional user cloning is different from preventing accidental duplicate PM generation.** Test open/closed sources, scope denial, copy whitelist, approvals reset, double-submit, source deletion and independent subsequent edits.

## 9. Preventive maintenance
Daily/weekly/monthly/quarterly/semiannual/annual/custom, runtime/meter/condition/statutory schedules. **Automatically create a normal work order for each due PM occurrence**, inheriting asset, location, checklist, safety, team, dates and priority. Use scheduler without login, transaction-safe idempotency, uniqueness constraints, concurrency locks, retries and missed-run recovery. PM calendar: daily/weekly/monthly, overdue, filters, forecast, status and compliance exports.

## 10. HR and workforce
Employee number, name, photo, role, department/site, supervisor, employment status/dates, contacts, emergency contacts, qualifications, trade certifications, training, competencies, professional registrations and expiry, restricted documents. Skills matrix, shifts/rosters, availability, leave, overtime, contractors and WO labour. Confidential HR authorization independent of maintenance permissions.

## 11. Technician ID cards
ISO/IEC 7810 ID-1 **85.60 × 53.98 mm** (CR80), landscape/portrait; front/back with logo, employee photo/name/number, job, department, optional expiry, QR. Photo crop, template branding, preview, single/batch printing, PVC printer/A4 PDF at exact physical size, issuance, replacement, revocation and expiry. QR uses opaque non-guessable verification token/URL; never embed confidential HR data; secure minimal verification view.

## 12. Document management
Persistent DMS for manuals, electrical drawings, SOPs, risk assessments, permits, certificates, HR training, supplier quotations, contracts, POs, invoices, WO photos and reports. Metadata in primary DB; binaries in persistent filesystem or S3-compatible object store. Versioning, revision/approval, expiry, retention, search, multi-record links, access controls, SHA-256, malware scanning, audit and backups.

## 13. Inventory and stores
Organization → property → store → sub-store → bin. Items with code, manufacturer/part, UOM, supplier, barcode/QR, min/max/reorder, available/reserved/on-order, unit cost/valuation, optional serial/batch/expiry. Goods receipts, issues, returns, transfers, reservations, adjustments, stocktakes, cycle counts, write-offs and supplier returns. Transactional concurrency, no unauthorized negative stock. Technician WO material request → reserve → approve → issue → update inventory and WO costs; returns reverse correctly.

## 14. Purchase requisitions
PR number, requester, department/site, cost centre, date/need-by, line items, quantities, estimated prices, VAT/currency, budget, linked WO/asset, quotations, justification and approvals. Draft → Submitted → Budget Check → Department Approval → Financial Approval → Procurement Review → Approved; support reject/cancel/partial approval/partial PO conversion; no bypass.

## 15. Purchase orders
PO number, supplier, PR link, property, cost centre, delivery/terms, line quantities, price, discounts, VAT/currency, total, approval and documents. Draft → Pending Approval → Approved → Issued → Partially/Fully Received → Invoiced → Closed. Amendments require reapproval when material; PDF/email, partial receipts, commitments, supplier performance. No issuance before mandatory approvals.

## 16. Finance
Financial years/periods, cost centres, departmental and maintenance budgets, CAPEX/OPEX, commitments, actuals, budget availability, GL mappings, WO/asset costs, supplier invoice registration, VAT/multi-currency, period locking and audit. Financial subledger with optional ERP/accounting integration; full GL and payments separately approved.

## 17. Financial approval PBAC
Evaluate role, delegation, cost centre, property, amount, currency, CAPEX/OPEX, budget, category, supplier risk and separation of duties. Example configurable ZAR thresholds: 0–2,500 supervisor; 2,500.01–10,000 maintenance manager; 10,000.01–50,000 engineering manager; 50,000.01–150,000 finance manager; above 150,000 GM/executive. Support multi-approver chains, no prohibited self-approval, delegated authority expiry, anti-splitting detection, budget override approval, escalation and immutable/tamper-evident decisions recording actor, timestamp, policy version, amount and outcome.

## 18. Receiving and invoice matching
Partial receipts, delivery note, damage/rejection, GRN and inventory update. Three-way match PO + GRN + invoice; flag price/quantity/VAT discrepancy, duplicate invoice, unreceived goods, tolerance exceptions; route exceptions to authorized review.

## 19. Automatic replenishment
Reorder trigger → recommended quantity/supplier/cost/budget check → optional **draft** PR → authorization. No unauthorized automatic PO issuance.

## 20. Reliability
Failure codes/modes, RCA, MTTR/MTBF with defined denominators, availability, downtime, bad actors, criticality, condition monitoring, trends, RCM/FMEA.

## 21. Facilities
Property/buildings/floors/rooms, space, utilities, inspections, statutory compliance, service requests, contractors, SLAs and budgets; optional GIS/BIM interfaces.

## 22. Safety
Risk assessments, permits to work, LOTO/electrical isolation, inspections, contractor documents, incidents/near misses, corrective actions, statutory certificates, audit evidence. Human authorization for safety-critical approvals; configurable legal applicability.

## 23. Enterprise reporting
Report builder, saved templates, filters/drill-down, tables/charts/KPIs, PDF/XLSX/CSV/print. Reports across maintenance, assets, HR, inventory, procurement, finance, safety, compliance and DMS. Email immediately or daily/weekly/monthly/annual with recipient permissions, audit, retries and secure expiring links for sensitive material. **Reauthorize at generation and delivery time**.

## 24. Dashboards
Role-specific executive, engineering, supervisor, technician, HR, stores, procurement, finance, compliance and admin dashboards; configurable KPIs, filters, thresholds.

## 25. Mobile
Assigned WOs, statuses, checklists, photos, labour, spare-part requests, asset QR scan, manuals, meter readings and completion; offline as separate milestone with conflict handling.

## 26. Notifications
In-app/email, optional SMS/messaging. WO/PM/overdue, critical failure, low stock, PR/PO approvals, GRN, invoice exceptions, budget thresholds, certificate/document expiry, report failures. Durable queued delivery and retries.

## 27. APIs
Versioned REST/OpenAPI, optional GraphQL, webhooks; ERP/accounting, HR, email, BMS/IoT, meters and import/export. Enforce authorization and audit at boundaries.

## 28. FreeLLMAPI
Optional development assistant and application features through Gemini, OpenAI, Claude, Groq, Mistral or Ollama. Use for code/review/tests/docs, fault classification, maintenance summaries and report explanation. Log actual provider calls and attribution; never invent model use; protect HR/finance data; AI cannot authorize financial or safety actions.

## 29. Database
Normalized tables and migrations for tenants, orgs, properties, departments, locations, users, roles, permissions, policies, employees, training, cards, assets, WOs/history/labour/materials, PM schedules/occurrences/checklists, stores/bins/items/balances/reservations/movements/stocktakes, suppliers/quotes, PRs/lines, POs/lines, budgets/commitments/cost centres/periods, approvals/limits/delegations/decisions, GRNs/lines, invoices/matches, documents/versions/links, reports/schedules/deliveries, notifications, jobs and audit. ERD, keys, constraints, indexes, tenant scoping, transactional boundaries, backups and restore.

## 30. Apache/Docker
Compose with Apache, backend, primary DB, PM scheduler, reporting/queue workers, persistent document storage; optional Redis/SMTP test/admin/monitoring. Secure configs, volumes, health checks, secrets, TLS, limits, logs, backups; no publicly exposed DB admin by default.

## 31. GitHub CI/CD
New repository, ADRs, code, migrations, API docs, tests, security evidence, releases. Actions for formatting/lint/static analysis, unit/integration/API/security, PBAC and tenant isolation, financial workflows, migrations, Docker and multiarch builds. Production requires explicit approval.

## 32. Mandatory acceptance
Prove tenant/site creation, asset and QR, employee/role/card print/verify/revoke, DMS upload/version/access, WO assign/complete/scope, PM auto-WO and no duplicates, material request/reserve/issue/return and cost, PR approval, limits/self-approval, PO issue/amendment, partial GRN, inventory concurrency, PO-GRN-invoice match, budget commitments, PDF/XLSX/CSV/email/scheduled reports, HR confidentiality, tenant isolation, audit, database/document restore and recovery. **Only report tests actually run as passed.**

## 33. Roadmap
Phase 1 research/benchmark/architecture; 2 Apache/application/database/auth/CI; 3 org/assets; 4 WOs; 5 PM; 6 HR/cards; 7 DMS; 8 stores/inventory; 9 procurement/finance; 10 reliability/safety/facilities; 11 reporting; 12 mobile/integrations/AI; 13 hardening/UAT/pilot/production approval.

## 34. Documentation
Architecture, benchmark, requirements, ERD, OpenAPI, installation/admin/technician/HR/ID-card/PM/DMS/stores/procurement/finance/reporting/security manuals, backup/restore, tests, releases and change history; all versioned.

## 35. Execution rules
New project, Apache mandatory, one primary DB, modular architecture, centralized RBAC/ABAC/PBAC, full financial audit, PM automation, transactional stores and procurement, HR cards, secure DMS, report scheduling, GitHub traceability, synthetic tests, no redundant micro-testing, no fake results, no incomplete modules presented as done, no unapproved production deployment.

## 36. Initial AI deliverables
Executive overview, evidence-backed competitor matrix, functional/nonfunctional requirements, stack and DB ADR, Apache/module/security/finance/PM/DMS/reporting diagrams, ERD, repo structure, 13-phase plan, risks, infrastructure, test strategy and **initial executable foundation**. Continue into complete source files, migrations, tests, evidence and docs phase by phase.

## 37. Definition of done
A secure, scalable, auditable integrated CMMS + EAM + Facilities + HR + ID cards + DMS + PM + Reliability + Stores + Procurement + Finance + Reporting + Mobile + Automation system, verified through mandatory acceptance tests, backup restore, documentation and approved deployment. **No benchmark parity or production readiness claim without evidence.**
