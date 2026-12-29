/// The operator's own register of the pesticides they use.
///
/// This tool ships NO pesticide data. Doses, label concentrations and
/// registration numbers are safety-critical and specific to each product's
/// approved label — an authoritative-looking wrong value here is far worse
/// than an empty register the operator fills from the labels in front of them.
/// So every figure in a chemical record is entered by the operator and
/// attributed to the label they read it from.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'quantity.dart';

/// The result of checking a used concentration against a chemical's label
/// range. [notInRegister] and [rangeNotSet] are deliberately distinct from
/// [withinLabel]: an unchecked value must never read as a reassuring "within
/// range".
enum ConcentrationCheck {
  withinLabel,
  belowLabel,
  aboveLabel,
  rangeNotSet,
  notInRegister;

  bool get isReassuring => this == ConcentrationCheck.withinLabel;

  String get message => switch (this) {
    ConcentrationCheck.withinLabel => 'Within the label range you recorded',
    ConcentrationCheck.belowLabel => 'Below the label range you recorded',
    ConcentrationCheck.aboveLabel => 'ABOVE the label range you recorded',
    ConcentrationCheck.rangeNotSet => 'No label range on file — cannot check',
    ConcentrationCheck.notInRegister =>
      'Not in your chemical register — cannot check',
  };
}

/// A pesticide the operator uses, as they entered it from its label.
class Chemical {
  const Chemical({
    required this.id,
    required this.productName,
    this.activeIngredient = '',
    this.registrationNo = '',
    this.labelConcMin,
    this.labelConcMax,
    this.labelSource = '',
  });

  final String id;

  /// The product's trade name, as on the label.
  final String productName;

  /// e.g. "Chlorpyrifos 20% EC". Free text from the label.
  final String activeIngredient;

  /// CIB&RC (India) or FPA (Philippines) registration number, as the operator
  /// copied it from the label. The tool neither supplies nor validates it.
  final String registrationNo;

  /// The approved use-concentration range from the label, in percent, or
  /// `null` when the operator has not entered it. Both are needed before the
  /// tool will check a treatment's concentration.
  final Quantity? labelConcMin;
  final Quantity? labelConcMax;

  /// Where the figures came from, e.g. "Label on 1L can, printed 2026".
  final String labelSource;

  /// For duplicate detection: case, spaces and punctuation removed.
  String get normalizedName => normalizeName(productName);

  bool get hasLabelRange => labelConcMin != null && labelConcMax != null;

  /// Checks [used] (a percent quantity) against this chemical's label range.
  /// Returns [ConcentrationCheck.rangeNotSet] when no range is on file — never
  /// a reassuring answer from missing data.
  ConcentrationCheck check(Quantity used) {
    final lo = labelConcMin;
    final hi = labelConcMax;
    if (lo == null || hi == null) return ConcentrationCheck.rangeNotSet;
    if (used.milli < lo.milli) return ConcentrationCheck.belowLabel;
    if (used.milli > hi.milli) return ConcentrationCheck.aboveLabel;
    return ConcentrationCheck.withinLabel;
  }

  Chemical copyWith({
    String? productName,
    String? activeIngredient,
    String? registrationNo,
    Object? labelConcMin = _keep,
    Object? labelConcMax = _keep,
    String? labelSource,
  }) => Chemical(
    id: id,
    productName: productName ?? this.productName,
    activeIngredient: activeIngredient ?? this.activeIngredient,
    registrationNo: registrationNo ?? this.registrationNo,
    labelConcMin: labelConcMin == _keep
        ? this.labelConcMin
        : labelConcMin as Quantity?,
    labelConcMax: labelConcMax == _keep
        ? this.labelConcMax
        : labelConcMax as Quantity?,
    labelSource: labelSource ?? this.labelSource,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'productName': productName,
    if (activeIngredient.isNotEmpty) 'activeIngredient': activeIngredient,
    if (registrationNo.isNotEmpty) 'registrationNo': registrationNo,
    if (labelConcMin != null) 'labelConcMin': labelConcMin!.toJson(),
    if (labelConcMax != null) 'labelConcMax': labelConcMax!.toJson(),
    if (labelSource.isNotEmpty) 'labelSource': labelSource,
  };

  static Chemical? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['productName'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    return Chemical(
      id: id,
      productName: name,
      activeIngredient: raw['activeIngredient'] is String
          ? raw['activeIngredient'] as String
          : '',
      registrationNo: raw['registrationNo'] is String
          ? raw['registrationNo'] as String
          : '',
      labelConcMin: Quantity.fromJson(raw['labelConcMin']),
      labelConcMax: Quantity.fromJson(raw['labelConcMax']),
      labelSource: raw['labelSource'] is String
          ? raw['labelSource'] as String
          : '',
    );
  }
}

const Object _keep = Object();

/// Removes case, whitespace and punctuation so "Termidor SC" and "termidor-sc"
/// are seen as the same product rather than silently becoming two.
String normalizeName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
