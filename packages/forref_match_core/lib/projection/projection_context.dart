import 'projection_trust.dart';
import 'score_completeness_proof.dart';
import 'verified_empty_score_evidence.dart';

/// Explicit inputs for a deterministic projection rebuild.
final class ProjectionContext {
  const ProjectionContext({
    required this.evaluatedAuthorityGeneration,
    this.scoreCompletenessProof,
    this.verifiedEmptyScoreEvidence,
    this.trackedFacets = const [
      ProjectionFacet.coverage,
      ProjectionFacet.authority,
      ProjectionFacet.dependencies,
      ProjectionFacet.temporal,
      ProjectionFacet.score,
      ProjectionFacet.disciplinary,
    ],
  });

  /// Active MAIN_REFEREE authority generation boundary for this projection.
  final int evaluatedAuthorityGeneration;

  /// History completeness proof for the standard score derivation.
  final ScoreCompletenessProof? scoreCompletenessProof;

  /// Score-only evidence for a verified current empty history.
  final VerifiedEmptyScoreEvidence? verifiedEmptyScoreEvidence;

  /// Facets the projector evaluates. Others remain absent from the result.
  final List<String> trackedFacets;
}
