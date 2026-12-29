# Pest Control Treatment Log & Licence Guard

Part of **[Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/)** — open-source tools for micro and small businesses in India and the Philippines.

An offline, on-device Flutter app for pest-control operators. It keeps a tamper-evident on-site treatment log, fills a treatment certificate and warranty card from that log, and warns before any firm or applicator licence lapses. No account, no server, no network calls.

## What it does

- **Contracts with a schedule.** One client, one site, the service type, your own warranty term, and planned treatment dates. Whether a planned date is done is derived from the log, not stored as a tick.
- **A treatment log that holds up.** Each entry records the chemical, concentration, batch/lot, area treated, quantity applied and applicator. It is **append-only**: no edit, no delete, no back-dating. A mistake is fixed by appending a **correction** that supersedes the original; both stay in the log. Each entry carries a SHA-256 hash of the previous entry (canonical-form version `pctll-treatment-v1`), so the log is **tamper-evident** — a verify step re-walks the chain and names the first entry that was changed. The chemical's label range is **snapshotted into the entry**, so editing a chemical later cannot change how a past treatment reads.
- **Treatment certificate & warranty card.** Built from the log: the treatments, exact totals per unit, and the warranty end date (last treatment + your term). Stamped a **draft**, and copy/export is gated behind an acknowledgement that you have checked the layout.
- **Licence guard.** The firm's licence and each applicator's certificate, each with the expiry date you copy from the document and an alert `N` days before it lapses. A licence with no expiry recorded is flagged as *attention*, never assumed current.

## Who it's for

Pest-control operators — termite, general, fumigation, rodent — working on contracts in India and the Philippines, who must record what was applied where, issue warranty certificates (especially anti-termite), and keep their operator licences current.

## The named rules it refers to

The app refers to these rules; it does not implement a verdict on them. Figures marked **unverified** are shown as unverified in the app too, and any figure that drives a date (e.g. a suggested validity) is only a suggestion you override with the real date from your document. Rules verified against sources on **22 December 2026** (the catalog `law_check`).

| Rule | What the app uses it for | Status | Source (date) |
|------|--------------------------|--------|---------------|
| Insecticides Rules 1971, rule 10(3A) — commercial pest-control licence: 5-year validity, ₹1,000 fee/renewal per place; required for aluminium phosphide, methyl bromide, EDB and other notified insecticides | India profile: suggested 5-year validity to pre-fill (overridable) and reference fee | **Verified** | [ppqs.gov.in — Insecticides Rules 1971](https://ppqs.gov.in/sites/default/files/insecticides_rules_1971.pdf) (law_check, 22 Dec 2026) |
| Forms VI-A (apply), VI-B (renew), VI-C (licence); fumigation needs separate Plant Protection Adviser permission | India profile: form names shown; fumigation flagged as a separate permission to track | **Verified** | [ppqs.gov.in — Insecticides Rules 1971](https://ppqs.gov.in/sites/default/files/insecticides_rules_1971.pdf) (law_check, 22 Dec 2026) |
| Insecticides Act 1968 still in force; Pesticides Management Bill in draft (Jan 2026), not confirmed passed | Shown as context; Act name is not hard-coded into any computation | **Unverified** (Bill status not confirmed) | [downtoearth.org.in — Pesticides Management Bill](https://www.downtoearth.org.in/amp/story/environment/pesticides-management-bill-2025-revised-draft-but-old-gaps-remain) (law_check, 22 Dec 2026) |
| Philippines — FDA licenses pest-control operators and certifies pesticide handlers (DOH AO 2019-0010 line) | PH profile: separate fields for the FDA operator licence and handler certificate | **Unverified** (FDA/FPA split not confirmed in agency text) | [rrdportal.fda.gov.ph — AO 2024-0016](https://rrdportal.fda.gov.ph/docs/AO2024-0016.pdf) (law_check, 22 Dec 2026) |
| Philippines — FPA licence/registration is a separate track; an FPA licence alone is not assumed sufficient | PH profile: separate FPA field | **Unverified** (no pest-control-operator rule found in FPA 2025–26 circulars) | [fpa.da.gov.ph — Memorandum Circulars](https://fpa.da.gov.ph/issuances/memorandum-circulars/) (law_check, 22 Dec 2026) |

**Pesticide label concentrations and registration numbers are not in this table and are not shipped with the app.** They are safety-critical and specific to each product's approved label; you enter them yourself, attributed to the label you read them from.

## Install and run

Requires Flutter 3.44+ (Dart SDK ^3.12.1).

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # all domain, log, certificate and widget tests
flutter analyze
dart format --output=none --set-exit-if-changed lib test
```

The only dependencies are `crypto` (the hash chain) and `shared_preferences` (the one local JSON file). The app requests no permissions beyond local storage and makes no network calls.

### Project layout

- `lib/domain/` — pure Dart, no Flutter imports: decimals/quantities/money, dates, the hash chain, the chemical/licence/contract/treatment models, the register, the certificate builder, and the statutory references. This is where the rules live and where the tests concentrate.
- `lib/data/` — the local JSON store and a small change-notifier over it.
- `lib/ui/` — the screens.
- `test/` — domain unit tests (including a hand-calculated certificate case and a tamper-detection test), a persistence round-trip, and a widget test that drives the real app end-to-end at phone width and at text scale 1.3.

## Scope and accuracy — what it does NOT do

- **It is not legal advice and makes no one compliant, certified or eligible.** It records and computes; it does not judge whether a licence is required or whether a treatment was adequate.
- **It ships no pesticide data.** Doses, label concentration ranges and registration numbers are yours to enter from the product label. A concentration it cannot check (no range on file, or the chemical not in your register) is reported as *cannot check* — never as *within range*.
- **The certificate and warranty layout is the tool's own**, not a prescribed official form. There is no single national format; check the generated text against your contract and any required form before issuing it.
- **Statutory figures may be out of date.** Each is shown with its source and an unverified mark where the source could not be confirmed. The India Insecticides Act may be replaced by the draft Pesticides Management Bill; the Philippine FDA/FPA split was not confirmed. Verify before relying on any figure.
- **No cloud, no sync, no automatic backup.** The register lives on one device. If it is lost or reset, the data goes with it unless you exported the manual backup. Two devices cannot share a register.
- **It sends nothing.** It prepares certificate and backup text for you to copy; you share or file it yourself.
- **It is not an accounting or tax tool** and calculates no interest or payroll.

## Licence

MIT — see [LICENSE](LICENSE).
