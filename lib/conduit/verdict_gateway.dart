import 'dart:convert';

import '../almanac/app_dossier.dart';
import '../ledger/verdict_payload.dart';
import 'agent_client.dart';
import 'vault_keeper.dart';

// ============================================================
// VERDICT GATEWAY — talks to the routing backend
// ============================================================
// POSTs the assembled attribution body and interprets the reply.
// On a granted verdict the target URL + expiry are cached so a
// returning launch can fall back to them when the network or the
// backend is unavailable (a stale target beats a blank screen).
// ============================================================

class VerdictGateway {
  VerdictGateway(this._vault);

  final VaultKeeper _vault;

  Future<VerdictPayload> pull(Map<String, dynamic> body) async {
    final endpoint = AppDossier.verdictEndpoint;
    if (endpoint.isEmpty) {
      return VerdictPayload.failure('endpoint missing');
    }

    try {
      final res = await netAgent
          .post(
            Uri.parse(endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(AppDossier.verdictTimeout);

      if (res.statusCode != 200) {
        return VerdictPayload.failure('status ${res.statusCode}');
      }

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final verdict = VerdictPayload.fromMap(decoded);

      if (verdict.granted && verdict.hasTarget) {
        await _vault.writePortalTarget(verdict.target!);
        if (verdict.validUntil != null) {
          await _vault.writePortalExpiry(verdict.validUntil!);
        }
      }
      return verdict;
    } catch (e) {
      return VerdictPayload.failure(e.toString());
    }
  }

  Future<String?> cachedTarget() => _vault.readPortalTarget();
}
