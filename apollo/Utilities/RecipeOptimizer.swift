import Foundation

// MARK: - Public types

struct OptimizerQuery {
    var targetCalories: Double
    var calorieTolerance: Double = 30
    var minProtein: Double? = nil
    var maxProtein: Double? = nil
    var minFat: Double?     = nil
    var maxFat: Double?     = nil
    var minCarbs: Double?   = nil
    var maxCarbs: Double?   = nil
}

struct OptimizerResult {
    struct ItemResult {
        let name: String
        let unit: String
        let baseAmount: Double
        let optimizedAmount: Double
        let calories: Double
        let protein: Double
        let carbs: Double
        let fat: Double
    }
    let success: Bool
    let failureReason: String?
    let items: [ItemResult]
    let totalCalories: Double
    let totalProtein: Double
    let totalCarbs: Double
    let totalFat: Double

    static func failure(_ msg: String) -> OptimizerResult {
        OptimizerResult(success: false, failureReason: msg,
                        items: [], totalCalories: 0,
                        totalProtein: 0, totalCarbs: 0, totalFat: 0)
    }
}

// Value-type snapshot of a RecipeItem — safe to pass off the SwiftData thread
struct RecipeItemProxy {
    let name: String
    let unit: String
    let baseAmount: Double
    let isAnchor: Bool
    let rangeMinPct: Double
    let rangeMaxPct: Double
    let caloriesPer100: Double
    let proteinPer100: Double
    let carbsPer100: Double
    let fatPer100: Double

    init(from item: RecipeItem) {
        name           = item.displayName
        unit           = item.unit
        baseAmount     = item.amount
        isAnchor       = item.isAnchor
        rangeMinPct    = item.rangeMinPct
        rangeMaxPct    = item.rangeMaxPct
        caloriesPer100 = item.ingredient?.caloriesPer100g ?? 0
        proteinPer100  = item.ingredient?.proteinPer100g  ?? 0
        carbsPer100    = item.ingredient?.carbsPer100g    ?? 0
        fatPer100      = item.ingredient?.fatPer100g      ?? 0
    }
}

// MARK: - Optimizer

/// Maximises protein from a single recipe subject to:
///   • calorie band  (target ± tolerance)
///   • optional per-macro floors / ceilings
///   • per-ingredient amount bounds  (rangeMinPct … rangeMaxPct of base)
///   • anchor-coupling equality: every non-anchor ingredient must scale
///     proportionally with the anchor at the first step
///
/// Solved as a bounded-variable LP with two-phase revised simplex.
/// Pure Swift — no external dependencies.
enum RecipeOptimizer {

    static func optimize(items: [RecipeItemProxy], query: OptimizerQuery) -> OptimizerResult {
        guard !items.isEmpty else { return .failure("Recipe has no ingredients.") }
        guard items.contains(where: { $0.isAnchor }) else {
            return .failure("No anchor ingredient — mark one ingredient with ★.")
        }

        let n = items.count

        // ── bounds ─────────────────────────────────────────────────────────
        var lb = [Double](repeating: 0, count: n)
        var ub = [Double](repeating: 0, count: n)
        for (i, it) in items.enumerated() {
            lb[i] = it.baseAmount * (it.rangeMinPct / 100)
            ub[i] = it.baseAmount * (it.rangeMaxPct / 100)
            if lb[i] > ub[i] { swap(&lb[i], &ub[i]) }
        }

        // ── objective: min –protein  (= max protein) ──────────────────────
        let c = items.map { -$0.proteinPer100 / 100 }

        // ── macro coefficient vectors ──────────────────────────────────────
        let calV  = items.map { $0.caloriesPer100 / 100 }
        let proV  = items.map { $0.proteinPer100  / 100 }
        let fatV  = items.map { $0.fatPer100      / 100 }
        let carbV = items.map { $0.carbsPer100    / 100 }

        // ── inequality constraints A·x ≤ b ─────────────────────────────────
        var Aub = [[Double]](); var bub = [Double]()

        Aub.append(calV);         bub.append(query.targetCalories + query.calorieTolerance)
        Aub.append(calV.neg);     bub.append(-(query.targetCalories - query.calorieTolerance))

        if let v = query.maxFat    { Aub.append(fatV);        bub.append(v)  }
        if let v = query.minFat    { Aub.append(fatV.neg);    bub.append(-v) }
        if let v = query.maxCarbs  { Aub.append(carbV);       bub.append(v)  }
        if let v = query.minCarbs  { Aub.append(carbV.neg);   bub.append(-v) }
        if let v = query.maxProtein { Aub.append(proV);       bub.append(v)  }
        if let v = query.minProtein { Aub.append(proV.neg);   bub.append(-v) }

        // ── anchor-coupling equalities ────────────────────────────────────
        // x[i] / base[i] = x[a] / base[a]
        // → x[i]*base[a] − x[a]*base[i] = 0
        let aIdx  = items.firstIndex(where: { $0.isAnchor })!
        let aBase = items[aIdx].baseAmount
        var Aeq = [[Double]](); var beq = [Double]()
        for (i, it) in items.enumerated() {
            guard !it.isAnchor else { continue }
            var row = [Double](repeating: 0, count: n)
            row[i]    =  aBase
            row[aIdx] = -it.baseAmount
            Aeq.append(row); beq.append(0)
        }

        // Try with coupling first, relax if infeasible
        if let x = solve(c: c, Aub: Aub, bub: bub, Aeq: Aeq, beq: beq, lb: lb, ub: ub) {
            return makeResult(x: x, items: items)
        }
        if let x = solve(c: c, Aub: Aub, bub: bub, Aeq: [], beq: [], lb: lb, ub: ub) {
            return makeResult(x: x, items: items)
        }
        return .failure("No feasible solution. Try widening macro constraints or ingredient ranges.")
    }

