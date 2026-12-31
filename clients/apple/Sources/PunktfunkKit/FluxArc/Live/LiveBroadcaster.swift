#if os(macOS)
import AudioToolbox
import CoreImage
import CoreMedia
import Foundation
import VideoToolbox

// MARK: - LiveSource
// Broadcast to YouTube, Twitch and others.
final class LiveSource: @unchecked Sendable { var id: ObjectIdentifier? }
// End: LiveSource

// MARK: - LiveBroadcaster
// The broadcaster. Links: RTMPPublisher.swift, CameraCapture.swift, LiveMic.swift, RTMPWire.swift.
public final class LiveBroadcaster: @unchecked Sendable {
    // MARK: - Settings
    // Destination, layout and state types. Links: RTMPPublisher.swift, CameraCapture.swift, LiveMic.swift.
    public struct Destination: Sendable {
        public var name: String
        public var server: String
        public var key: String
        public init(name: String, server: String, key: String) {
            self.name = name; self.server = server; self.key = key
        }
    }

    public struct Settings: Sendable {
        public var destinations: [Destination]
        public var height: Int
        public var fps: Int
        public var videoKbps: Int
        public var canvas: Canvas
        public var hevc: Bool
        public init(
            destinations: [Destination], height: Int = 1080, fps: Int = 60, videoKbps: Int = 6000,
            portrait: Bool = false, hevc: Bool = false, canvas: Canvas? = nil
        ) {
            self.destinations = destinations; self.height = height
            self.fps = fps; self.videoKbps = videoKbps
            self.canvas = canvas ?? Canvas(height: height, portrait: portrait); self.hevc = hevc
        }
    }

    public struct Canvas: Equatable, Sendable {
        public var width: Int
        public var height: Int
        public init(height: Int = 1080, portrait: Bool = false) {
            width = portrait ? height : height * 16 / 9
            self.height = portrait ? height * 16 / 9 : height
        }

        public init(width: Int, height: Int) {
            func side(_ v: Int) -> Int { min(max(v, 160), 3840) / 2 * 2 }
            self.width = side(width)
            self.height = side(height)
        }

        public init(ratio: (Int, Int), shortSide: Int) {
            let (w, h) = (max(ratio.0, 1), max(ratio.1, 1))
            if w >= h { self.init(width: shortSide * w / h, height: shortSide) }
            else { self.init(width: shortSide, height: shortSide * h / w) }
        }
    }

    public struct Placement: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var width: Double
        public init(x: Double = 0.72, y: Double = 0.7, width: Double = 0.25) {
            self.x = x; self.y = y; self.width = width
        }

        public static func fit(aspect: Double, canvas: Canvas) -> Placement {
            let w = min(Double(canvas.width), Double(canvas.height) * aspect)
            let h = w / aspect
            return Placement(
                x: (Double(canvas.width) - w) / 2 / Double(canvas.width),
                y: (Double(canvas.height) - h) / 2 / Double(canvas.height),
                width: w / Double(canvas.width))
        }

