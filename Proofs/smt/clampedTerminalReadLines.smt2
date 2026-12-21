; id: clampedTerminalReadLines
; claim: formal contract and trap-freedom proof for ExtensionAuthorizationPolicy.clampedTerminalReadLines(requested:maxCap:)
; expect: sat unsat unsat unsat unsat unsat
(set-logic QF_BV)
(declare-const |requested| (_ BitVec 64))
(declare-const |maxCap| (_ BitVec 64))

; obligation: clampedTerminalReadLines_non_vacuity (preconditions of `ExtensionAuthorizationPolicy.clampedTerminalReadLines(requested:maxCap:)` are satisfiable (non-vacuous))
(push)
(assert (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))))
(check-sat)
(pop)

; obligation: clampedTerminalReadLines_ensures_1 (postcondition `result >= 1` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (bvslt |requested| (_ bv1 64))) (not (bvsge (_ bv1 64) (_ bv1 64)))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (bvsgt |requested| |maxCap|)) (not (bvsge |maxCap| (_ bv1 64)))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (not (bvsgt |requested| |maxCap|))) (not (bvsge |requested| (_ bv1 64))))))
(check-sat)
(pop)

; obligation: clampedTerminalReadLines_ensures_2 (postcondition `result <= maxCap` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (bvslt |requested| (_ bv1 64))) (not (bvsle (_ bv1 64) |maxCap|))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (bvsgt |requested| |maxCap|)) (not (bvsle |maxCap| |maxCap|))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (not (bvsgt |requested| |maxCap|))) (not (bvsle |requested| |maxCap|)))))
(check-sat)
(pop)

; obligation: clampedTerminalReadLines_ensures_3 (postcondition `implies(requested < 1, result == 1)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (bvslt |requested| (_ bv1 64))) (not (=> (bvslt |requested| (_ bv1 64)) (= (_ bv1 64) (_ bv1 64))))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (bvsgt |requested| |maxCap|)) (not (=> (bvslt |requested| (_ bv1 64)) (= |maxCap| (_ bv1 64))))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (not (bvsgt |requested| |maxCap|))) (not (=> (bvslt |requested| (_ bv1 64)) (= |requested| (_ bv1 64)))))))
(check-sat)
(pop)

; obligation: clampedTerminalReadLines_ensures_4 (postcondition `implies(requested > maxCap, result == maxCap)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (bvslt |requested| (_ bv1 64))) (not (=> (bvsgt |requested| |maxCap|) (= (_ bv1 64) |maxCap|)))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (bvsgt |requested| |maxCap|)) (not (=> (bvsgt |requested| |maxCap|) (= |maxCap| |maxCap|)))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (not (bvsgt |requested| |maxCap|))) (not (=> (bvsgt |requested| |maxCap|) (= |requested| |maxCap|))))))
(check-sat)
(pop)

; obligation: clampedTerminalReadLines_ensures_5 (postcondition `implies(requested >= 1 && requested <= maxCap, result == requested)` holds on all exit paths)
(push)
(assert (or (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (bvslt |requested| (_ bv1 64))) (not (=> (and (bvsge |requested| (_ bv1 64)) (bvsle |requested| |maxCap|)) (= (_ bv1 64) |requested|)))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (bvsgt |requested| |maxCap|)) (not (=> (and (bvsge |requested| (_ bv1 64)) (bvsle |requested| |maxCap|)) (= |maxCap| |requested|)))) (and (and (and (and (bvsge |requested| (bvneg (_ bv1000000 64))) (bvsle |requested| (_ bv1000000 64)) (bvsge |maxCap| (_ bv1 64)) (bvsle |maxCap| (_ bv100000 64))) (not (bvslt |requested| (_ bv1 64)))) (not (bvsgt |requested| |maxCap|))) (not (=> (and (bvsge |requested| (_ bv1 64)) (bvsle |requested| |maxCap|)) (= |requested| |requested|))))))
(check-sat)
(pop)
