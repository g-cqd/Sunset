; id: circuitBreakerTrips
; claim: formal contract and trap-freedom proof for ExtensionAuthorizationPolicy.circuitBreakerTrips(crashesInWindow:maxCrashes:)
; expect: sat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |crashesInWindow| (_ BitVec 64))
(declare-const |maxCrashes| (_ BitVec 64))

; obligation: circuitBreakerTrips_non_vacuity (preconditions of `ExtensionAuthorizationPolicy.circuitBreakerTrips(crashesInWindow:maxCrashes:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |crashesInWindow| (_ bv0 64)) (bvsge |maxCrashes| (_ bv1 64)) (bvsle |maxCrashes| (_ bv100 64))))
(check-sat)
(pop)

; obligation: circuitBreakerTrips_ensures_1 (postcondition `result >= 0` holds on all exit paths)
(push)
(assert (and (and (bvsge |crashesInWindow| (_ bv0 64)) (bvsge |maxCrashes| (_ bv1 64)) (bvsle |maxCrashes| (_ bv100 64))) (not (bvsge (ite (bvsge |crashesInWindow| |maxCrashes|) (_ bv1 64) (_ bv0 64)) (_ bv0 64)))))
(check-sat)
(pop)

; obligation: circuitBreakerTrips_ensures_2 (postcondition `result <= 1` holds on all exit paths)
(push)
(assert (and (and (bvsge |crashesInWindow| (_ bv0 64)) (bvsge |maxCrashes| (_ bv1 64)) (bvsle |maxCrashes| (_ bv100 64))) (not (bvsle (ite (bvsge |crashesInWindow| |maxCrashes|) (_ bv1 64) (_ bv0 64)) (_ bv1 64)))))
(check-sat)
(pop)

; obligation: circuitBreakerTrips_ensures_3 (postcondition `implies(crashesInWindow >= maxCrashes, result == 1)` holds on all exit paths)
(push)
(assert (and (and (bvsge |crashesInWindow| (_ bv0 64)) (bvsge |maxCrashes| (_ bv1 64)) (bvsle |maxCrashes| (_ bv100 64))) (not (=> (bvsge |crashesInWindow| |maxCrashes|) (= (ite (bvsge |crashesInWindow| |maxCrashes|) (_ bv1 64) (_ bv0 64)) (_ bv1 64))))))
(check-sat)
(pop)

; obligation: circuitBreakerTrips_ensures_4 (postcondition `implies(crashesInWindow < maxCrashes, result == 0)` holds on all exit paths)
(push)
(assert (and (and (bvsge |crashesInWindow| (_ bv0 64)) (bvsge |maxCrashes| (_ bv1 64)) (bvsle |maxCrashes| (_ bv100 64))) (not (=> (bvslt |crashesInWindow| |maxCrashes|) (= (ite (bvsge |crashesInWindow| |maxCrashes|) (_ bv1 64) (_ bv0 64)) (_ bv0 64))))))
(check-sat)
(pop)
