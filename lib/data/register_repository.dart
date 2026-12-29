import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/register.dart';

/// The outcome of opening the stored register.
///
/// A corrupt or unreadable file is NOT quietly turned into an empty register:
/// an empty treatment log that reads as "nothing was ever applied" is the most
/// dangerous failure this tool could have. So a parse failure comes back as an
/// [error], and the store refuses to write over the file until it is resolved.
class RegisterLoad {
  const RegisterLoad.ok(this.register) : error = null;
  const RegisterLoad.failed(this.error) : register = Register.empty;

  final Register register;
  final String? error;

  bool get isError => error != null;
}

/// Reads and writes the one register file on the device.
class RegisterRepository {
  RegisterRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that will not give the app storage: it still runs and still
  /// computes, it just cannot keep anything, and says so.
  RegisterRepository.unavailable() : _prefs = null;

  static const String storageKey = 'pestguard.register.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  RegisterLoad load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const RegisterLoad.ok(Register.empty);
    }
    try {
      return RegisterLoad.ok(
        Register.fromJsonStrict(jsonDecode(raw) as Object?),
      );
    } on FormatException catch (e) {
      return RegisterLoad.failed(
        'The saved data could not be read (${e.message}).',
      );
    } on Object catch (_) {
      return const RegisterLoad.failed('The saved data could not be read.');
    }
  }

  /// Writes the register. Returns false if the platform refused to store it,
  /// so the caller can tell the operator the last change is not safe.
  Future<bool> save(Register register) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(register.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
