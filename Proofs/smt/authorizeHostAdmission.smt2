; id: authorizeHostAdmission
; claim: formal contract and trap-freedom proof for ExtensionAuthorizationPolicy.authorizeHostAdmission(mdmForbids:enabled:inFlight:maxInFlight:)
; expect: sat unsat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |mdmForbids| (_ BitVec 64))
(declare-const |enabled| (_ BitVec 64))
(declare-const |inFlight| (_ BitVec 64))
(declare-const |maxInFlight| (_ BitVec 64))

; obligation: authorizeHostAdmission_non_vacuity (preconditions of `ExtensionAuthorizationPolicy.authorizeHostAdmission(mdmForbids:enabled:inFlight:maxInFlight:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |mdmForbids| (_ bv0 64)) (bvsle |mdmForbids| (_ bv1 64)) (bvsge |enabled| (_ bv0 64)) (bvsle |enabled| (_ bv1 64)) (bvsge |inFlight| (_ bv0 64)) (bvsge |maxInFlight| (_ bv1 64)) (bvsle |maxInFlight| (_ bv1024 64))))
(check-sat)
(pop)

; obligation: authorizeHostAdmission_ensures_1 (postcondition `result >= 0` holds on all exit paths)
(push)
(assert (and (and (bvsge |mdmForbids| (_ bv0 64)) (bvsle |mdmForbids| (_ bv1 64)) (bvsge |enabled| (_ bv0 64)) (bvsle |enabled| (_ bv1 64)) (bvsge |inFlight| (_ bv0 64)) (bvsge |maxInFlight| (_ bv1 64)) (bvsle |maxInFlight| (_ bv1024 64))) (not (bvsge (ite (and (and (= |mdmForbids| (_ bv0 64)) (= |enabled| (_ bv1 64))) (bvslt |inFlight| |maxInFlight|)) (_ bv1 64) (_ bv0 64)) (_ bv0 64)))))
(check-sat)
(pop)

; obligation: authorizeHostAdmission_ensures_2 (postcondition `result <= 1` holds on all exit paths)
(push)
(assert (and (and (bvsge |mdmForbids| (_ bv0 64)) (bvsle |mdmForbids| (_ bv1 64)) (bvsge |enabled| (_ bv0 64)) (bvsle |enabled| (_ bv1 64)) (bvsge |inFlight| (_ bv0 64)) (bvsge |maxInFlight| (_ bv1 64)) (bvsle |maxInFlight| (_ bv1024 64))) (not (bvsle (ite (and (and (= |mdmForbids| (_ bv0 64)) (= |enabled| (_ bv1 64))) (bvslt |inFlight| |maxInFlight|)) (_ bv1 64) (_ bv0 64)) (_ bv1 64)))))
(check-sat)
(pop)

; obligation: authorizeHostAdmission_ensures_3 (postcondition `implies(mdmForbids == 1, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |mdmForbids| (_ bv0 64)) (bvsle |mdmForbids| (_ bv1 64)) (bvsge |enabled| (_ bv0 64)) (bvsle |enabled| (_ bv1 64)) (bvsge |inFlight| (_ bv0 64)) (bvsge |maxInFlight| (_ bv1 64)) (bvsle |maxInFlight| (_ bv1024 64))) (not (=> (= |mdmForbids| (_ bv1 64)) (= (ite (and (and (= |mdmForbids| (_ bv0 64)) (= |enabled| (_ bv1 64))) (bvslt |inFlight| |maxInFlight|)) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)

; obligation: authorizeHostAdmission_ensures_4 (postcondition `implies(enabled == 0, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |mdmForbids| (_ bv0 64)) (bvsle |mdmForbids| (_ bv1 64)) (bvsge |enabled| (_ bv0 64)) (bvsle |enabled| (_ bv1 64)) (bvsge |inFlight| (_ bv0 64)) (bvsge |maxInFlight| (_ bv1 64)) (bvsle |maxInFlight| (_ bv1024 64))) (not (=> (= |enabled| (_ bv0 64)) (= (ite (and (and (= |mdmForbids| (_ bv0 64)) (= |enabled| (_ bv1 64))) (bvslt |inFlight| |maxInFlight|)) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)

; obligation: authorizeHostAdmission_ensures_5 (postcondition `implies(inFlight >= maxInFlight, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |mdmForbids| (_ bv0 64)) (bvsle |mdmForbids| (_ bv1 64)) (bvsge |enabled| (_ bv0 64)) (bvsle |enabled| (_ bv1 64)) (bvsge |inFlight| (_ bv0 64)) (bvsge |maxInFlight| (_ bv1 64)) (bvsle |maxInFlight| (_ bv1024 64))) (not (=> (bvsge |inFlight| |maxInFlight|) (= (ite (and (and (= |mdmForbids| (_ bv0 64)) (= |enabled| (_ bv1 64))) (bvslt |inFlight| |maxInFlight|)) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)
