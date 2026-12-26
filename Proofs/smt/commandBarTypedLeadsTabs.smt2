; id: commandBarTypedLeadsTabs
; claim: formal contract and trap-freedom proof for CommandBarOrdering.commandBarTypedLeadsTabs(hasNonEmptyQuery:hasTypedAction:hasEngineChip:)
; expect: sat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |hasNonEmptyQuery| (_ BitVec 64))
(declare-const |hasTypedAction| (_ BitVec 64))
(declare-const |hasEngineChip| (_ BitVec 64))

; obligation: commandBarTypedLeadsTabs_non_vacuity (preconditions of `CommandBarOrdering.commandBarTypedLeadsTabs(hasNonEmptyQuery:hasTypedAction:hasEngineChip:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))))
(check-sat)
(pop)

; obligation: commandBarTypedLeadsTabs_ensures_1 (postcondition `implies(hasTypedAction == 0, !result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (not (= |hasTypedAction| (_ bv1 64)))) (not (=> (= |hasTypedAction| (_ bv0 64)) (not false)))) (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (= |hasTypedAction| (_ bv1 64))) (not (=> (= |hasTypedAction| (_ bv0 64)) (not (or (= |hasNonEmptyQuery| (_ bv1 64)) (= |hasEngineChip| (_ bv1 64)))))))))
(check-sat)
(pop)

; obligation: commandBarTypedLeadsTabs_ensures_2 (postcondition `implies(hasNonEmptyQuery == 1 && hasTypedAction == 1, result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (not (= |hasTypedAction| (_ bv1 64)))) (not (=> (and (= |hasNonEmptyQuery| (_ bv1 64)) (= |hasTypedAction| (_ bv1 64))) false))) (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (= |hasTypedAction| (_ bv1 64))) (not (=> (and (= |hasNonEmptyQuery| (_ bv1 64)) (= |hasTypedAction| (_ bv1 64))) (or (= |hasNonEmptyQuery| (_ bv1 64)) (= |hasEngineChip| (_ bv1 64))))))))
(check-sat)
(pop)

; obligation: commandBarTypedLeadsTabs_ensures_3 (postcondition `implies(hasEngineChip == 1 && hasTypedAction == 1, result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (not (= |hasTypedAction| (_ bv1 64)))) (not (=> (and (= |hasEngineChip| (_ bv1 64)) (= |hasTypedAction| (_ bv1 64))) false))) (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (= |hasTypedAction| (_ bv1 64))) (not (=> (and (= |hasEngineChip| (_ bv1 64)) (= |hasTypedAction| (_ bv1 64))) (or (= |hasNonEmptyQuery| (_ bv1 64)) (= |hasEngineChip| (_ bv1 64))))))))
(check-sat)
(pop)

; obligation: commandBarTypedLeadsTabs_ensures_4 (postcondition `implies(hasNonEmptyQuery == 0 && hasEngineChip == 0, !result)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (not (= |hasTypedAction| (_ bv1 64)))) (not (=> (and (= |hasNonEmptyQuery| (_ bv0 64)) (= |hasEngineChip| (_ bv0 64))) (not false)))) (and (and (and (bvsge |hasNonEmptyQuery| (_ bv0 64)) (bvsle |hasNonEmptyQuery| (_ bv1 64)) (bvsge |hasTypedAction| (_ bv0 64)) (bvsle |hasTypedAction| (_ bv1 64)) (bvsge |hasEngineChip| (_ bv0 64)) (bvsle |hasEngineChip| (_ bv1 64))) (= |hasTypedAction| (_ bv1 64))) (not (=> (and (= |hasNonEmptyQuery| (_ bv0 64)) (= |hasEngineChip| (_ bv0 64))) (not (or (= |hasNonEmptyQuery| (_ bv1 64)) (= |hasEngineChip| (_ bv1 64)))))))))
(check-sat)
(pop)