        public func rect(canvas: Canvas, aspect: Double) -> CGRect {
            let shape = max(aspect, 0.1)
            let w = min(min(max(width, 0.1), 1) * Double(canvas.width), Double(canvas.height) * shape)
            let h = w / shape
            let left = min(max(x * Double(canvas.width), 0), Double(canvas.width) - w)
            let top = min(max(y * Double(canvas.height), 0), Double(canvas.height) - h)
            return CGRect(x: left, y: Double(canvas.height) - top - h, width: w, height: h)
        }
    }

    public enum State: Equatable, Sendable { case off, connecting, live, failed(String) }

    public static let shared = LiveBroadcaster()

    public var onDestination: (@Sendable (String, String?) -> Void)? {
        get { lock.withLock { destinationHandler } }
        set { lock.withLock { destinationHandler = newValue } }
    }
    private var destinationHandler: (@Sendable (String, String?) -> Void)?

    private final class Output {
        let name: String
        let publisher: RTMPPublisher
        var live = false
        var synced = false
        init(_ name: String, _ publisher: RTMPPublisher) { self.name = name; self.publisher = publisher }
    }

    public var onState: (@Sendable (State) -> Void)? {
        get { lock.withLock { stateHandler } }
        set { lock.withLock { stateHandler = newValue } }
    }
    private var stateHandler: (@Sendable (State) -> Void)?

    public var onPreview: (@Sendable (CVPixelBuffer?, Bool) -> Void)? {
        get { lock.withLock { previewHandler } }
        set { lock.withLock { previewHandler = newValue } }
    }
    private var previewHandler: (@Sendable (CVPixelBuffer?, Bool) -> Void)?

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "fluxarc.live", qos: .userInitiated)
    private var source: ObjectIdentifier?
    private var attached: [ObjectIdentifier] = []
    private var previewCanvas: Canvas?
    private var previewHidden = false
    private var lastPreview = 0.0
    private static let previewRate = 15
    private static let previewShortSide = 540
    private var game: CVPixelBuffer?
    private var cameraFrame: CVPixelBuffer?
    private var cameraLayout = Placement()
    private var cameraWanted = false
    private var cameraMirrored = true
    private var outputCanvas: Canvas?
    private var outputFPS = 60
    private var outputHandler: (@Sendable (CVPixelBuffer?) -> Void)?
    private var gameLayout: Placement?
    private var watched = false
    private var dirty = false

    private var outputs: [Output] = []
    private var videoConfig: Data?
    private var keyframeWanted = false
    private var session: VTCompressionSession?
    private var transfer: VTPixelTransferSession?
    private var pool: CVPixelBufferPool?
    private var poolSize: Canvas?
    private var settings: Settings?
    private var started = 0.0
    private var lastSent = 0.0
    private var clock: DispatchSourceTimer?
    private var clockRate = 0
    private lazy var painter = CIContext(options: [.cacheIntermediates: false])
    private var camera: CameraCapture?
    private var cameraDevice: String?
    private var cameraOn = false
    private var audio: AACEncoder?
    private var audioTime = 0.0
    #if os(macOS)
    private var mic: LiveMic?
    #endif
    private var micWanted = false
    private var micClean = true
    private var micMuted = false
    private var micVolume: Float = 1
    private var gameVolume: Float = 1
    private var voice: [Float] = []
    private var levels: (@Sendable (Float, Float) -> Void)?
    private var micPeak: Float = 0
    private var gamePeak: Float = 0
    private var metered = 0.0
    public private(set) var droppedFrames = 0

    private static func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }
    // End: Settings

    // MARK: - Control
    // Start, preview, output and camera setup. Links: RTMPPublisher.swift, PunktfunkConnection.swift.
    public func isBroadcasting(_ connection: PunktfunkConnection) -> Bool {
        lock.withLock { source == ObjectIdentifier(connection) }
    }

    public func start(_ settings: Settings, from connection: PunktfunkConnection) {
        start(settings, source: ObjectIdentifier(connection))
    }

    @discardableResult
    public func startFromActive(_ settings: Settings) -> Bool {
        guard let source = lock.withLock({ attached.last }) else { return false }
        start(settings, source: source)
        return true
    }

    func attach(_ source: ObjectIdentifier) {
        lock.withLock { attached.append(source) }
    }

    func detach(_ source: ObjectIdentifier) {
        lock.withLock {
            if let i = attached.lastIndex(of: source) { attached.remove(at: i) }
            if !attached.contains(source) { game = nil; dirty = true }
        }
    }

    public func setPreview(_ canvas: Canvas?) {
        lock.withLock { previewCanvas = canvas; dirty = true }
        queue.async { [self] in
            if canvas == nil { previewHandler(nil) }
            retime()
        }
    }

    public var aspects: (game: Double, camera: Double) {
        lock.withLock {
            func shape(_ b: CVPixelBuffer?) -> Double {
                b.map { Double(CVPixelBufferGetWidth($0)) / Double(CVPixelBufferGetHeight($0)) } ?? 16.0 / 9
            }
            return (shape(game), shape(cameraFrame))
        }
    }

    public func setGame(_ placement: Placement?) {
        lock.withLock { gameLayout = placement; dirty = true }
    }

    public func setPreviewHidden(_ hidden: Bool) {
        lock.withLock { previewHidden = hidden; dirty = true }
        queue.async { [self] in retime() }
    }

    public func setOutput(_ canvas: Canvas?, fps: Int = 60, handler: (@Sendable (CVPixelBuffer?) -> Void)?) {
        lock.withLock {
            outputCanvas = canvas; outputFPS = max(fps, 1); outputHandler = handler; dirty = true
        }
        queue.async { [self] in retime() }
    }

    public func setCamera(on: Bool, device: String?, layout: Placement, mirrored: Bool = true) {
        lock.withLock {
            cameraLayout = layout
            cameraWanted = on
            cameraMirrored = mirrored
            if !on { cameraFrame = nil }
            dirty = true
        }
        queue.async { [self] in
            if cameraDevice != device { camera?.stop(); camera = nil }
            cameraOn = on
            cameraDevice = device
            retime()
        }
    }

    private func previewHandler(_ image: CVPixelBuffer?, game: Bool = false) {
        let handler = onPreview
        nonisolated(unsafe) let image = image
        DispatchQueue.main.async { handler?(image, game) }
    }

    func start(_ settings: Settings, source: ObjectIdentifier) {
        stop()
        let targets = settings.destinations.compactMap { place in
            place.key.isEmpty ? nil : RTMPPublisher.Target(place.server).map { (place, $0) }
        }
        guard !targets.isEmpty else {
            report(.failed("Turn on a platform and give it a server and a stream key."))
            return
        }
        report(.connecting)
        lock.withLock { self.source = source; dirty = true }
        queue.async { [self] in
            self.settings = settings
            droppedFrames = 0
            for (place, target) in targets {
                let output = Output(place.name, RTMPPublisher(target: target, key: place.key))
                output.publisher.onState = { [weak self, weak output] error in
                    guard let self else { return }
                    nonisolated(unsafe) let output = output
                    self.queue.async {
                        guard let output, self.outputs.contains(where: { $0 === output }) else { return }
                        if let error {
                            self.drop(output, why: error.localizedDescription)
                        } else {
                            output.live = true
                            self.keyframeWanted = true
                            self.note(output.name, nil)
                            if self.session == nil { self.goLive() }
                        }
                    }
                }
                outputs.append(output)
                output.publisher.start()
            }
        }
    }

    private func drop(_ output: Output, why: String) {
        output.publisher.stop()
        outputs.removeAll { $0 === output }
        note(output.name, why)
        if outputs.isEmpty {
            stop()
            report(.failed("\(output.name): \(why)"))
        }
    }

    private func note(_ name: String, _ problem: String?) {
        let handler = onDestination
        DispatchQueue.main.async { handler?(name, problem) }
    }
    // End: Control

    // MARK: - Audio
    // Microphone levels and mixing. Links: PunktfunkConnection.swift.
    public func setMic(on: Bool, clean: Bool, volume: Float, game: Float) {
        queue.async { [self] in
            #if os(macOS)
            if clean != micClean { mic?.stop(); mic = nil }
            #endif
            (micWanted, micClean, micVolume, gameVolume) = (on, clean, volume, game)
            retime()
        }
    }

    public func watchLevels(_ handler: (@Sendable (Float, Float) -> Void)?) {
        queue.async { [self] in
            levels = handler
            lock.withLock { watched = handler != nil }
            retime()
        }
    }

    private func meter() {
        guard let levels, Self.now() - metered >= 0.05 else { return }
        metered = Self.now()
        levels(micMuted ? 0 : min(1, micPeak), min(1, gamePeak))
        (micPeak, gamePeak) = (0, 0)
    }

    public func muteMic(_ muted: Bool) {
        queue.async { [self] in micMuted = muted }
    }

    static func mix(_ stereo: inout [Float], voice: inout [Float], game: Float, mic: Float) {
        let frames = min(stereo.count / 2, voice.count)
        for i in stereo.indices {
            let said = i / 2 < frames ? voice[i / 2] * mic : 0
            stereo[i] = max(-1, min(1, stereo[i] * game + said))
        }
        voice.removeFirst(frames)
    }

    public func stop() {
        lock.withLock { source = nil }
        queue.async { [self] in
            outputs.forEach { $0.publisher.stop() }
            outputs = []
            videoConfig = nil
            if let session { VTCompressionSessionInvalidate(session) }
            session = nil
            settings = nil
            audio = nil
            started = 0
            retime()
        }
        report(.off)
    }

    public func stop(if connection: PunktfunkConnection) {
        if isBroadcasting(connection) { stop() }
    }

    private func report(_ state: State) {
        let handler = onState
        DispatchQueue.main.async { handler?(state) }
    }
    // End: Audio

    // MARK: - Video
    // Takes stream and camera frames and composes the picture. Links: CameraCapture.swift, LiveMic.swift.
    func video(_ image: CVPixelBuffer, from source: ObjectIdentifier) {
        nonisolated(unsafe) let image = image
        lock.withLock {
            guard (self.source ?? attached.last ?? source) == source else { return }
            game = image
            dirty = true
        }
    }

    func cameraImage(_ image: CVPixelBuffer) {
        nonisolated(unsafe) let image = image
        lock.withLock {
            guard cameraWanted else { return }
            cameraFrame = image
            dirty = true
        }
    }

    private func retime() {
        let (preview, output) = lock.withLock {
            (previewCanvas != nil && !previewHidden, outputCanvas != nil ? outputFPS : 0)
        }
        let rate = session != nil ? max(settings?.fps ?? 30, 1)
            : output > 0 ? output : preview ? Self.previewRate : 0
        #if os(macOS)
        if micWanted, session != nil || levels != nil {
            if mic == nil {
                mic = LiveMic(clean: micClean) { [weak self] samples in
                    self?.queue.async {
                        guard let self else { return }
                        self.voice += samples
                        for sample in samples { self.micPeak = max(self.micPeak, abs(sample) * self.micVolume) }
                        self.meter()
                        if self.voice.count > 9600 { self.voice.removeFirst(self.voice.count - 9600) }
                    }
                }
            }
        } else {
            mic?.stop()
            mic = nil
            voice = []
        }
        #endif
        if cameraOn, rate > 0 {
            if camera == nil {
                camera = CameraCapture(deviceID: cameraDevice) { [weak self] in self?.cameraImage($0) }
            }
        } else {
            camera?.stop()
            camera = nil
            lock.withLock { cameraFrame = nil; dirty = true }
        }
        guard rate != clockRate else { return }
        clockRate = rate
        clock?.cancel()
        clock = nil
        guard rate > 0 else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 1 / Double(rate), leeway: .milliseconds(1))
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        clock = timer
    }

    private func tick() {
        let (game, face, layout, moved, canvas, changed, out, mirrored) = lock.withLock {
            defer { dirty = false }
            return (self.game, cameraFrame, cameraLayout, gameLayout, previewHidden ? nil : previewCanvas,
                    dirty, (outputCanvas, outputHandler), cameraMirrored)
        }
        let (output, show) = out
        let preview = canvas != nil
        guard changed || Self.now() - lastSent > 0.4 else { return }
        lastSent = Self.now()
        let small = canvas.map { Canvas(ratio: ($0.width, $0.height), shortSide: Self.previewShortSide) }
        guard game != nil || face != nil, let size = session != nil ? settings?.canvas : output ?? small,
              let image = compose(game, face, layout, moved, size, mirrored: mirrored)
        else {
            if preview { previewHandler(nil) }
            deliver(nil, to: show)
            return
        }
        deliver(image, to: show)
        if preview, Self.now() - lastPreview > 1 / Double(Self.previewRate) - 0.008 {
            lastPreview = Self.now()
            previewHandler(image, game: game != nil)
        }
        if session != nil { compress(image) }
    }

    private func deliver(_ image: CVPixelBuffer?, to handler: (@Sendable (CVPixelBuffer?) -> Void)?) {
        guard let handler else { return }
        nonisolated(unsafe) let image = image
        DispatchQueue.main.async { handler(image) }
    }

    private func buffer() -> CVPixelBuffer? {
        guard let pool else { return nil }
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        return made
    }

    private func compose(
        _ game: CVPixelBuffer?, _ face: CVPixelBuffer?, _ layout: Placement, _ moved: Placement?, _ size: Canvas,
        mirrored: Bool
    ) -> CVPixelBuffer? {
        if face == nil, moved == nil, let game, Self.ready(game, for: size) { return game }
        if poolSize != size || pool == nil {
            poolSize = size
            CVPixelBufferPoolCreate(nil, nil, [
                kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                kCVPixelBufferWidthKey: size.width, kCVPixelBufferHeightKey: size.height,
                kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary,
            ] as CFDictionary, &pool)
        }
        if transfer == nil {
            VTPixelTransferSessionCreate(allocator: nil, pixelTransferSessionOut: &transfer)
            if let transfer {
                for (key, value) in [
                    (kVTPixelTransferPropertyKey_ScalingMode, kVTScalingMode_Letterbox as CFTypeRef),
                    (kVTPixelTransferPropertyKey_DestinationColorPrimaries, kCVImageBufferColorPrimaries_ITU_R_709_2),
                    (kVTPixelTransferPropertyKey_DestinationTransferFunction, kCVImageBufferTransferFunction_ITU_R_709_2),
                    (kVTPixelTransferPropertyKey_DestinationYCbCrMatrix, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
                ] {
                    VTSessionSetProperty(transfer, key: key, value: value)
                }
            }
        }
        guard let transfer else { return nil }
        let whole = CGRect(x: 0, y: 0, width: size.width, height: size.height)
        var picture = CIImage(color: .black).cropped(to: whole)
        var moved = moved
        if let game {
            guard let scaled = buffer(),
                  VTPixelTransferSessionTransferImage(transfer, from: game, to: scaled) == noErr
            else { return nil }
            if face == nil, moved == nil { return scaled }
            picture = CIImage(cvPixelBuffer: scaled)
        } else {
            moved = nil
        }
        guard let out = buffer() else { return nil }
        if let moved, let game {
            let aspect = Double(CVPixelBufferGetWidth(game)) / Double(CVPixelBufferGetHeight(game))
            picture = Self.place(
                picture.cropped(to: Placement.fit(aspect: aspect, canvas: size).rect(canvas: size, aspect: aspect)),
                in: moved.rect(canvas: size, aspect: aspect)
            ).composited(over: CIImage(color: .black).cropped(to: whole))
        }
        if let face {
            let shot = CIImage(cvPixelBuffer: face)
            picture = Self.place(
                mirrored ? Self.mirror(shot) : shot,
                in: layout.rect(canvas: size, aspect: shot.extent.width / shot.extent.height)
            ).composited(over: picture)
        }
        CVBufferSetAttachment(out, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate)
        CVBufferSetAttachment(out, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2, .shouldPropagate)
        CVBufferSetAttachment(out, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate)
        painter.render(picture, to: out)
        return out
    }

    static func ready(_ image: CVPixelBuffer, for size: Canvas) -> Bool {
        let transfer = CVBufferCopyAttachment(image, kCVImageBufferTransferFunctionKey, nil) as? String
        return CVPixelBufferGetWidth(image) == size.width && CVPixelBufferGetHeight(image) == size.height
            && CVPixelBufferGetPixelFormatType(image) == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            && transfer != kCVImageBufferTransferFunction_SMPTE_ST_2084_PQ as String
            && transfer != kCVImageBufferTransferFunction_ITU_R_2100_HLG as String
    }

    static func mirror(_ image: CIImage) -> CIImage {
        image.transformed(by: CGAffineTransform(a: -1, b: 0, c: 0, d: 1,
                                                tx: image.extent.minX + image.extent.maxX, ty: 0))
    }

    private static func place(_ image: CIImage, in rect: CGRect) -> CIImage {
        let from = image.extent
        return image.transformed(by: CGAffineTransform(translationX: -from.minX, y: -from.minY)
            .concatenating(CGAffineTransform(scaleX: rect.width / from.width, y: rect.height / from.height))
            .concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY)))
    }
    // End: Video

    // MARK: - Sending
    // Encodes and publishes over RTMP. Links: RTMPPublisher.swift, RTMPWire.swift.
    private func goLive() {
        guard let settings else { return }
        started = Self.now()
        audioTime = 0
        let width = settings.canvas.width, height = settings.canvas.height
        var created: VTCompressionSession?
        VTCompressionSessionCreate(
            allocator: nil, width: Int32(width), height: Int32(height), codecType: settings.hevc ? kCMVideoCodecType_HEVC : kCMVideoCodecType_H264,
            encoderSpecification: nil, imageBufferAttributes: nil, compressedDataAllocator: nil,
            outputCallback: nil, refcon: nil, compressionSessionOut: &created)
        guard let created else {
            stop()
            return report(.failed("The video encoder did not start."))
        }
        let bits = settings.videoKbps * 1000
        for (key, value) in [
            (kVTCompressionPropertyKey_RealTime, true as CFTypeRef),
            (kVTCompressionPropertyKey_AllowFrameReordering, false as CFTypeRef),
            (kVTCompressionPropertyKey_ProfileLevel,
             settings.hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel),
            (kVTCompressionPropertyKey_AverageBitRate, bits as CFTypeRef),
            (kVTCompressionPropertyKey_DataRateLimits, [bits / 8 * 12 / 10, 1] as CFArray),
            (kVTCompressionPropertyKey_ExpectedFrameRate, settings.fps as CFTypeRef),
            (kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, 2 as CFTypeRef),
            (kVTCompressionPropertyKey_ColorPrimaries, kCVImageBufferColorPrimaries_ITU_R_709_2),
            (kVTCompressionPropertyKey_TransferFunction, kCVImageBufferTransferFunction_ITU_R_709_2),
            (kVTCompressionPropertyKey_YCbCrMatrix, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
        ] {
            VTSessionSetProperty(created, key: key, value: value)
        }
        session = created
        audio = AACEncoder()
        retime()
        report(.live)
    }

    private func compress(_ image: CVPixelBuffer) {
        guard let session else { return }
        let millis = CMTime(value: Int64((Self.now() - started) * 1000), timescale: 1000)
        let properties = keyframeWanted
            ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
        keyframeWanted = false
        VTCompressionSessionEncodeFrame(
            session, imageBuffer: image, presentationTimeStamp: millis, duration: .invalid,
            frameProperties: properties, infoFlagsOut: nil
        ) { [weak self] status, _, sample in
            guard status == noErr, let sample, let self else { return }
            nonisolated(unsafe) let encoded = sample
            self.queue.async { self.publish(encoded) }
        }
    }

    private func publish(_ sample: CMSampleBuffer) {
        guard let settings, let block = sample.dataBuffer else { return }
        let hevc = settings.hevc
        let time = UInt32(truncatingIfNeeded: Int64((sample.presentationTimeStamp.seconds * 1000).rounded()))
        let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false)
            as? [[CFString: Any]]
        let key = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool != true
        if videoConfig == nil, key, let format = sample.formatDescription,
           let atoms = CMFormatDescriptionGetExtension(
               format, extensionKey: kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms)
               as? [String: Any] {
            videoConfig = atoms[hevc ? "hvcC" : "avcC"] as? Data
        }
        var data = Data(count: CMBlockBufferGetDataLength(block))
        let length = data.count
        let copied = data.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: $0.baseAddress!)
        }
        guard copied == noErr, let videoConfig else { return }
        let tag = Self.videoTag(hevc: hevc, key: key, header: false, data)
        for output in outputs where output.live {
            if output.publisher.backlog > 2_000_000 {
                output.synced = false
                droppedFrames += 1
                continue
            }
            if !output.synced {
                guard key else { continue }
                introduce(output.publisher, at: time, video: videoConfig)
                output.synced = true
            }
            output.publisher.send(type: 9, timestamp: time, payload: tag)
        }
    }

    private func introduce(_ publisher: RTMPPublisher, at time: UInt32, video: Data) {
        guard let settings else { return }
        publisher.send(type: 18, timestamp: time, payload: AMF.encode([
            .string("@setDataFrame"), .string("onMetaData"), .object([
                ("width", .number(Double(settings.canvas.width))),
                ("height", .number(Double(settings.canvas.height))),
                ("framerate", .number(Double(settings.fps))),
                ("videocodecid", .number(settings.hevc ? Double(0x6876_6331) : 7)),
                ("videodatarate", .number(Double(settings.videoKbps))), ("audiocodecid", .number(10)),
                ("audiosamplerate", .number(48_000)), ("stereo", .bool(true)),
            ]),
        ]))
        publisher.send(type: 8, timestamp: time, payload: Data([0xAF, 0x00, 0x11, 0x90]))
        publisher.send(
            type: 9, timestamp: time,
            payload: Self.videoTag(hevc: settings.hevc, key: true, header: true, video))
    }

    static func videoTag(hevc: Bool, key: Bool, header: Bool, _ body: Data) -> Data {
        let frame: UInt8 = key ? 1 : 2
        let head: [UInt8] = hevc
            ? [0x80 | frame << 4 | (header ? 0 : 3)] + Array("hvc1".utf8)
            : [frame << 4 | 7, header ? 0 : 1, 0, 0, 0]
        return Data(head) + body
    }

    func audio(_ samples: UnsafeBufferPointer<Float>, channels: Int, rate: Int, from source: ObjectIdentifier) {
        let wanted = lock.withLock { self.source == source || (watched && self.source == nil && attached.last == source) }
        guard wanted, channels >= 2 else { return }
        var stereo = [Float]()
        stereo.reserveCapacity(samples.count / channels * 2)
        var i = 0
        while i + channels <= samples.count {
            let centre = channels > 2 ? samples[i + 2] * 0.707 : 0
            stereo.append(samples[i] + centre)
            stereo.append(samples[i + 1] + centre)
            i += channels
        }
        queue.async { [self, stereo] in
            if levels != nil {
                for sample in stereo { gamePeak = max(gamePeak, abs(sample) * gameVolume) }
                meter()
            }
            guard started > 0, let audio else { return }
            let elapsed = Self.now() - started
            if elapsed - audioTime > 0.2 { audioTime = elapsed }
            var stereo = stereo
            if micMuted { voice.removeAll() }
            Self.mix(&stereo, voice: &voice, game: gameVolume, mic: micVolume)
            for packet in audio.encode(stereo, rate: rate) {
                let tag = Data([0xAF, 0x01]) + packet
                for output in outputs where output.synced {
                    output.publisher.send(type: 8, timestamp: UInt32(audioTime * 1000), payload: tag)
                }
                audioTime += 1024.0 / 48_000
            }
        }
    }
    // End: Sending
}
// End: LiveBroadcaster

