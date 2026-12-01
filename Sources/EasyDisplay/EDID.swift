import Foundation

/// The few EDID facts needed to tell a monitor's real panel from the timing it prefers.
struct EDIDInfo: Equatable {
    struct Timing: Equatable {
        let width: Int
        let height: Int
        /// Image size the timing declares, in millimetres; 0 when the monitor leaves it out.
        let imageWidthMM: Int
        let imageHeightMM: Int
    }

    let identity: DisplayIdentity
    /// Screen size from the base block, in centimetres; 0 when unknown.
    let screenWidthCM: Int
    let screenHeightCM: Int
    /// Detailed timings in EDID order: the base block first (its first one is the preferred timing), then CTA extensions.
    let timings: [Timing]

    init?(_ bytes: [UInt8]) {
        guard bytes.count >= 128, bytes.prefix(8) == [0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00] else { return nil }
        identity = DisplayIdentity(
            vendor: UInt32(bytes[8]) << 8 | UInt32(bytes[9]),
            product: UInt32(bytes[10]) | UInt32(bytes[11]) << 8,
            serial: UInt32(bytes[12]) | UInt32(bytes[13]) << 8 | UInt32(bytes[14]) << 16 | UInt32(bytes[15]) << 24
        )
        screenWidthCM = Int(bytes[21])
        screenHeightCM = Int(bytes[22])
        var timings = stride(from: 54, to: 126, by: 18).compactMap { Self.timing(bytes, at: $0) }
        for block in 1...max(1, Int(bytes[126])) where bytes.count >= 128 * (block + 1) {
            let base = 128 * block
            // CTA-861 extension: detailed timings run from the offset in byte 2 up to the checksum.
            guard bytes[base] == 0x02, bytes[base + 2] >= 4 else { continue }
            var offset = base + Int(bytes[base + 2])
            while offset + 18 <= base + 127, let timing = Self.timing(bytes, at: offset) {
                timings.append(timing)
                offset += 18
            }
        }
        self.timings = timings
    }

    private static func timing(_ b: [UInt8], at i: Int) -> Timing? {
        // A zero pixel clock marks a display descriptor (name, range limits), not a timing.
        guard b[i] != 0 || b[i + 1] != 0 else { return nil }
        let interlaced = b[i + 17] & 0x80 != 0
        let height = Int(b[i + 5]) | Int(b[i + 7] >> 4) << 8
        return Timing(
            width: Int(b[i + 2]) | Int(b[i + 4] >> 4) << 8,
            height: interlaced ? height * 2 : height,
            imageWidthMM: Int(b[i + 12]) | Int(b[i + 14] >> 4) << 8,
            imageHeightMM: Int(b[i + 13]) | Int(b[i + 14] & 0x0F) << 8
        )
    }

    /// The panel resolution when the preferred timing is clearly not the panel's own.
    ///
    /// Some QHD gaming monitors prefer a 4K timing over HDMI so consoles send 4K, which they downscale.
    /// Their EDID gives that 4K timing the image size of a bigger screen, while the panel's own timings
    /// match the screen size. Only that contradiction is trusted; otherwise this returns nil and the
    /// preferred timing stands.
    var panelOverride: (width: Int, height: Int)? {
        guard screenWidthCM > 0, screenHeightCM > 0, let preferred = timings.first else { return nil }
        func fits(_ t: Timing) -> Bool? {
            guard t.imageWidthMM > 0, t.imageHeightMM > 0 else { return nil }
            return abs(t.imageWidthMM - screenWidthCM * 10) <= 10 && abs(t.imageHeightMM - screenHeightCM * 10) <= 10
        }
        guard fits(preferred) == false else { return nil }
        let panel = timings.filter { fits($0) == true }.max { $0.width * $0.height < $1.width * $1.height }
        return panel.map { ($0.width, $0.height) }
    }

    init?(hex: String) {
        var bytes: [UInt8] = []
        var index = hex.startIndex
        while let next = hex.index(index, offsetBy: 2, limitedBy: hex.endIndex), index < hex.endIndex {
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        self.init(bytes)
    }
}
