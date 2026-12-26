; id: resolvedSchemeIsLight
; claim: formal contract and trap-freedom proof for ShownConfiguration.resolvedSchemeIsLight(schemeTag:systemIsLight:)
; expect: sat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |schemeTag| (_ BitVec 64))
(declare-const |systemIsLight| (_ BitVec 64))

; obligation: resolvedSchemeIsLight_non_vacuity (preconditions of `ShownConfiguration.resolvedSchemeIsLight(schemeTag:systemIsLight:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))))
(check-sat)
(pop)

; obligation: resolvedSchemeIsLight_ensures_1 (postcondition `implies(schemeTag == 0, !result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (= |schemeTag| (_ bv0 64))) (not (=> (= |schemeTag| (_ bv0 64)) (not false)))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (= |schemeTag| (_ bv1 64))) (not (=> (= |schemeTag| (_ bv0 64)) (not true)))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (not (= |schemeTag| (_ bv1 64)))) (not (=> (= |schemeTag| (_ bv0 64)) (not (= |systemIsLight| (_ bv1 64))))))))
(check-sat)
(pop)

; obligation: resolvedSchemeIsLight_ensures_2 (postcondition `implies(schemeTag == 1, result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (= |schemeTag| (_ bv0 64))) (not (=> (= |schemeTag| (_ bv1 64)) false))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (= |schemeTag| (_ bv1 64))) (not (=> (= |schemeTag| (_ bv1 64)) true))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (not (= |schemeTag| (_ bv1 64)))) (not (=> (= |schemeTag| (_ bv1 64)) (= |systemIsLight| (_ bv1 64)))))))
(check-sat)
(pop)

; obligation: resolvedSchemeIsLight_ensures_3 (postcondition `implies(schemeTag == 2 && systemIsLight == 1, result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (= |schemeTag| (_ bv0 64))) (not (=> (and (= |schemeTag| (_ bv2 64)) (= |systemIsLight| (_ bv1 64))) false))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (= |schemeTag| (_ bv1 64))) (not (=> (and (= |schemeTag| (_ bv2 64)) (= |systemIsLight| (_ bv1 64))) true))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (not (= |schemeTag| (_ bv1 64)))) (not (=> (and (= |schemeTag| (_ bv2 64)) (= |systemIsLight| (_ bv1 64))) (= |systemIsLight| (_ bv1 64)))))))
(check-sat)
(pop)

; obligation: resolvedSchemeIsLight_ensures_4 (postcondition `implies(schemeTag == 2 && systemIsLight == 0, !result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (= |schemeTag| (_ bv0 64))) (not (=> (and (= |schemeTag| (_ bv2 64)) (= |systemIsLight| (_ bv0 64))) (not false)))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (= |schemeTag| (_ bv1 64))) (not (=> (and (= |schemeTag| (_ bv2 64)) (= |systemIsLight| (_ bv0 64))) (not true)))) (and (and (and (and (bvsge |schemeTag| (_ bv0 64)) (bvsle |schemeTag| (_ bv2 64)) (bvsge |systemIsLight| (_ bv0 64)) (bvsle |systemIsLight| (_ bv1 64))) (not (= |schemeTag| (_ bv0 64)))) (not (= |schemeTag| (_ bv1 64)))) (not (=> (and (= |schemeTag| (_ bv2 64)) (= |systemIsLight| (_ bv0 64))) (not (= |systemIsLight| (_ bv1 64))))))))
(check-sat)
(pop)
