#if os(macOS)
import CMoonlight
import Foundation
import PunktfunkCore

// MARK: - MoonlightSession
// One Moonlight stream. Links: MoonlightHost.swift, SessionBackend.swift, MoonlightRate.swift,
// PadAudio.swift.
final class MoonlightSession: SessionBackend, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var current: MoonlightSession?

    let width: Int, height: Int, fps: Int
    private(set) var codecByte = PunktfunkConnection.codecH264
    private(set) var isEnded = false
    private(set) var endReason = PunktfunkConnection.SessionEndReason.none

    private let video = HandOff<AccessUnit>(capacity: 6)
    private let audio = HandOff<(samples: [Float], frames: Int)>(capacity: 40)
    private let rumble = HandOff<(pad: UInt16, low: UInt16, high: UInt16, leftTrigger: UInt16, rightTrigger: UInt16)>(capacity: 64)
    private let hid = HandOff<PunktfunkConnection.HidOutputEvent>(capacity: 64)
    private var decoder: PadOpusDecoder?
    private var motors: [UInt16: (low: UInt16, high: UInt16, lt: UInt16, rt: UInt16)] = [:]

    private let inputLock = NSLock()
    private var input = MoonlightInput()
    private var touching: Set<UInt16> = []
    private var stopped = false
    private var strings: [UnsafeMutablePointer<CChar>] = []
    private var stageError: String?

    private let statsLock = NSLock()
    private var frames = 0, bytes = 0, lost = 0, lastFrame: Int32 = 0
    private let fixedKbps: Int
    private var adaptive: MoonlightRate?
    private var since = Date(), shown: (fps: Double, mbps: Double) = (0, 0)

    // MARK: - Connect
    // Start and connection setup. Links: MoonlightHost.swift, PadAudio.swift, MoonlightRate.swift,
    // PunktfunkConnection.swift.
    private init(width: Int, height: Int, fps: Int, kbps: Int) {
        (self.width, self.height, self.fps, fixedKbps) = (width, height, fps, kbps)
    }

    static func start(
        host: MoonlightHost, app: MoonlightApp, width: Int, height: Int, fps: Int,
        bitrateKbps: Int, hevc: Bool, resuming: Bool = false
    ) throws -> MoonlightSession {
        let plan = bitrateKbps > 0 ? nil
            : MoonlightRatePlan.toward(host.address, width: width, height: height, fps: fps, hevc: hevc)
        let session = MoonlightSession(
            width: width, height: height, fps: fps, kbps: plan?.startKbps ?? bitrateKbps)
        lock.lock()
        let busy = current != nil
        if !busy { current = session }
        lock.unlock()
        guard !busy else { throw MoonlightError("Another Moonlight stream is still open.", .refused) }
        do {
            try session.connect(host: host, app: app, bitrateKbps: session.fixedKbps, hevc: hevc, resuming: resuming)
            if let plan { session.adapt(plan, host: host) }
        } catch {
            session.close()
            throw error
        }
        return session
    }

    private func connect(host: MoonlightHost, app: MoonlightApp, bitrateKbps: Int, hevc: Bool, resuming: Bool) throws {
        let launch = try host.launch(app, width: width, height: height, fps: fps, resuming: resuming)

        var config = STREAM_CONFIGURATION()
        LiInitializeStreamConfiguration(&config)
        config.width = Int32(width)
        config.height = Int32(height)
        config.fps = Int32(fps)
        config.bitrate = Int32(bitrateKbps)
        config.packetSize = 1392
        config.streamingRemotely = STREAM_CFG_AUTO
        config.audioConfiguration = (0x3 << 16) | (2 << 8) | 0xCA
        config.supportedVideoFormats = VIDEO_FORMAT_H264 | (hevc ? VIDEO_FORMAT_H265 : 0)
        config.encryptionFlags = ENCFLG_AUDIO
        withUnsafeMutableBytes(of: &config.remoteInputAesKey) { $0.copyBytes(from: launch.key) }
        var iv = [UInt8](repeating: 0, count: 16)
        withUnsafeBytes(of: UInt32(bitPattern: launch.keyID).bigEndian) { iv.replaceSubrange(0..<4, with: $0) }
        withUnsafeMutableBytes(of: &config.remoteInputAesIv) { $0.copyBytes(from: iv) }

        var server = SERVER_INFORMATION()
        LiInitializeServerInformation(&server)
        func keep(_ s: String) -> UnsafePointer<CChar> {
            let copy = strdup(s)!
            strings.append(copy)
            return UnsafePointer(copy)
        }
        server.address = keep(host.address)
        server.serverInfoAppVersion = keep(launch.appVersion)
        server.serverInfoGfeVersion = keep(launch.gfeVersion)
        server.rtspSessionUrl = launch.sessionURL.map(keep)
        server.serverCodecModeSupport = launch.codecSupport

        var videoCallbacks = DECODER_RENDERER_CALLBACKS()
        LiInitializeVideoCallbacks(&videoCallbacks)
        videoCallbacks.setup = { format, _, _, _, _, _ in
            MoonlightSession.current?.codecByte = format & VIDEO_FORMAT_MASK_H265 != 0
                ? PunktfunkConnection.codecHEVC : PunktfunkConnection.codecH264
            return 0
        }
        videoCallbacks.submitDecodeUnit = { MoonlightSession.current?.submit($0) ?? DR_OK }

        var audioCallbacks = AUDIO_RENDERER_CALLBACKS()
        LiInitializeAudioCallbacks(&audioCallbacks)
        audioCallbacks.`init` = { _, opus, _, _ in
            guard let opus else { return -1 }
            MoonlightSession.current?.decoder =
                PadOpusDecoder(framesPerPacket: UInt32(opus.pointee.samplesPerFrame))
            return MoonlightSession.current?.decoder == nil ? -1 : 0
        }
        audioCallbacks.decodeAndPlaySample = { data, length in
            guard let session = MoonlightSession.current, let data, length > 0,
                  let decoder = session.decoder else { return }
            let pcm = data.withMemoryRebound(to: UInt8.self, capacity: Int(length)) {
                decoder.decode(Array(UnsafeBufferPointer(start: $0, count: Int(length))))
            }
            if !pcm.isEmpty { session.audio.push((pcm, pcm.count / 2)) }
        }

        var listener = CONNECTION_LISTENER_CALLBACKS()
        LiInitializeConnectionCallbacks(&listener)
        listener.stageFailed = { stage, code in
            MoonlightSession.current?.stageError =
                "\(String(cString: LiGetStageName(stage))) failed (\(code))"
        }
        listener.connectionTerminated = { code in MoonlightSession.current?.end(MoonlightSession.reason(terminated: code)) }
        listener.rumble = { pad, low, high in
            MoonlightSession.current?.motor(pad) { $0.low = low; $0.high = high }
        }
        listener.rumbleTriggers = { pad, left, right in
            MoonlightSession.current?.motor(pad) { $0.lt = left; $0.rt = right }
        }
        listener.setControllerLED = { pad, r, g, b in
            MoonlightSession.current?.hid.push(.led(pad: UInt8(truncatingIfNeeded: pad), r: r, g: g, b: b))
        }
        listener.setAdaptiveTriggers = { pad, flags, typeLeft, typeRight, left, right in
            guard let session = MoonlightSession.current, let left, let right else { return }
            let pad = UInt8(truncatingIfNeeded: pad)
            let sides: [(UInt8, UInt8, UInt8, UnsafeMutablePointer<UInt8>)] =
                [(UInt8(DS_EFFECT_LEFT_TRIGGER), 0, typeLeft, left), (UInt8(DS_EFFECT_RIGHT_TRIGGER), 1, typeRight, right)]
            for (bit, which, type, bytes) in sides where flags & bit != 0 {
                let effect = [type] + UnsafeBufferPointer(start: bytes, count: Int(DS_EFFECT_PAYLOAD_SIZE))
                session.hid.push(.triggerEffect(pad: pad, which: which, effect: effect))
            }
        }

        guard LiStartConnection(&server, &config, &listener, &videoCallbacks, &audioCallbacks,
                                nil, 0, nil, 0) == 0 else {
            throw MoonlightError("Couldn't start the stream: \(stageError ?? "no answer from the host"). "
                + "Check that UDP 47998-48010 is open on the host.", .unreachable)
        }
    }
    // End: Connect

    // MARK: - Feedback
    // Bitrate, rumble and frame delivery. Links: MoonlightRate.swift, SessionBackend.swift,
    // MoonlightHost.swift, PunktfunkConnection.swift.
    private func adapt(_ plan: MoonlightRatePlan, host: MoonlightHost) {
        let rate = MoonlightRate(
            plan: plan, mode: (width, height, fps, codecByte == PunktfunkConnection.codecHEVC),
            read: { [weak self] in
                var stats: RTP_VIDEO_STATS?
                self?.live {
                    var now = RTP_VIDEO_STATS()
                    LiGetRTPVideoStats(&now)
                    stats = now
                }
                return stats
            },
            ask: { host.setBitrate($0) })
        statsLock.withLock { adaptive = rate }
        rate.start()
    }

    private var adapting: MoonlightRate? { statsLock.withLock { adaptive } }

    var rate: MoonlightRateState { adapting?.now ?? MoonlightRateState(kbps: fixedKbps, mode: .fixed) }
    var wantsDecodeLatency: Bool { adapting != nil }
    func reportDecode(us: UInt32) { adapting?.decoded(us: us) }
    func holdBitrateGrowth() { adapting?.hold() }

    private func motor(_ pad: UInt16, _ change: (inout (low: UInt16, high: UInt16, lt: UInt16, rt: UInt16)) -> Void) {
        var state = motors[pad] ?? (0, 0, 0, 0)
        change(&state)
        motors[pad] = state
        rumble.push((pad, state.low, state.high, state.lt, state.rt))
    }

    private func submit(_ unit: PDECODE_UNIT?) -> Int32 {
        guard let unit else { return DR_OK }
        var data = Data(capacity: Int(unit.pointee.fullLength))
        var entry = unit.pointee.bufferList
        while let e = entry {
            e.pointee.data.withMemoryRebound(to: UInt8.self, capacity: Int(e.pointee.length)) {
                data.append($0, count: Int(e.pointee.length))
            }
            entry = e.pointee.next
        }
        var now = timespec()
        clock_gettime(CLOCK_REALTIME, &now)
        let ns = Int64(now.tv_sec) * 1_000_000_000 + Int64(now.tv_nsec)
        let number = unit.pointee.frameNumber
        statsLock.lock()
        frames += 1
        bytes += data.count
        let missing = lastFrame > 0 && number > lastFrame + 1 ? Int(number - lastFrame - 1) : 0
        lost += missing
        lastFrame = number
        let rate = adaptive
        statsLock.unlock()
        if missing > 0 { rate?.lost(missing) }
        rate?.frame(
            ptsUs: unit.pointee.presentationTimeUs, firstUs: unit.pointee.receiveTimeUs,
            wholeUs: unit.pointee.enqueueTimeUs, hostTenthsMs: unit.pointee.frameHostProcessingLatency)
        let au = AccessUnit(
            data: data, ptsNs: UInt64(ns), frameIndex: UInt32(truncatingIfNeeded: number),
            flags: 0, receivedNs: ns)
        if video.push(au) { return DR_OK }
        rate?.backlog()
        return DR_NEED_IDR
    }

    static func reason(terminated code: Int32) -> PunktfunkConnection.SessionEndReason {
        switch code {
        case ML_ERROR_GRACEFUL_TERMINATION: .hostEnded
        case ML_ERROR_UNEXPECTED_EARLY_TERMINATION, ML_ERROR_PROTECTED_CONTENT, ML_ERROR_FRAME_CONVERSION: .hostError
        default: .lost
        }
    }

    private func end(_ reason: PunktfunkConnection.SessionEndReason = .local) {
        if endReason == .none { endReason = reason }
        isEnded = true
        for queue in [video.close, audio.close, rumble.close, hid.close] { queue() }
    }

    func nextVideo(timeoutMs: UInt32) -> AccessUnit? { video.pop(timeoutMs: timeoutMs) }
    func nextAudio(timeoutMs: UInt32) -> (samples: [Float], frames: Int)? { audio.pop(timeoutMs: timeoutMs) }
    func nextRumble(timeoutMs: UInt32) -> (pad: UInt16, low: UInt16, high: UInt16, leftTrigger: UInt16, rightTrigger: UInt16)? {
        rumble.pop(timeoutMs: timeoutMs)
    }
    func nextHidOutput(timeoutMs: UInt32) -> PunktfunkConnection.HidOutputEvent? { hid.pop(timeoutMs: timeoutMs) }

    private func live(_ body: () -> Void) {
        inputLock.lock()
        defer { inputLock.unlock() }
        if !stopped { body() }
    }
    // End: Feedback

    // MARK: - Input
    // Keyboard, touchpad and motion, HUD text and close. Links: PunktfunkConnection.swift.
    func send(_ event: PunktfunkInputEvent) {
        live {
            for call in input.calls(for: event) {
                switch call {
                case let .key(code, down, modifiers):
                    _ = LiSendKeyboardEvent(Int16(bitPattern: code), CChar(down ? KEY_ACTION_DOWN : KEY_ACTION_UP),
                                            CChar(bitPattern: modifiers))
                case let .mouseMove(dx, dy): _ = LiSendMouseMoveEvent(dx, dy)
                case let .mousePosition(x, y, w, h): _ = LiSendMousePositionEvent(x, y, w, h)
                case let .mouseButton(button, down):
                    _ = LiSendMouseButtonEvent(CChar(down ? BUTTON_ACTION_PRESS : BUTTON_ACTION_RELEASE), button)
                case let .scroll(amount, horizontal):
                    _ = horizontal ? LiSendHighResHScrollEvent(amount) : LiSendHighResScrollEvent(amount)
                case let .text(text):
                    _ = text.withCString { LiSendUtf8TextEvent($0, UInt32(strlen($0))) }
                case let .padArrival(pad, mask, kind):
                    let sony = kind == 2
                    let capabilities: UInt16 = sony ? 0x00BB : 0x0003
                    _ = LiSendControllerArrivalEvent(pad, mask, kind, sony ? 0x3FFFFF : 0xF7FF, capabilities)
                case let .pad(s, number, mask):
                    _ = LiSendMultiControllerEvent(
                        number, mask, Int32(bitPattern: s.buttons),
                        s.lt, s.rt, s.lx, s.ly, s.rx, s.ry)
                }
            }
        }
    }

    func sendTouchpad(pad: UInt8, finger: UInt8, active: Bool, x: UInt16, y: UInt16) {
        live {
            let id = UInt16(pad) << 8 | UInt16(finger)
            let event: Int32
            if active {
                event = touching.insert(id).inserted ? LI_TOUCH_EVENT_DOWN : LI_TOUCH_EVENT_MOVE
            } else {
                guard touching.remove(id) != nil else { return }
                event = LI_TOUCH_EVENT_UP
            }
            _ = LiSendControllerTouchEvent(pad, UInt8(event), UInt32(finger),
                                           Float(x) / 65535, Float(y) / 65535, active ? 1 : 0)
        }
    }

    func sendMotion(pad: UInt8, gyro: (Int16, Int16, Int16), accel: (Int16, Int16, Int16)) {
        live {
            _ = LiSendControllerMotionEvent(pad, UInt8(LI_MOTION_TYPE_GYRO),
                                            Float(gyro.0) / 20, Float(gyro.1) / 20, Float(gyro.2) / 20)
            let g: Float = 9.80665 / 10_000
            _ = LiSendControllerMotionEvent(pad, UInt8(LI_MOTION_TYPE_ACCEL),
                                            Float(accel.0) * g, Float(accel.1) * g, Float(accel.2) * g)
        }
    }

    func requestKeyframe() { live { LiRequestIdrFrame() } }

    func hudLines() -> [PunktfunkConnection.HudLine] {
        statsLock.lock()
        let seconds = Date().timeIntervalSince(since)
        if seconds >= 1 {
            shown = (Double(frames) / seconds, Double(bytes) * 8 / seconds / 1_000_000)
            (frames, bytes, since) = (0, 0, Date())
        }
        let (fps, mbps, lost) = (shown.fps, shown.mbps, self.lost)
        statsLock.unlock()
        var rtt: UInt32 = 0, variance: UInt32 = 0
        let haveRTT = LiGetEstimatedRttInfo(&rtt, &variance)
        let codec = codecByte == PunktfunkConnection.codecHEVC ? "HEVC" : "H.264"
        return [
            .init(role: .primary, text: String(format: "%.0f fps · %.1f Mb/s", fps, mbps)),
            .init(role: .detail, text: "Moonlight · \(width)×\(height) · \(codec)"),
            .init(role: .muted, text: (haveRTT ? "RTT \(rtt) ms · " : "") + "lost \(lost) frames"),
        ]
    }

    func close() {
        inputLock.lock()
        let first = !stopped
        stopped = true
        inputLock.unlock()
        guard first else { return }
        adapting?.stop()
        end()
        LiStopConnection()
        strings.forEach { free($0) }
        strings = []
        Self.lock.lock()
        if Self.current === self { Self.current = nil }
        Self.lock.unlock()
    }
    // End: Input
}
// End: MoonlightSession
#endif
