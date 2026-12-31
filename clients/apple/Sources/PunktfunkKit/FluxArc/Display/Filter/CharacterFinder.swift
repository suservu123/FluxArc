#if os(macOS)
import CoreVideo
import Foundation
import Vision
import os

// MARK: - finderLog
// Finds people in a frame so the filter can focus on them.
private let finderLog = ClientLog(category: "neural")

final class CharacterFinder: @unchecked Sendable {
    struct Sight: Sendable {
        var people: [SIMD4<Float>?] = [nil, nil]
        var found: Bool { people.contains { $0 != nil } }
    }

    static let whole = SIMD4<Float>(0, 0, 1, 1)

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "fluxarc.neural.vision", qos: .utility)
    private var busy = false
    private var misses = [0, 0]
    private var sight = Sight()
    private let bodies: VNDetectHumanRectanglesRequest = {
        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = true
        return request
    }()
    var latest: Sight { lock.withLock { sight } }

    func scan(_ image: CVPixelBuffer) {
        guard lock.withLock({ busy ? false : { busy = true; return true }() }) else { return }
        queue.async { [self] in
            defer { lock.withLock { busy = false } }
            let handler = VNImageRequestHandler(cvPixelBuffer: image, options: [:])
            do { try handler.perform([bodies]) } catch {
                finderLog.error("vision: \(error, privacy: .public)")
                return
            }
            let boxes = (bodies.results ?? []).filter { $0.confidence > 0.4 }.map(\.boundingBox)
            let seen = boxes.sorted { $0.width * $0.height > $1.width * $1.height }.map(Self.region(around:))
            lock.withLock {
                let (people, misses) = Self.follow(sight.people, misses: misses, seen: seen)
                sight = Sight(people: people)
                self.misses = misses
            }
        }
    }

    static func follow(_ old: [SIMD4<Float>?], misses: [Int], seen: [SIMD4<Float>]) -> ([SIMD4<Float>?], [Int]) {
        func gap(_ a: SIMD4<Float>, _ b: SIMD4<Float>) -> Float {
            max(abs(a.x + a.z / 2 - b.x - b.z / 2), abs(a.y + a.w / 2 - b.y - b.w / 2)) / max(a.z, b.z)
        }
        var left = seen, people = old, misses = misses
        for slot in people.indices {
            guard let before = people[slot] else { continue }
            if let near = left.indices.min(by: { gap(before, left[$0]) < gap(before, left[$1]) }), gap(before, left[near]) < 0.6 {
                people[slot] = settle(from: before, to: left.remove(at: near))
                misses[slot] = 0
            } else {
                misses[slot] += 1
                if misses[slot] >= 4 { people[slot] = nil }
            }
        }
        left.removeAll { new in people.contains { $0.map { gap($0, new) < 0.35 } ?? false } }
        for slot in people.indices where people[slot] == nil && !left.isEmpty {
            people[slot] = left.removeFirst()
            misses[slot] = 0
        }
        return (people, misses)
    }

    static func region(around box: CGRect) -> SIMD4<Float> {
        let side = min(max(box.height * 0.75, 0.16), 0.7)
        let x = min(max(box.midX - side / 2, 0), 1 - side)
        let y = min(max(1 - box.maxY - side * 0.12, 0), 1 - side)
        return SIMD4(Float(x), Float(y), Float(side), Float(side))
    }

    static func settle(from old: SIMD4<Float>, to new: SIMD4<Float>) -> SIMD4<Float> {
        let moved = max(abs(old.x + old.z / 2 - new.x - new.z / 2), abs(old.y + old.w / 2 - new.y - new.w / 2))
        let scaled = abs(old.z - new.z) / max(old.z, 0.01)
        guard moved > old.z * 0.08 || scaled > 0.18 else { return old }
        return old + (new - old) * 0.5
    }
}
// End: finderLog
#endif
