import 'package:flutter/foundation.dart';

import '../domain/chemical.dart';
import '../domain/contract.dart';
import '../domain/dates.dart';
import '../domain/licence.dart';
import '../domain/quantity.dart';
import '../domain/register.dart';
import '../domain/statutory.dart';
import '../domain/treatment.dart';
import 'register_repository.dart';

/// Holds the one register the app is showing and writes every change to the
/// device. All the arithmetic and the hash chaining live in [Register]; this
/// class decides *when* to save and where new ids come from.
///
/// If the stored file could not be read, the store is [blocked]: it refuses
/// every write so a damaged file is never overwritten, and the UI shows the
/// error instead of an empty screen that would read as "nothing recorded".
class RegisterStore extends ChangeNotifier {
  RegisterStore(this._repository) {
    final load = _repository.load();
    _register = load.register;
    _loadError = load.error;
  }

  final RegisterRepository _repository;

  late Register _register;
  Register get register => _register;

  String? _loadError;
  String? get loadError => _loadError;

  String? _saveError;
  String? get saveError => _saveError;

  /// Writes are refused while the stored file is unreadable.
  bool get blocked => _loadError != null;

  bool get isPersistent => _repository.isPersistent;

  int _sequence = 0;
  String _newId(String prefix) {
    _sequence++;
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-$stamp-$_sequence';
  }

  String newChemicalId() => _newId('c');
  String newLicenceId() => _newId('l');
  String newContractId() => _newId('k');

  /// Applies [next] to the in-memory register and tries to persist it.
  /// Returns true when the change was *applied* (i.e. the store is not
  /// blocked), even if persistence then failed — a failed write is surfaced
  /// through [saveError], not by silently discarding the change. Returns false
  /// only when the store is blocked by an unreadable file.
  Future<bool> _commit(Register next) async {
    if (blocked) return false;
    _register = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok
        ? null
        : 'The last change could not be saved to this device. It is in memory only and will be lost when the app closes.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
    return true;
  }

  // ----------------------------------------------------------- settings

  Future<void> setProfile(CountryProfile profile) =>
      _commit(_register.copyWith(profile: profile));

  Future<void> setFirmName(String name) =>
      _commit(_register.copyWith(firmName: name.trim()));

  Future<void> setLeadDays(int days) =>
      _commit(_register.copyWith(alertLeadDays: days < 0 ? 0 : days));

  // ----------------------------------------------------------- chemicals

  Future<bool> saveChemical(Chemical chemical) =>
      _commit(_register.withChemical(chemical));

  Future<void> deleteChemical(String id) =>
      _commit(_register.withoutChemical(id));

  // ----------------------------------------------------------- licences

  Future<bool> saveLicence(Licence licence) =>
      _commit(_register.withLicence(licence));

  Future<void> deleteLicence(String id) =>
      _commit(_register.withoutLicence(id));

  // ----------------------------------------------------------- contracts

  Future<bool> saveContract(Contract contract) =>
      _commit(_register.withContract(contract));

  Future<void> deleteContract(String id) =>
      _commit(_register.withoutContract(id));

  // ----------------------------------------------------------- the log

  /// Appends a treatment (or a correction) to the log. The chemical snapshot
  /// is frozen into the entry here. Returns the sealed entry, or `null` when
  /// the store is blocked.
  Future<TreatmentEntry?> logTreatment({
    required String contractId,
    required TreatmentKind kind,
    String? supersedesId,
    required CalendarDate eventDate,
    required String applicator,
    required Chemical chemical,
    required Quantity concentration,
    required Quantity area,
    required Quantity quantityApplied,
    String batchNo = '',
    String note = '',
  }) async {
    if (blocked) return null;
    final next = _register.appendTreatment(
      id: _newId('e'),
      contractId: contractId,
      kind: kind,
      supersedesId: supersedesId,
      eventDate: eventDate,
      recordedAt: DateTime.now(),
      applicator: applicator.trim(),
      chemical: ChemicalSnapshot.of(chemical),
      concentration: concentration,
      area: area,
      quantityApplied: quantityApplied,
      batchNo: batchNo.trim(),
      note: note.trim(),
    );
    final applied = await _commit(next);
    return applied ? next.treatments.last : null;
  }

  Future<void> deleteEverything() async {
    await _repository.clear();
    _register = Register.empty;
    _loadError = null;
    _saveError = null;
    notifyListeners();
  }
}
