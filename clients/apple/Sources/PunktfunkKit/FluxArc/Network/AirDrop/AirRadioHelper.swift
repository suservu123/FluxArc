#if os(macOS)
import Darwin.C
import Foundation
import Network
import notify
import os
import PunktfunkCore
import Security
import ServiceManagement

// MARK: - AirRadioHelper
// Checks that the helper is ours. protocolVersion must match native/radio/radio.c.
enum AirRadioHelper {
    static let protocolVersion: UInt64 = 2
    private static let program = Bundle.main.bundleURL
        .appendingPathComponent("Contents/Resources/Radio/io.unom.punktfunk.clone.airdrop")

    static var fingerprint: String? {
        var code: SecStaticCode?, info: CFDictionary?
        guard SecStaticCodeCreateWithPath(program as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
              let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data
        else { return nil }
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    static func isOurs(_ ready: UInt64) -> Bool {
        guard ready & 0xff == protocolVersion, let pid = pid_t(exactly: ready >> 8), pid > 1 else { return false }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        guard proc_pidpath(pid, &path, UInt32(path.count)) > 0,
              proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size, info.pbsi_uid == 0
        else { return false }
        return URL(fileURLWithPath: String(cString: path)).resolvingSymlinksInPath()
            == program.resolvingSymlinksInPath()
    }
}
// End: AirRadioHelper
#endif
