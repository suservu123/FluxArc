// MARK: - FluxVersion
// Version line: says whether this is a GitHub download or a local build.
public enum FluxVersion: Equatable, Sendable {
    case local(build: String), release(build: String)

    public init?(_ info: [String: Any]) {
        if info["SUFeedURL"] != nil, let build = info["CFBundleVersion"] as? String {
            self = .release(build: build)
        } else if let build = info["FluxArcBuild"] as? String {
            self = .local(build: build)
        } else {
            return nil
        }
    }

    public func line(version: String) -> String {
        switch self {
        case .local(let build): "FluxArc \(version) · Local \(build)"
        case .release(let build): "FluxArc \(version) · Release \(build)"
        }
    }
}
// End: FluxVersion
