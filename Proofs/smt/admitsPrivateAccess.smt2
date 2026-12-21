; id: admitsPrivateAccess
; claim: formal contract and trap-freedom proof for ExtensionAuthorizationPolicy.admitsPrivateAccess(allowPrivateScope:requestedPrivate:)
; expect: sat unsat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |allowPrivateScope| (_ BitVec 64))
(declare-const |requestedPrivate| (_ BitVec 64))

; obligation: admitsPrivateAccess_non_vacuity (preconditions of `ExtensionAuthorizationPolicy.admitsPrivateAccess(allowPrivateScope:requestedPrivate:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |allowPrivateScope| (_ bv0 64)) (bvsle |allowPrivateScope| (_ bv1 64)) (bvsge |requestedPrivate| (_ bv0 64)) (bvsle |requestedPrivate| (_ bv1 64))))
(check-sat)
(pop)

; obligation: admitsPrivateAccess_ensures_1 (postcondition `result >= 0` holds on all exit paths)
(push)
(assert (and (and (bvsge |allowPrivateScope| (_ bv0 64)) (bvsle |allowPrivateScope| (_ bv1 64)) (bvsge |requestedPrivate| (_ bv0 64)) (bvsle |requestedPrivate| (_ bv1 64))) (not (bvsge (ite (and (= |allowPrivateScope| (_ bv1 64)) (= |requestedPrivate| (_ bv1 64))) (_ bv1 64) (_ bv0 64)) (_ bv0 64)))))
(check-sat)
(pop)

; obligation: admitsPrivateAccess_ensures_2 (postcondition `result <= 1` holds on all exit paths)
(push)
(assert (and (and (bvsge |allowPrivateScope| (_ bv0 64)) (bvsle |allowPrivateScope| (_ bv1 64)) (bvsge |requestedPrivate| (_ bv0 64)) (bvsle |requestedPrivate| (_ bv1 64))) (not (bvsle (ite (and (= |allowPrivateScope| (_ bv1 64)) (= |requestedPrivate| (_ bv1 64))) (_ bv1 64) (_ bv0 64)) (_ bv1 64)))))
(check-sat)
(pop)

; obligation: admitsPrivateAccess_ensures_3 (postcondition `implies(allowPrivateScope == 0, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |allowPrivateScope| (_ bv0 64)) (bvsle |allowPrivateScope| (_ bv1 64)) (bvsge |requestedPrivate| (_ bv0 64)) (bvsle |requestedPrivate| (_ bv1 64))) (not (=> (= |allowPrivateScope| (_ bv0 64)) (= (ite (and (= |allowPrivateScope| (_ bv1 64)) (= |requestedPrivate| (_ bv1 64))) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)

; obligation: admitsPrivateAccess_ensures_4 (postcondition `implies(requestedPrivate == 0, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |allowPrivateScope| (_ bv0 64)) (bvsle |allowPrivateScope| (_ bv1 64)) (bvsge |requestedPrivate| (_ bv0 64)) (bvsle |requestedPrivate| (_ bv1 64))) (not (=> (= |requestedPrivate| (_ bv0 64)) (= (ite (and (= |allowPrivateScope| (_ bv1 64)) (= |requestedPrivate| (_ bv1 64))) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)

; obligation: admitsPrivateAccess_ensures_5 (postcondition `implies(result == 1, allowPrivateScope == 1 && requestedPrivate == 1)` holds on all exit paths)
(push)
(assert (and (and (bvsge |allowPrivateScope| (_ bv0 64)) (bvsle |allowPrivateScope| (_ bv1 64)) (bvsge |requestedPrivate| (_ bv0 64)) (bvsle |requestedPrivate| (_ bv1 64))) (not (=> (= (ite (and (= |allowPrivateScope| (_ bv1 64)) (= |requestedPrivate| (_ bv1 64))) (_ bv1 64) (_ bv0 64)) (_ bv1 64)) (and (= |allowPrivateScope| (_ bv1 64)) (= |requestedPrivate| (_ bv1 64)))))))
(check-sat)
(pop)
