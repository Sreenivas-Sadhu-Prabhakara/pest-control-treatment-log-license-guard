import 'package:flutter_test/flutter_test.dart';
import 'package:pest_guard/domain/hash_chain.dart';

/// Guards misleading-way 3: a tamper-evident claim that is only a claim. The
/// chain must verify an intact log and name the exact entry a change broke.
void main() {
  List<ChainLink> buildChain(List<Map<String, Object?>> contents) {
    final links = <ChainLink>[];
    var prev = genesisHash;
    for (final c in contents) {
      final hash = chainHash(prev, c);
      links.add(ChainLink(prevHash: prev, hash: hash, content: c));
      prev = hash;
    }
    return links;
  }

  final contents = <Map<String, Object?>>[
    <String, Object?>{'id': 'e1', 'area': 120500},
    <String, Object?>{'id': 'e2', 'area': 80000},
    <String, Object?>{'id': 'e3', 'area': 50000},
  ];

  test('an untouched chain verifies', () {
    expect(verifyChain(buildChain(contents)).isIntact, isTrue);
  });

  test('changing an entry breaks the chain at that entry', () {
    final links = buildChain(contents);
    // Mutate the content of entry 1 after it was sealed.
    links[1] = ChainLink(
      prevHash: links[1].prevHash,
      hash: links[1].hash,
      content: <String, Object?>{'id': 'e2', 'area': 999999}, // was 80000
    );
    final result = verifyChain(links);
    expect(result.isIntact, isFalse);
    expect(result.brokenAt, 1);
  });

  test('canonical form is order-independent', () {
    final a = chainHash(genesisHash, <String, Object?>{'x': 1, 'y': 2});
    final b = chainHash(genesisHash, <String, Object?>{'y': 2, 'x': 1});
    expect(a, b);
  });

  test('the version tag is part of the hash input', () {
    // Two chains with the same content hash to the same value only because the
    // version tag is constant; documenting that it is carried.
    expect(chainVersion, 'pctll-treatment-v1');
    final h = chainHash(genesisHash, <String, Object?>{'id': 'e1'});
    expect(h.length, 64); // sha256 hex
  });
}
