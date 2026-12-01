import XCTest
@testable import EasyDisplay

final class EDIDTests: XCTestCase {
    /// QHD gaming monitor (LG ULTRAGEAR+, 27") that prefers a 4K timing over HDMI for consoles.
    private let qhdPrefers4K = "00ffffffffffff001e6deb5ccf5e070006240103803b2178e8c8d5b04f3db7260a5054210900d1c081c061404540010101010101010140d10080f0705a8020188a00ba892100001a565e00a0a0a02950302035004b4a2100001a000000fd0030ff1eff3c000a202020202020000000fc004c4720554c545241474541522b01ca02035b73230f5707834f00004d0461605f5e5d3f1f12100403016d030c001000b8442000600102036dd85dc40178806300b01cc3653fe30f0300e2006ae305c000e6060501735801721a0000030330f000a0730158011c02000000efe700a0a0a04c50302035004b4a2100001a6fc200a0a0a05550302035004b4a2100001a7e"
    /// Ordinary 4K monitor (LG HDR 4K, 27") whose preferred timing is its panel.
    private let real4K = "00ffffffffffff001e6d06777b4f0a00091f0103803c2278ea3e31ae5047ac270c50542108007140818081c0a9c0d1c081000101010108e80030f2705a80b0588a0058542100001e04740030f2705a80b0588a0058542100001a000000fd00383d1e873c000a202020202020000000fc004c472048445220344b0a2020200102020338714d9022201f1203040161605d5e5f230907076d030c001000b83c20006001020367d85dc401788003e30f0003e305c000e3060501023a801871382d40582c450058542100001e565e00a0a0a029503020350058542100001a000000ff003130394e544d584b563730370a0000000000000000000000000000000000b7"

    func testReadsIdentityAndTimings() throws {
        let edid = try XCTUnwrap(EDIDInfo(hex: qhdPrefers4K))
        XCTAssertEqual(edid.identity, DisplayIdentity(vendor: 7789, product: 23787, serial: 483023))
        XCTAssertEqual(edid.screenWidthCM, 59)
        XCTAssertEqual(edid.screenHeightCM, 33)
        XCTAssertEqual(edid.timings.first, .init(width: 3840, height: 2160, imageWidthMM: 698, imageHeightMM: 393))
        XCTAssertEqual(edid.timings.map(\.width), [3840, 2560, 2560, 2560])
    }

    func testFindsQHDPanelBehindPreferred4KTiming() throws {
        let panel = try XCTUnwrap(EDIDInfo(hex: qhdPrefers4K)?.panelOverride)
        XCTAssertEqual(panel.width, 2560)
        XCTAssertEqual(panel.height, 1440)
    }

    func testKeepsPreferredTimingWhenItMatchesTheScreen() throws {
        let edid = try XCTUnwrap(EDIDInfo(hex: real4K))
        XCTAssertEqual(edid.timings.first?.width, 3840)
        XCTAssertNil(edid.panelOverride)
    }

    func testRejectsInvalidData() {
        XCTAssertNil(EDIDInfo([UInt8](repeating: 0, count: 128)))
        XCTAssertNil(EDIDInfo(hex: "00ffff"))
    }
}