    // MARK: - Result builder

    private static func makeResult(x: [Double], items: [RecipeItemProxy]) -> OptimizerResult {
        var results = [OptimizerResult.ItemResult]()
        var tCal = 0.0, tPro = 0.0, tCarb = 0.0, tFat = 0.0
        for (i, it) in items.enumerated() {
            let a = x[i]
            let cal  = a / 100 * it.caloriesPer100
            let pro  = a / 100 * it.proteinPer100
            let carb = a / 100 * it.carbsPer100
            let fat  = a / 100 * it.fatPer100
            tCal += cal; tPro += pro; tCarb += carb; tFat += fat
            results.append(.init(name: it.name, unit: it.unit, baseAmount: it.baseAmount,
                                 optimizedAmount: a, calories: cal,
                                 protein: pro, carbs: carb, fat: fat))
        }
        return OptimizerResult(success: true, failureReason: nil, items: results,
                               totalCalories: tCal, totalProtein: tPro,
                               totalCarbs: tCarb, totalFat: tFat)
    }

    // MARK: - Two-phase bounded-variable LP solver

    private static func solve(
        c: [Double], Aub: [[Double]], bub: [Double],
        Aeq: [[Double]], beq: [Double],
        lb: [Double], ub: [Double]
    ) -> [Double]? {
        let n = c.count
        let mI = Aub.count, mE = Aeq.count, m = mI + mE

        // Shift: y = x − lb  (y ≥ 0)
        var rI = bub, rE = beq
        for j in 0..<n {
            for k in 0..<mI { rI[k] -= Aub[k][j] * lb[j] }
            for k in 0..<mE { rE[k] -= Aeq[k][j] * lb[j] }
        }
        let ubY = zip(ub, lb).map { $0 - $1 }

        // Build full A matrix:  rows = inequalities then equalities
        // Columns: [y_0..y_{n-1}, slack_0..slack_{mI-1}]
        let nS = n + mI
        var A  = [[Double]](repeating: [Double](repeating: 0, count: nS), count: m)
        var b  = [Double](repeating: 0, count: m)
        var cf = [Double](repeating: 0, count: nS)
        var ubF = [Double](repeating: Double.infinity, count: nS)
        for j in 0..<n { cf[j] = c[j]; ubF[j] = ubY[j] }
        for k in 0..<mI {
            for j in 0..<n { A[k][j] = Aub[k][j] }
            A[k][n + k] = 1; b[k] = rI[k]
        }
        for k in 0..<mE {
            for j in 0..<n { A[mI + k][j] = Aeq[k][j] }
            b[mI + k] = rE[k]
        }
        // Flip negative RHS rows
        for i in 0..<m {
            if b[i] < -1e-10 {
                for j in 0..<nS { A[i][j] = -A[i][j] }
                b[i] = -b[i]
            }
        }

        // Phase I — artificials
        let nT = nS + m
        var A1  = A.map { $0 + [Double](repeating: 0, count: m) }
        var c1  = [Double](repeating: 0, count: nT)
        var ub1 = ubF + [Double](repeating: Double.infinity, count: m)
        var x1  = [Double](repeating: 0, count: nT)
        var bas = Array(nS..<nS + m)
        for i in 0..<m { A1[i][nS + i] = 1; c1[nS + i] = 1; x1[nS + i] = b[i] }

        guard simplex(c: &c1, A: &A1, b: b, x: &x1, basis: &bas, ub: ub1) else { return nil }
        let artSum = bas.filter { $0 >= nS }.reduce(0.0) { $0 + x1[$1] }
        guard artSum < 1e-6 else { return nil }

        // Phase II
        var bas2 = bas.map { $0 < nS ? $0 : -1 }
        var used = Set(bas2.filter { $0 >= 0 })
        var col2 = 0
        for i in 0..<m where bas2[i] < 0 {
            while used.contains(col2) { col2 += 1 }
            bas2[i] = col2; used.insert(col2); col2 += 1
        }

        var x2 = [Double](repeating: 0, count: nS)
        for (i, bi) in bas2.enumerated() where bi < nS { x2[bi] = max(0, x1[bi]) }

        guard simplex(c: &cf, A: &A, b: b, x: &x2, basis: &bas2, ub: ubF) else { return nil }

        return (0..<n).map { max(lb[$0], min(ub[$0], x2[$0] + lb[$0])) }
    }

