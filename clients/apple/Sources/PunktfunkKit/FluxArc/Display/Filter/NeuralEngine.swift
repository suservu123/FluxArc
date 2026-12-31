#if os(macOS)
import CoreVideo
import Foundation

// MARK: - NeuralNetwork
// C functions of the neural engine library.
public enum NeuralNetwork: String, CaseIterable, Sendable {
    case small = "Small", ht = "HT"

    var fileNames: [String] {
        switch self {
        case .small: ["Small.dlssmodel", "NeuralRendering-Small.dlssmodel"]
        case .ht: ["HT.dlssmodel", "NeuralRendering.dlssmodel"]
        }
    }
}
// End: NeuralNetwork

// MARK: - NeuralModels
// Loads the engine and the model files.
public enum NeuralModels {
    static let parts = ["manifest.json", "weights.safetensors"]

    static var folder: URL {
        if let path = ProcessInfo.processInfo.environment["FLUXARC_NEURAL_DIR"] { return URL(fileURLWithPath: path) }
        return URL.applicationSupportDirectory.appending(path: "FluxArc/Neural")
    }

    static func place(_ network: NeuralNetwork, in folder: URL = folder) -> URL {
        folder.appending(path: "\(network.rawValue).dlssmodel")
    }

    static func isWhole(_ model: URL) -> Bool {
        parts.allSatisfy { FileManager.default.fileExists(atPath: model.appending(path: $0).path) }
    }

    public static var size: Int64 { size(in: folder) }

    static func size(in folder: URL) -> Int64 {
        NeuralNetwork.allCases.flatMap { network in parts.map { place(network, in: folder).appending(path: $0) } }
            .reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    public static func remove() throws { try remove(from: folder) }

    static func remove(from folder: URL) throws {
        for network in NeuralNetwork.allCases {
            let model = place(network, in: folder)
            if FileManager.default.fileExists(atPath: model.path) { try FileManager.default.removeItem(at: model) }
        }
    }

    public static func copy(from source: URL) throws -> Int {
        try copy(from: source, to: folder)
    }

    static func copy(from source: URL, to folder: URL) throws -> Int {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        var copied = 0
        for network in NeuralNetwork.allCases {
            let choices = network.fileNames.map { source.lastPathComponent == $0 ? source : source.appending(path: $0) }
            guard let model = choices.first(where: isWhole) else { continue }
            let target = place(network, in: folder)
            let fresh = folder.appending(path: UUID().uuidString)
            defer { try? files.removeItem(at: fresh) }
            try files.createDirectory(at: fresh, withIntermediateDirectories: true)
            for part in parts {
                try files.copyItem(at: model.appending(path: part).resolvingSymlinksInPath(),
                                   to: fresh.appending(path: part))
            }
            if files.fileExists(atPath: target.path) {
                _ = try files.replaceItemAt(target, withItemAt: fresh)
            } else {
                try files.moveItem(at: fresh, to: target)
            }
            copied += 1
        }
        return copied
    }
}
// End: NeuralModels

// MARK: - NeuralResult
// Output of one network run.
struct NeuralResult: @unchecked Sendable {
    let image: CVPixelBuffer
    let seconds: Double
}
// End: NeuralResult

// MARK: - NeuralEngine
// Runs the network on a region of the picture. Links: NeuralGovernor.swift.
final class NeuralEngine: @unchecked Sendable {
    private typealias Done = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Double) -> Void
    private typealias Create = @convention(c) (UnsafePointer<CChar>, Int32) -> UnsafeMutableRawPointer?
    private typealias Warm = @convention(c) (UnsafeMutableRawPointer, Int32, Int32) -> Void
    private typealias Infer = @convention(c) (
        UnsafeMutableRawPointer, UnsafeMutableRawPointer, UnsafeMutableRawPointer?, Done
    ) -> Void
    private typealias Memory = @convention(c) () -> Int64
    private typealias Destroy = @convention(c) (UnsafeMutableRawPointer) -> Void

    private final class Call {
        let input: CVPixelBuffer
        let owner: NeuralEngine
        let finish: @Sendable (NeuralResult?) -> Void
        init(_ input: CVPixelBuffer, _ owner: NeuralEngine, _ finish: @escaping @Sendable (NeuralResult?) -> Void) {
            self.input = input
            self.owner = owner
            self.finish = finish
        }
    }

    static let operationsPerBuffer: Int32 = 1

    private let handle: UnsafeMutableRawPointer
    private let warmFunction: Warm
    private let inferFunction: Infer
    private let memoryFunction: Memory
    private let destroyFunction: Destroy

    private static var library: URL? {
        let folder = ProcessInfo.processInfo.environment["FLUXARC_NEURAL_DIR"].map { URL(fileURLWithPath: $0) }
            ?? Bundle.main.resourceURL?.appending(path: "Neural")
        return folder.map { $0.appending(path: "libFluxNeural.dylib") }
            .flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
    }

    static func isInstalled(_ network: NeuralNetwork) -> Bool {
        library != nil && NeuralModels.isWhole(NeuralModels.place(network))
    }

    init?(network: NeuralNetwork) {
        guard let library = Self.library, let image = dlopen(library.path, RTLD_NOW | RTLD_LOCAL) else { return nil }
        func symbol<T>(_ name: String, as type: T.Type) -> T? {
            dlsym(image, "flux_neural_" + name).map { unsafeBitCast($0, to: type) }
        }
        guard let create = symbol("create", as: Create.self), let infer = symbol("infer", as: Infer.self),
              let warm = symbol("warm", as: Warm.self),
              let memory = symbol("memory", as: Memory.self), let destroy = symbol("destroy", as: Destroy.self),
              let handle = create(NeuralModels.place(network).path, Self.operationsPerBuffer)
        else { return nil }
        self.handle = handle
        inferFunction = infer
        warmFunction = warm
        memoryFunction = memory
        destroyFunction = destroy
    }

    deinit { destroyFunction(handle) }

    var memoryBytes: Int64 { memoryFunction() }

    func warm(_ plan: NeuralPlan) { warmFunction(handle, Int32(plan.width), Int32(plan.height)) }

    func infer(_ color: CVPixelBuffer, finish: @escaping @Sendable (NeuralResult?) -> Void) {
        let call = Unmanaged.passRetained(Call(color, self, finish)).toOpaque()
        inferFunction(handle, Unmanaged.passUnretained(color).toOpaque(), call) { context, output, seconds in
            let call = Unmanaged<Call>.fromOpaque(context!).takeRetainedValue()
            call.finish(output.map {
                NeuralResult(image: Unmanaged<CVPixelBuffer>.fromOpaque($0).takeRetainedValue(), seconds: seconds)
            })
        }
    }
}
// End: NeuralEngine
#endif
