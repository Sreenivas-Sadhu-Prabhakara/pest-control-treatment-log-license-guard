/// The tamper-evident hash chain over the treatment log.
///
/// Each treatment entry stores the hash of the entry before it, plus a hash of
/// its own content. Change any past entry's content and every hash after it
/// stops matching, so a log that has been edited after the fact can be told
/// from one that has not — which is the whole point of a warranty record.
///
/// The canonical form carries a **version tag** ([chainVersion]). If a field
/// is ever added to the entry struct, old entries keep hashing under their
/// original version, so adding a field does not make every existing chain read
/// as broken.
///
/// Pure Dart: `package:crypto` is pure Dart with no platform or network
/// dependency, so the domain may use it.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The canonical-form version. Bump only alongside a real format change, and
/// keep hashing old entries under the version they were written with.
const String chainVersion = 'pctll-treatment-v1';

/// The hash that stands in for "nothing before this entry".
const String genesisHash =
    '0000000000000000000000000000000000000000000000000000000000000000';

/// The sha256 hex of [chainVersion] + [prevHash] + the canonical JSON of
/// [content]. [content] must NOT contain the hash fields themselves.
String chainHash(String prevHash, Map<String, Object?> content) {
  final payload = '$chainVersion\n$prevHash\n${_canonicalJson(content)}';
  return sha256.convert(utf8.encode(payload)).toString();
}

/// Where a chain first fails to verify.
class ChainResult {
  const ChainResult.intact() : brokenAt = -1, reason = '';
  const ChainResult.broken(this.brokenAt, this.reason);

  /// The index of the first bad entry, or -1 when the whole chain verifies.
  final int brokenAt;
  final String reason;

  bool get isIntact => brokenAt < 0;
}

/// An entry as the verifier sees it: its stored hashes and a function that
/// rebuilds its content map, so verification lives in one place.
class ChainLink {
  const ChainLink({
    required this.prevHash,
    required this.hash,
    required this.content,
  });

  final String prevHash;
  final String hash;
  final Map<String, Object?> content;
}

/// Re-walks [links] in order and returns the first index whose stored hash or
/// previous-hash link does not match, or an intact result.
ChainResult verifyChain(List<ChainLink> links) {
  var expectedPrev = genesisHash;
  for (var i = 0; i < links.length; i++) {
    final link = links[i];
    if (link.prevHash != expectedPrev) {
      return ChainResult.broken(
        i,
        'entry $i does not follow the entry before it',
      );
    }
    final recomputed = chainHash(link.prevHash, link.content);
    if (recomputed != link.hash) {
      return ChainResult.broken(
        i,
        'entry $i has been changed since it was saved',
      );
    }
    expectedPrev = link.hash;
  }
  return const ChainResult.intact();
}

/// Deterministic JSON: object keys sorted, so the same content always hashes
/// the same regardless of insertion order.
String _canonicalJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    final buf = StringBuffer('{');
    for (var i = 0; i < keys.length; i++) {
      if (i > 0) buf.write(',');
      buf.write(jsonEncode(keys[i]));
      buf.write(':');
      buf.write(_canonicalJson(value[keys[i]]));
    }
    buf.write('}');
    return buf.toString();
  }
  if (value is List) {
    final buf = StringBuffer('[');
    for (var i = 0; i < value.length; i++) {
      if (i > 0) buf.write(',');
      buf.write(_canonicalJson(value[i]));
    }
    buf.write(']');
    return buf.toString();
  }
  return jsonEncode(value);
}