    // MARK: - Revised simplex (bounded variables, Bland's rule)

    @discardableResult
    private static func simplex(
        c: inout [Double], A: inout [[Double]], b: [Double],
        x: inout [Double], basis: inout [Int], ub: [Double]
    ) -> Bool {
        let m = basis.count, nf = c.count
        let eps = 1e-9, maxIter = 4000

        for _ in 0..<maxIter {
            guard let Bi = invertMatrix(cols: basis.map { j in (0..<m).map { A[$0][j] } }) else { return false }

            let xB = (0..<m).map { i in (0..<m).reduce(0.0) { $0 + Bi[i][$1] * b[$1] } }
            let cB = basis.map { c[$0] }
            let w  = (0..<m).map { j in (0..<m).reduce(0.0) { $0 + cB[$1] * Bi[$1][j] } }

            let bSet = Set(basis)
            var enterCol = -1; var minRC = -eps
            for j in 0..<nf {
                guard !bSet.contains(j) else { continue }
                let rc = c[j] - (0..<m).reduce(0.0) { $0 + w[$1] * A[$1][j] }
                let atUB = x[j] >= ub[j] - eps
                if !atUB && rc < minRC { minRC = rc; enterCol = j }
                else if atUB && rc > eps && rc > -minRC { minRC = -rc; enterCol = j }
            }
            if enterCol == -1 { return true }

            let d = (0..<m).map { i in (0..<m).reduce(0.0) { $0 + Bi[i][$1] * A[$1][enterCol] } }
            let fromUB = x[enterCol] >= ub[enterCol] - eps
            let sign: Double = fromUB ? -1 : 1
            var theta = ub[enterCol] < .infinity ? ub[enterCol] - x[enterCol] : .infinity
            var leavePos = -1
            for i in 0..<m {
                let di = sign * d[i]
                if di > eps { let r = xB[i] / di; if r < theta - eps { theta = r; leavePos = i } }
            }
            if leavePos == -1 {
                x[enterCol] = fromUB ? 0 : ub[enterCol]
                for i in 0..<m { x[basis[i]] = xB[i] - theta * sign * d[i] }
            } else {
                x[enterCol] = fromUB ? 0 : (x[enterCol] + sign * theta)
                for i in 0..<m { x[basis[i]] = xB[i] - theta * sign * d[i] }
                x[basis[leavePos]] = 0
                basis[leavePos] = enterCol
            }
        }
        return true
    }

    // MARK: - Gauss-Jordan matrix inverse

    private static func invertMatrix(cols: [[Double]]) -> [[Double]]? {
        let n = cols.count
        guard n > 0 else { return [[]] }
        var A = (0..<n).map { r in (0..<n).map { cols[$0][r] } } // transpose cols→rows
        var I = (0..<n).map { r in (0..<n).map { c in r == c ? 1.0 : 0.0 } }
        for col in 0..<n {
            var mx = abs(A[col][col]); var mr = col
            for r in (col+1)..<n { if abs(A[r][col]) > mx { mx = abs(A[r][col]); mr = r } }
            guard mx > 1e-12 else { return nil }
            A.swapAt(col, mr); I.swapAt(col, mr)
            let piv = A[col][col]
            for j in 0..<n { A[col][j] /= piv; I[col][j] /= piv }
            for r in 0..<n where r != col {
                let f = A[r][col]
                for j in 0..<n { A[r][j] -= f*A[col][j]; I[r][j] -= f*I[col][j] }
            }
        }
        return I
    }
}

private extension Array where Element == Double {
    var neg: [Double] { map { -$0 } }
}
