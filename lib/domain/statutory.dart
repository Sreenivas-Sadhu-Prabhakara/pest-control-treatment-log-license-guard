/// The named rules this tool refers to, each with its source and whether that
/// source was confirmed.
///
/// Rates, validity periods and the India / Philippines agency split are held
/// here, in ONE place, as references — not baked into the logic. A figure the
/// tool is not sure of (the Philippine picture, in particular) is marked
/// unverified, and the UI shows that mark, not just the README. Where a
/// number drives anything, it is a suggestion the operator overrides with the
/// real date from their own document.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'money.dart';

/// Which country's rule set and currency a register uses.
enum CountryProfile {
  india('IN', 'India', Currency.inr),
  philippines('PH', 'Philippines', Currency.php);

  const CountryProfile(this.code, this.label, this.currency);

  final String code;
  final String label;
  final Currency currency;

  static CountryProfile fromCode(String? code) =>
      code == 'PH' ? CountryProfile.philippines : CountryProfile.india;
}

/// A rule reference shown in the app and the README.
class StatRef {
  const StatRef({
    required this.title,
    required this.detail,
    required this.sourceUrl,
    required this.sourceDate,
    this.verified = false,
  });

  final String title;
  final String detail;
  final String sourceUrl;
  final String sourceDate;

  /// True only when a source was confirmed. The UI stamps the rest
  /// "unverified — check current rules".
  final bool verified;
}

/// The India references, from the department's consolidated Insecticides Rules
/// and the `law_check` carried in the catalog entry.
const List<StatRef> indiaRefs = <StatRef>[
  StatRef(
    title: 'Pest control licence — validity 5 years',
    detail:
        'Insecticides Rules 1971, rule 10(3A). Validity 5 years; fee and renewal '
        'fee ₹1,000 per place. Required for operations using aluminium phosphide, '
        'methyl bromide, ethylene dibromide or other notified insecticides — ask '
        'which chemicals are used before assuming a licence is needed.',
    sourceUrl:
        'https://ppqs.gov.in/sites/default/files/insecticides_rules_1971.pdf',
    sourceDate: 'law_check verified 22 Dec 2026',
    verified: true,
  ),
  StatRef(
    title: 'Application / renewal / licence forms VI-A, VI-B, VI-C',
    detail:
        'Form VI-A to apply, VI-B to renew, VI-C is the licence. Fumigation needs '
        'separate permission from the Plant Protection Adviser, tracked on its own.',
    sourceUrl:
        'https://ppqs.gov.in/sites/default/files/insecticides_rules_1971.pdf',
    sourceDate: 'law_check verified 22 Dec 2026',
    verified: true,
  ),
  StatRef(
    title: 'Insecticides Act 1968 still in force (Bill in draft)',
    detail:
        'A Pesticides Management Bill was released in draft in Jan 2026 to replace '
        'the 1968 Act; it is not confirmed passed. Keep the Act name editable in '
        'case the new law takes effect.',
    sourceUrl:
        'https://www.downtoearth.org.in/amp/story/environment/pesticides-management-bill-2025-revised-draft-but-old-gaps-remain',
    sourceDate: 'law_check verified 22 Dec 2026',
    verified: false,
  ),
];

/// The Philippines references. The FDA / FPA split was NOT confirmed in either
/// agency's own text, so the profile carries both and claims neither is on its
/// own enough.
const List<StatRef> philippinesRefs = <StatRef>[
  StatRef(
    title: 'FDA regulates pest-control operators and handlers',
    detail:
        'For household and urban pest control the FDA licenses operators and '
        'certifies pesticide handlers (DOH AO 2019-0010 line of issuances). Record '
        'both the operator licence and each handler certificate, with the expiry '
        'date printed on each document.',
    sourceUrl: 'https://rrdportal.fda.gov.ph/docs/AO2024-0016.pdf',
    sourceDate: 'law_check verified 22 Dec 2026',
    verified: false,
  ),
  StatRef(
    title: 'FPA licence / registration — separate track',
    detail:
        'No pest-control-operator rule was found among the FPA\u2019s 2025\u20132026 '
        'circulars, and the line between FDA and FPA was not confirmed. Do not '
        'assume an FPA licence alone is enough. Record any FPA licence separately.',
    sourceUrl: 'https://fpa.da.gov.ph/issuances/memorandum-circulars/',
    sourceDate: 'law_check verified 22 Dec 2026',
    verified: false,
  ),
];

List<StatRef> refsFor(CountryProfile profile) =>
    profile == CountryProfile.philippines ? philippinesRefs : indiaRefs;

/// Default suggested licence validity, in years, used only to *suggest* an
/// expiry when the operator enters an issue date but no expiry. India's 5 is
/// sourced; the Philippine value is unknown, so there is no suggestion and the
/// operator must enter the real date.
int? defaultValidityYears(CountryProfile profile) =>
    profile == CountryProfile.india ? 5 : null;
