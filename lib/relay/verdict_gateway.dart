import 'dart:convert';

import '../env/runtime_config.dart';
import '../kernel/verdict.dart';
import 'agent_client.dart';
import 'vault.dart';

// ------------------------------------------------------------------
// VerdictGateway — posts the attribution payload to the config endpoint
// and interprets the routing reply. A positive verdict's target + expiry
// are persisted so a returning launch can fall back to them when the
// network is flaky.
// ------------------------------------------------------------------

class VerdictGateway {
  VerdictGateway(this._vault);

  final Vault _vault;

  Future<Verdict> resolve(Map<String, dynamic> payload) async {
    final endpoint = RuntimeConfig.verdictEndpoint;
    if (endpoint.isEmpty) {
      return Verdict.failure('no endpoint');
    }

    try {
      final resp = await AgentClient.instance
          .post(
            Uri.parse(endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(RuntimeConfig.verdictTimeout);

      if (resp.statusCode != 200) {
        return Verdict.failure('http ${resp.statusCode}');
      }

      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final verdict = Verdict.fromMap(decoded);

      if (verdict.hasTarget) {
        await _vault.writeTarget(verdict.target!);
        if (verdict.validUntil != null) {
          await _vault.setValidUntil(verdict.validUntil!);
        }
      }
      return verdict;
    } catch (e) {
      return Verdict.failure(e.toString());
    }
  }

  Future<String?> cachedTarget() => _vault.readTarget();
}
