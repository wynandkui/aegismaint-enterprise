# AegisMaint Enterprise — independent product and demonstration data policy

**Decision status: approved by project owner, 2026-11-21.**

## Ownership and independence

AegisMaint Enterprise is an independently developed, standalone CMMS project. It is not an employer-sponsored project and must not be represented as belonging to, endorsed by, operated by, or affiliated with the project owner's employer.

- Product name: **AegisMaint Enterprise**.
- Architecture: **multi-tenant and multi-property from the outset**. The product is not tied to a single hotel, resort, organization or industry-specific property.
- Use **fictional organizations, people, equipment, assets, work orders and site data** for demonstrations and integration fixtures. Do not copy employer-owned operational data, documents, photos, customer records, internal network configurations, brand assets or proprietary workflows without appropriate authorization.
- Never put real employer branding, names or identifiers into default database seed data, UI branding, screenshots, manuals, marketing examples, integration tests or deployment templates.
- Customer-specific configurations and branding belong in tenant-owned settings and are never hard-coded into the platform.

## Fictional demonstration organization

The following names are **invented demonstration placeholders**, not product branding or a claim that these entities exist:

| Concept | Demonstration value |
|---|---|
| Fictional tenant | Meridian Hospitality Group |
| Fictional property 1 | Meridian Bay Resort |
| Fictional property 2 | Meridian City Hotel |
| Fictional department | Engineering and Maintenance |
| Fictional example asset | GEN-001 — Backup Generator A |
| Fictional example work order | WO-DEMO-0001 — Generator inspection |

Do not assume the example properties have actual street addresses, legal registration, personnel, customer data or operating characteristics.

## Database implications

1. Keep `tenants` and `properties` generic. A tenant may operate multiple properties; every property is linked to its owning tenant.
2. Add future `organizations`, `departments`, `buildings`, `locations`, `assets` and other domain tables with explicit tenant isolation and appropriate property relationships.
3. Store organization and property names as data, never as schema names, fixed application constants or hard-coded permissions.
4. Keep synthetic demonstration seeds separate from schema migrations and production deployments; never enable them automatically in production.
5. Preserve neutral role names and industry-neutral identifiers where practical, with optional hospitality templates layered on top.

## Documentation convention

All new examples and screenshots must use fictional names. If a proposed example could be confused with a real employer or client, replace it before committing. Review this rule during code and documentation changes.