// MARK: - AACEncoder
// Encodes audio to AAC.
final class AACEncoder {
    private var converter: AudioConverterRef?
    private var rate = 0
    private var pending: [Float] = []

    deinit { if let converter { AudioConverterDispose(converter) } }

    private func open(rate: Int) {
        if let converter { AudioConverterDispose(converter) }
        converter = nil
        self.rate = rate
        pending = []
        var input = AudioStreamBasicDescription(
            mSampleRate: Double(rate), mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked, mBytesPerPacket: 8,
            mFramesPerPacket: 1, mBytesPerFrame: 8, mChannelsPerFrame: 2, mBitsPerChannel: 32, mReserved: 0)
        var output = AudioStreamBasicDescription(
            mSampleRate: 48_000, mFormatID: kAudioFormatMPEG4AAC, mFormatFlags: 0, mBytesPerPacket: 0,
            mFramesPerPacket: 1024, mBytesPerFrame: 0, mChannelsPerFrame: 2, mBitsPerChannel: 0, mReserved: 0)
        guard AudioConverterNew(&input, &output, &converter) == noErr, let converter else { return }
        var bitrate: UInt32 = 160_000
        AudioConverterSetProperty(converter, kAudioConverterEncodeBitRate, 4, &bitrate)
    }

    private final class Feed {
        var samples: UnsafeMutableBufferPointer<Float>
        var used = false
        init(_ samples: UnsafeMutableBufferPointer<Float>) { self.samples = samples }
    }

