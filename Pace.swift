import Foundation

// All panes share a single low-frequency timer. Fractional tokens carry over
// between callbacks so a delayed frame never changes the requested rate.
struct Playback {
    static let bases = [14, 8, 11, 12, 10, 7, 9, 13, 6, 11, 8, 11]
    var ticks = Array(repeating: 0, count: models.count)
    var rates = bases
    var pulse = 0
    private var fraction = Array(repeating: 0.0, count: models.count)
    private var time = 0.0
    private var remaining = 0.0
    var fixed = 0 {
        didSet { remaining = 0; refresh() }
    }

    private mutating func refresh() {
        for i in rates.indices {
            let phase = Double(i) * 2.39996
            let slow = sin(time * (0.44 + 0.021 * Double(i)) + phase)
            let fast = sin(time * 1.53 + 2.7 * phase)
            let drift = 1 + 0.26 * slow + 0.12 * fast
            rates[i] = fixed > 0 ? fixed : Int((Double(Self.bases[i]) * drift).rounded())
        }
    }

    mutating func advance(_ seconds: Double) {
        var dt = seconds
        while dt > 0 {
            if remaining < 1e-8 {
                refresh()
                remaining = 0.5
                pulse += 1
            }
            let step = min(remaining, dt)
            for i in ticks.indices {
                fraction[i] += step * Double(rates[i])
                let tokens = Int(fraction[i] + 1e-9)
                ticks[i] += tokens
                fraction[i] -= Double(tokens)
            }
            time += step
            remaining -= step
            dt -= step
        }
    }
}