    func encode(_ stereo: [Float], rate: Int) -> [Data] {
        if rate != self.rate || converter == nil { open(rate: rate) }
        guard let converter else { return [] }
        pending += stereo
        var packets: [Data] = []
        let chunk = (1024 * rate / 48_000 + 64) * 2
        var out = [UInt8](repeating: 0, count: 4096)
        while pending.count >= chunk {
            var block = Array(pending.prefix(chunk))
            var consumed = false
            block.withUnsafeMutableBufferPointer { samples in
                let feed = Feed(samples)
                var count: UInt32 = 1
                var description = AudioStreamPacketDescription()
                out.withUnsafeMutableBytes { bytes in
                    var list = AudioBufferList(
                        mNumberBuffers: 1,
                        mBuffers: AudioBuffer(
                            mNumberChannels: 2, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress))
                    _ = AudioConverterFillComplexBuffer(converter, { _, frames, data, _, context in
                        let feed = Unmanaged<Feed>.fromOpaque(context!).takeUnretainedValue()
                        guard !feed.used else { frames.pointee = 0; return 1 }
                        feed.used = true
                        frames.pointee = UInt32(feed.samples.count / 2)
                        data.pointee.mBuffers = AudioBuffer(
                            mNumberChannels: 2, mDataByteSize: UInt32(feed.samples.count * 4),
                            mData: feed.samples.baseAddress)
                        return noErr
                    }, Unmanaged.passUnretained(feed).toOpaque(), &count, &list, &description)
                    if count > 0, list.mBuffers.mDataByteSize > 0 {
                        packets.append(Data(bytes.prefix(Int(list.mBuffers.mDataByteSize))))
                    }
                }
                consumed = feed.used
                withExtendedLifetime(feed) {}
            }
            guard consumed || !packets.isEmpty else { break }
            if consumed { pending.removeFirst(chunk) }
        }
        return packets
    }
}
// End: AACEncoder
#endif
