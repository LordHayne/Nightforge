// Checks GameAnalysis, LaunchHealth, GameLog and FramePacing: tests/LaunchHealthTest/run.sh [Steam folder]
import AppKit
import Foundation

@main
struct LaunchHealthTest {
    static var failures = 0

    static func check(_ condition: Bool, _ message: String) {
        if !condition {
            failures += 1
            print("✗ " + message)
        }
    }

    /// A minimal 64-bit Windows program whose only content is an import table naming `imports`.
    static func writePE(_ url: URL, imports: [String]) {
        var bytes = [UInt8](repeating: 0, count: 0x400)
        func put16(_ value: Int, _ at: Int) { bytes[at] = UInt8(value & 0xFF); bytes[at + 1] = UInt8(value >> 8 & 0xFF) }
        func put32(_ value: Int, _ at: Int) { put16(value & 0xFFFF, at); put16(value >> 16, at + 2) }
        bytes[0] = 0x4D; bytes[1] = 0x5A                                    // "MZ"
        put32(0x40, 0x3C)                                                   // → PE header
        bytes.replaceSubrange(0x40..<0x44, with: [0x50, 0x45, 0, 0])        // "PE\0\0"
        put16(0x8664, 0x44); put16(1, 0x46); put16(240, 0x54)               // x86-64, 1 section, PE32+ header
        let optional = 0x58
        put16(0x20B, optional)                                              // PE32+
        put32(0x1000, optional + 112 + 8); put32(20 * (imports.count + 1), optional + 112 + 12)  // import directory
        let section = optional + 240
        put32(0x200, section + 8); put32(0x1000, section + 12); put32(0x200, section + 16); put32(0x200, section + 20)
        var name = 0x200 + 20 * (imports.count + 1)
        for (index, dll) in imports.enumerated() {
            put32(0x1000 + name - 0x200, 0x200 + index * 20 + 12)           // descriptor → name
            bytes.replaceSubrange(name..<name + dll.utf8.count, with: Array(dll.utf8))
            name += dll.utf8.count + 1
        }
        FileManager.default.createFile(atPath: url.path, contents: Data(bytes))
    }

    /// The ladder on an engine as asked – not the one installed on this Mac.
    static func ids(_ analysis: GameAnalysis, _ profileJSON: String? = nil, d3dMetal: Bool = false, vulkanLayer: Bool = true,
                    kosmicKrisp: Bool = false) -> [String] {
        let profile = profileJSON.flatMap { try? JSONDecoder().decode(GameProfile.self, from: Data($0.utf8)) }
        return LaunchHealth.attempts(for: analysis, profile: profile, d3dMetal: d3dMetal, vulkanLayer: vulkanLayer,
                                     kosmicKrisp: kosmicKrisp).map(\.id)
    }

    static func main() {
        TestDefaults.useWorkFolder()
        // MARK: The game's own screen settings (GameResolution): a picture, or a start that worked, settles them
        let framed = GameID(key: "epic.Framed")!, settings = GameResolution.screenMark(framed, key: "Software\\Square Enix\\Framed")
        let framedWays = [LaunchAttempt(graphics: .dxmt)]
        GameResolution.noteScreen(settings, .waiting)
        LaunchHealth.recordStart(framed, framedWays)
        LaunchHealth.reset(framed)
        check(GameResolution.screenKnown(settings) == .waiting, "a start and a layer chosen by hand say nothing of the screen")
        LaunchHealth.pictureShown(framed)
        LaunchHealth.reset(framed)
        check(GameResolution.screenKnown(settings) == .seen, "its picture came: kept, also when the player chooses a layer afterwards")
        GameResolution.noteScreen(settings, .waiting)
        LaunchHealth.confirm(framed, framedWays, way: "another")
        check(GameResolution.screenKnown(settings) == .waiting, "a start on a way the game has left proves nothing")
        LaunchHealth.confirm(framed, framedWays)
        check(GameResolution.screenKnown(settings) == .seen, "a start that worked counts without the curtain's word")

        // MARK: Ladders
        check(ids(GameAnalysis(apis: [.d3d11])) == ["dxmt", "dxvk"], "DirectX 11: DXMT, then DXVK")
        check(ids(GameAnalysis(apis: [.d3d11]), #"{"graphics": "dxvk"}"#) == ["dxvk", "dxmt"], "a profile's layer goes first")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12], engine: .unity)) == ["dxmt -force-d3d11", "dxvk -force-d3d11", "dxmt"],
              "Unity with DirectX 12 is held to 11, 12 comes last")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal)).first == "dxmt -dx11", "Unreal is held to DirectX 11")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12])) == ["dxmt", "dxvk"], "unknown engine: no switch to guess")
        check(ids(GameAnalysis(apis: [.d3d9])) == ["dxvk", "wined3d"], "DirectX 9: DXVK, then WineD3D")
        check(ids(GameAnalysis(apis: [.vulkan])) == ["dxmt"], "Vulkan has one way")
        check(ids(GameAnalysis(apis: [.d3d12])) == ["dxmt"] && GameAnalysis(apis: [.d3d12]).onlyD3D12, "DirectX 12 only")
        check(ids(GameAnalysis()) == ["dxmt", "dxvk", "wined3d"], "nothing detected: the DirectX 11 ladder, and Wine's own Direct3D last")

        // With D3DMetal in the engine, DirectX 12 has a way to run; DirectX 11 keeps DXMT first.
        check(ids(GameAnalysis(apis: [.d3d12]), d3dMetal: true) == ["d3dmetal"], "DirectX 12 only: D3DMetal")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal), d3dMetal: true) == ["dxmt -dx11", "dxvk -dx11", "d3dmetal"],
              "Unreal: DirectX 11 on DXMT first, DirectX 12 on D3DMetal last")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12]), d3dMetal: true) == ["d3dmetal", "dxmt", "dxvk"],
              "unknown engine with DirectX 12: it picks by itself, so D3DMetal first")
        check(ids(GameAnalysis(apis: [.d3d11]), d3dMetal: true) == ["dxmt", "dxvk", "d3dmetal"], "DirectX 11 only: D3DMetal's Direct3D 11 last")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal), #"{"graphics": "d3dmetal"}"#, d3dMetal: true)
              == ["d3dmetal", "dxmt -dx11", "dxvk -dx11"], "a profile that measured DirectX 12 better starts there, without -dx11")
        // Control: Control.exe hands over to Control_DX11.exe; Control_DX12.exe is its DirectX 12 (GameProgram).
        let control = GameAnalysis(apis: [.d3d11, .d3d12], d3d12Program: "Control_DX12.exe")
        check(ids(control, #"{"graphics": "d3dmetal"}"#, d3dMetal: true) == ["d3dmetal", "dxmt", "dxvk"],
              "a game with a DirectX 12 program of its own and a profile for D3DMetal: D3DMetal first")
        check(ids(control, d3dMetal: true) == ["d3dmetal", "dxmt", "dxvk"], "…and without the profile: no switch to hold it to DirectX 11")
        check(ids(GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal), #"{"graphics": "d3dmetal"}"#, d3dMetal: false).first == "dxmt -dx11",
              "…but not on an engine without D3DMetal")
        check(ids(GameAnalysis(apis: [.d3d9]), d3dMetal: true) == ["dxvk", "wined3d"], "DirectX 9: unchanged")
        check(ids(GameAnalysis(apis: [.d3d12]), #"{"graphics": "dxvk"}"#, d3dMetal: true) == ["d3dmetal"],
              "a DirectX 11 layer in a profile doesn't apply to a DirectX 12 game")

        // MARK: The profile's way (docs/TODO, worker A3b's finding, 29.11.2026)
        // DirectX 12 beside Vulkan and no DirectX 11 (Red Dead Redemption 2): a profile naming D3DMetal starts there,
        // with the way the files would take behind it. Up to 29.11.2026 such a game took Engine.defaultGraphics alone.
        let dx12Vulkan = GameAnalysis(apis: [.d3d12, .vulkan])
        let testedD3DMetal = #"{"graphics": "d3dmetal", "source": "mac"}"#
        let untestedD3DMetal = #"{"graphics": "d3dmetal", "source": "umu"}"#
        check(ids(dx12Vulkan, testedD3DMetal, d3dMetal: true) == ["d3dmetal", "dxmt"],
              "DirectX 12 and Vulkan with a tested profile for D3DMetal: D3DMetal first, the usual way after it")
        check(ids(dx12Vulkan, untestedD3DMetal, d3dMetal: true) == ["d3dmetal", "dxmt"], "…an untested one outranks the files too")
        check(ids(GameAnalysis(apis: [.d3d12, .openGL]), testedD3DMetal, d3dMetal: true) == ["d3dmetal", "dxmt"],
              "…and beside OpenGL")
        check(ids(dx12Vulkan, d3dMetal: true) == ["dxmt"], "without a profile it stays as it was: the files don't decide here")
        check(ids(dx12Vulkan, testedD3DMetal, d3dMetal: false) == ["dxmt"], "DirectX 12 without D3DMetal imported: unchanged")
        check(ids(dx12Vulkan, #"{"graphics": "dxvk", "source": "mac"}"#, d3dMetal: true) == ["dxmt"],
              "a DirectX 11 layer in a profile has nothing to draw there: unchanged")
        check(ids(GameAnalysis(apis: [.vulkan]), testedD3DMetal, d3dMetal: true) == ["dxmt"]
              && ids(GameAnalysis(apis: [.vulkan]), #"{"graphics": "dxvk", "source": "mac"}"#, d3dMetal: true) == ["dxmt"]
              && ids(GameAnalysis(apis: [.vulkan]), d3dMetal: true) == ["dxmt"],
              "Vulkan games on MoltenVK: one way, whatever a profile names")
        check(ids(GameAnalysis(apis: [.openGL]), testedD3DMetal, d3dMetal: true) == ["dxmt"], "OpenGL games: unchanged")
        check(ids(GameAnalysis(apis: [.d3d12]), testedD3DMetal, d3dMetal: true) == ["d3dmetal"]
              && ids(GameAnalysis(apis: [.d3d12]), testedD3DMetal, d3dMetal: false) == ["dxmt"], "DirectX 12 only: unchanged")
        check(ids(GameAnalysis(apis: [.d3d9, .d3d12]), testedD3DMetal, d3dMetal: true) == ["dxvk", "wined3d"],
              "DirectX 9 beside 12: its own ladder, as before")
        check((try? JSONDecoder().decode(GameProfile.self, from: Data(testedD3DMetal.utf8)))?.testedOnMac == true
              && (try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "dxmt", "source": "umu+mac"}"#.utf8)))?.testedOnMac == true
              && (try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "dxmt", "source": "anticheat+mac"}"#.utf8)))?.testedOnMac == true
              && (try? JSONDecoder().decode(GameProfile.self, from: Data(untestedD3DMetal.utf8)))?.testedOnMac == false
              && (try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "dxmt"}"#.utf8)))?.testedOnMac == false
              && (try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "dxmt", "source": "macsources"}"#.utf8)))?.testedOnMac == false,
              "tested on a Mac: a source naming \"mac\"; umu, none or a name that only starts so: untested")

        // What decides the first start: a tested profile, then what the game learned on this Mac (LaunchHealth's
        // confirmed way), then an untested profile, then reports and the files.
        func decided(_ analysis: GameAnalysis, _ profileJSON: String?, _ game: GameID) -> [String] {
            let profile = profileJSON.flatMap { try? JSONDecoder().decode(GameProfile.self, from: Data($0.utf8)) }
            return LaunchHealth.attempts(for: analysis, profile: profile, hint: nil, game: game, preset: .automatic, sort: [:],
                                         d3dMetal: true, vulkanLayer: true).attempts.map(\.id)
        }
        let rdr = GameID.steam(990_011)
        LaunchHealth.reset(rdr)
        let rdrPlain = LaunchHealth.attempts(for: dx12Vulkan, profile: nil, d3dMetal: true, vulkanLayer: true)
        check(decided(dx12Vulkan, testedD3DMetal, rdr) == ["d3dmetal", "dxmt"]
              && decided(dx12Vulkan, untestedD3DMetal, rdr) == ["d3dmetal", "dxmt"], "a game not started yet: the profile's way")
        LaunchHealth.confirm(rdr, rdrPlain)
        check(decided(dx12Vulkan, testedD3DMetal, rdr) == ["d3dmetal", "dxmt"],
              "a tested profile decides even over a way the game learned on this Mac")
        check(decided(dx12Vulkan, untestedD3DMetal, rdr) == ["dxmt"], "an untested one gives way to what this Mac learned")
        check(decided(dx12Vulkan, nil, rdr) == ["dxmt"], "without a profile the learned way stays")
        LaunchHealth.reset(rdr)
        LaunchHealth.recordStart(rdr, rdrPlain)
        check(decided(dx12Vulkan, untestedD3DMetal, rdr) == ["d3dmetal", "dxmt"],
              "a way only tried, never confirmed, is nothing learned: the untested profile goes first")
        LaunchHealth.reset(rdr)
        // The same for DirectX 11: an untested profile's DXVK over the files' DXMT, but not over a confirmed DXMT.
        let dx11Game = GameID.steam(990_012)
        LaunchHealth.reset(dx11Game)
        let dx11Plain = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d11]), profile: nil, d3dMetal: true, vulkanLayer: true)
        LaunchHealth.confirm(dx11Game, dx11Plain)
        check(decided(GameAnalysis(apis: [.d3d11]), #"{"graphics": "dxvk", "source": "umu"}"#, dx11Game) == ["dxmt", "dxvk", "d3dmetal"],
              "DirectX 11: an untested profile's layer doesn't undo a confirmed way")
        check(decided(GameAnalysis(apis: [.d3d11]), #"{"graphics": "dxvk", "source": "mac"}"#, dx11Game) == ["dxvk", "dxmt", "d3dmetal"],
              "…a tested one does")
        LaunchHealth.reset(dx11Game)
        check(decided(GameAnalysis(apis: [.d3d11]), #"{"graphics": "dxvk", "source": "umu"}"#, dx11Game) == ["dxvk", "dxmt", "d3dmetal"],
              "…and with nothing learned the untested profile goes first")
        // A game that has started on the untested profile's list keeps it: what it learned there is its own.
        LaunchHealth.confirm(rdr, LaunchHealth.attempts(for: dx12Vulkan, profile: try? JSONDecoder().decode(GameProfile.self, from: Data(untestedD3DMetal.utf8)),
                                                        d3dMetal: true, vulkanLayer: true))
        check(decided(dx12Vulkan, untestedD3DMetal, rdr) == ["d3dmetal", "dxmt"], "confirmed on the profile's way, it stays there")
        LaunchHealth.reset(rdr)

        // MARK: Hints from other sources (AppleGamingWiki)
        let d3dMetalHint = SourceHint(graphics: .d3dmetal, directX: "12")
        let both = GameAnalysis(apis: [.d3d11, .d3d12])  // Control: no DirectX 11 switch Nightforge knows
        check(LaunchHealth.hinted(d3dMetalHint, analysis: both, d3dMetal: true) == .d3dmetal, "D3DMetal for a DirectX 12 build without a known switch")
        check(LaunchHealth.hinted(d3dMetalHint, analysis: both, d3dMetal: false) == nil, "…not on an engine without D3DMetal")
        check(LaunchHealth.hinted(SourceHint(graphics: .d3dmetal), analysis: both, d3dMetal: true) == .d3dmetal, "…also when the reports name no DirectX")
        check(LaunchHealth.hinted(SourceHint(graphics: .d3dmetal, directX: "11"), analysis: both, d3dMetal: true) == .d3dmetal,
              "…and when they ran it with DirectX 11: D3DMetal runs both")
        check(LaunchHealth.hinted(d3dMetalHint, analysis: GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal), d3dMetal: true) == nil,
              "Unreal's measured DirectX 11 on DXMT isn't left for a report")
        check(LaunchHealth.hinted(d3dMetalHint, analysis: GameAnalysis(apis: [.d3d11]), d3dMetal: true) == .d3dmetal,
              "DirectX 11 only: Apple's Direct3D 11 (Control's DX11 build)")
        check(LaunchHealth.hinted(d3dMetalHint, analysis: GameAnalysis(), d3dMetal: true) == .d3dmetal, "…and a game nothing was detected for")
        check(LaunchHealth.hinted(d3dMetalHint, analysis: GameAnalysis(apis: [.d3d9]), d3dMetal: true) == nil, "not for DirectX 9")
        check(LaunchHealth.hinted(SourceHint(graphics: .dxvk), analysis: GameAnalysis(apis: [.d3d11])) == .dxvk, "DXVK for DirectX 11")
        check(LaunchHealth.hinted(SourceHint(graphics: .dxvk), analysis: GameAnalysis()) == .dxvk, "…and when nothing was detected")
        check(LaunchHealth.hinted(SourceHint(graphics: .dxvk), analysis: GameAnalysis(apis: [.d3d9])) == nil, "a DirectX 11 layer doesn't fit DirectX 9")
        check(LaunchHealth.hinted(SourceHint(graphics: .wined3d), analysis: GameAnalysis(apis: [.d3d9])) == nil, "no WineD3D hints")
        check(LaunchHealth.hinted(nil, analysis: both, d3dMetal: true) == nil, "no hint, nothing")

        func hintedIDs(_ analysis: GameAnalysis, _ hint: SourceHint, _ profileJSON: String? = nil, d3dMetal: Bool = true) -> [String] {
            let profile = profileJSON.flatMap { try? JSONDecoder().decode(GameProfile.self, from: Data($0.utf8)) }
            return LaunchHealth.attempts(for: analysis, profile: profile, hint: hint, d3dMetal: d3dMetal, vulkanLayer: true).map(\.id)
        }
        check(hintedIDs(both, d3dMetalHint) == ["d3dmetal", "dxmt", "dxvk"], "Control: DirectX 12 on D3DMetal first, DirectX 11 after")
        check(hintedIDs(both, d3dMetalHint, d3dMetal: false) == ["dxmt", "dxvk"], "…the usual list without D3DMetal")
        check(hintedIDs(GameAnalysis(apis: [.d3d11]), SourceHint(graphics: .dxvk)) == ["dxvk", "dxmt", "d3dmetal"], "a DXVK hint goes first")
        check(hintedIDs(both, d3dMetalHint, #"{"graphics": "dxmt"}"#) == ["dxmt", "dxvk", "d3dmetal"], "a profile's layer beats any hint")
        check(hintedIDs(GameAnalysis(apis: [.d3d12]), d3dMetalHint) == ["d3dmetal"], "DirectX 12 only: unchanged")
        check(hintedIDs(GameAnalysis(apis: [.d3d11]), d3dMetalHint) == ["d3dmetal", "dxmt", "dxvk"],
              "DirectX 11 only: D3DMetal first, once, then DXMT and DXVK")

        // "Most compatible": the hinted way first, as a profile's would be, then the safest.
        let hintedControl = LaunchHealth.attempts(for: both, profile: nil, hint: d3dMetalHint, d3dMetal: true, vulkanLayer: true)
        check(LaunchHealth.ladder(hintedControl, preset: .compatible, profile: nil, hint: .d3dmetal).map(\.id) == ["d3dmetal", "dxvk", "dxmt"],
              "Most compatible: the hinted way first")
        check(LaunchHealth.ladder(hintedControl, preset: .compatible, profile: nil).map(\.id) == ["dxvk", "dxmt", "d3dmetal"], "…without it, the safest first")
        check(LaunchHealth.ladder(hintedControl, preset: .automatic, profile: nil, hint: .d3dmetal) == hintedControl, "Automatic keeps the list")

        // A game that has started by the list without the hint keeps it; a new one follows the hint.
        let fresh = GameID.steam(990_005)
        LaunchHealth.reset(fresh)
        let followed = LaunchHealth.attempts(for: both, profile: nil, hint: d3dMetalHint, game: fresh, preset: .automatic, d3dMetal: true, vulkanLayer: true)
        check(followed.attempts.map(\.id) == ["d3dmetal", "dxmt", "dxvk"] && followed.hint == .d3dmetal, "a game not started yet follows the hint")
        let plain = LaunchHealth.attempts(for: both, profile: nil, d3dMetal: true, vulkanLayer: true, filesDecide: false)
        LaunchHealth.confirm(fresh, plain)
        let kept = LaunchHealth.attempts(for: both, profile: nil, hint: d3dMetalHint, game: fresh, preset: .automatic, d3dMetal: true, vulkanLayer: true)
        check(kept.attempts == plain && kept.hint == nil, "a way that works isn't given up for a report")
        LaunchHealth.reset(fresh)
        LaunchHealth.recordStart(fresh, plain)
        _ = LaunchHealth.advance(fresh, plain)
        let late = LaunchHealth.attempts(for: both, profile: nil, hint: d3dMetalHint, game: fresh, preset: .automatic, d3dMetal: true, vulkanLayer: true)
        check(late.attempts == followed.attempts && late.hint == .d3dmetal,
              "a game still looking for its way (started before the hint came) takes the hinted list")
        // A ladder that only grew at the end keeps what was learned (saved(_:for:)), with or without a hint:
        // confirmed on DXVK before D3DMetal became DirectX 11's last way, it stays on DXVK.
        let grownGame = GameID.steam(990_006)
        let dx11Only = GameAnalysis(apis: [.d3d11])
        LaunchHealth.reset(grownGame)
        let older = LaunchHealth.attempts(for: dx11Only, profile: nil, d3dMetal: false, vulkanLayer: true)
        LaunchHealth.recordStart(grownGame, older)
        _ = LaunchHealth.advance(grownGame, older)
        LaunchHealth.confirm(grownGame, older)
        let grownNow = LaunchHealth.attempts(for: dx11Only, profile: nil, hint: d3dMetalHint, game: grownGame, preset: .automatic,
                                             d3dMetal: true, vulkanLayer: true)
        check(grownNow.hint == nil && grownNow.attempts.map(\.id) == ["dxmt", "dxvk", "d3dmetal"]
              && LaunchHealth.current(grownGame, grownNow.attempts) == (1, true),
              "a game confirmed on a list that since grew at the end keeps its way; the hint doesn't reorder it")
        LaunchHealth.reset(grownGame)
        LaunchHealth.recordStart(grownGame, older)
        let searching = LaunchHealth.attempts(for: dx11Only, profile: nil, hint: d3dMetalHint, game: grownGame, preset: .automatic,
                                              d3dMetal: true, vulkanLayer: true)
        check(searching.hint == .d3dmetal && searching.attempts.first?.graphics == .d3dmetal
              && LaunchHealth.current(grownGame, searching.attempts) == (0, false),
              "one not confirmed yet takes the hinted list and starts with the reported way")
        LaunchHealth.reset(grownGame)
        LaunchHealth.reset(fresh)
        LaunchHealth.recordStart(fresh, followed.attempts)
        let again = LaunchHealth.attempts(for: both, profile: nil, hint: d3dMetalHint, game: fresh, preset: .automatic, d3dMetal: true, vulkanLayer: true)
        check(again.attempts == followed.attempts && again.hint == .d3dmetal, "a game started by the hinted list stays on it")
        let ownLayer = LaunchHealth.attempts(for: both, profile: try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "dxvk"}"#.utf8)),
                                             hint: d3dMetalHint, game: fresh, preset: .automatic, d3dMetal: true, vulkanLayer: true)
        check(ownLayer.attempts.first?.graphics == .dxvk && ownLayer.hint == nil, "with a profile's layer there's no hint to follow")
        LaunchHealth.reset(fresh)

        // Under winecx DXVK's Direct3D 9 only gets a device on KosmicKrisp (Engine.vulkanDriver).
        check(ids(GameAnalysis(apis: [.d3d9]), vulkanLayer: false) == ["wined3d"], "winecx without KosmicKrisp: WineD3D only")
        check(ids(GameAnalysis(apis: [.d3d9]), vulkanLayer: false, kosmicKrisp: true) == ["dxvk", "wined3d"],
              "winecx with KosmicKrisp: DXVK first, WineD3D behind it")
        check(ids(GameAnalysis(apis: [.legacy]), vulkanLayer: false, kosmicKrisp: true) == ["dxvk", "wined3d"],
              "older Direct3D on the same ladder")
        check(ids(GameAnalysis(apis: [.d3d9, .d3d11]), vulkanLayer: false, kosmicKrisp: true) == ["dxmt", "dxvk"],
              "a game with DirectX 11 as well stays on its DirectX 11 ladder")
        check(ids(GameAnalysis(apis: [.vulkan]), vulkanLayer: false, kosmicKrisp: true) == ["dxmt"], "Vulkan games: unchanged")

        // MARK: State
        let appID = 990_001
        let app = GameID.steam(appID)
        let ladder = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d11]), profile: nil, d3dMetal: false)
        LaunchHealth.reset(app)
        check(LaunchHealth.current(app, ladder) == (0, false), "starts at the first way")
        LaunchHealth.recordStart(app, ladder)
        check(LaunchHealth.advance(app, ladder), "there is a second way")
        check(LaunchHealth.current(app, ladder) == (1, false), "moved to DXVK")
        // The note says it was handled in plain words; which layer it is shows in the game's options.
        check(LaunchHealth.note(app, ladder) != nil, "a game on another way gets a note")
        LaunchHealth.confirm(app, ladder)
        check(LaunchHealth.current(app, ladder) == (1, true), "DXVK confirmed")
        check(!LaunchHealth.advance(app, ladder) && LaunchHealth.current(app, ladder) == (0, false), "after the last way it starts over")
        let longer = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d11, .d3d12], engine: .unity), profile: nil)
        _ = LaunchHealth.advance(app, ladder)
        check(LaunchHealth.current(app, longer) == (0, false), "a different ladder starts over")
        LaunchHealth.reset(app)
        UserDefaults.standard.set(true, forKey: "health.dxmtFailed.\(app.key)")
        check(LaunchHealth.current(app, ladder).index == 1, "0.2's \"DXMT failed\" carries over")
        check(UserDefaults.standard.object(forKey: "health.dxmtFailed.\(app.key)") == nil, "the old key is gone")
        // D3DMetal added at the end of every DirectX 11 ladder (2.11.2026): what was learned before holds.
        LaunchHealth.reset(app)
        _ = LaunchHealth.advance(app, ladder)
        LaunchHealth.confirm(app, ladder)
        let grown = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d11]), profile: nil, d3dMetal: true)
        check(grown.map(\.id) == ["dxmt", "dxvk", "d3dmetal"] && LaunchHealth.current(app, grown) == (1, true),
              "a ladder that only grew at the end keeps the learned way: DXVK, confirmed")
        check(LaunchHealth.peek(app, grown).map { $0.index == 1 && $0.confirmed } == true, "…also when only looked at")
        check(LaunchHealth.advance(app, grown) && LaunchHealth.current(app, grown) == (2, false), "DXVK failing then moves on to D3DMetal")
        check(ids(GameAnalysis(apis: [.d3d11]), #"{"graphics": "d3dmetal"}"#, d3dMetal: true) == ["d3dmetal", "dxmt", "dxvk"],
              "a profile's D3DMetal for a DirectX 11 game comes once, and DXMT and DXVK still follow")
        LaunchHealth.reset(app)

        // MARK: What a game taught Nightforge (kept under a game ID no store has, removed again)
        let taught = GameID.steam(990_003)
        LearnedFixes.addWinetricks(["vcrun2019", "d3dx9"], for: taught)
        LearnedFixes.addWinetricks(["d3dx9", "xact"], for: taught)
        check(LearnedFixes.winetricks(taught) == ["vcrun2019", "d3dx9", "xact"], "runtimes it needed, each once, in the order found")
        check(LearnedFixes.lastLaunchMark(taught) == nil, "no start noted yet")
        LearnedFixes.setLastLaunch(taught, logMark: 123_456_789_012)
        check(LearnedFixes.lastLaunchMark(taught) == 123_456_789_012, "where its last start begins in the log, past 32 bits too")
        for key in ["learned.winetricks.\(taught.key)", "learned.logMark.\(taught.key)"] { UserDefaults.standard.removeObject(forKey: key) }

        // A start over forgets what was learned (LearnedFixes.forget): kept for good up to 15.11.2026, with no button
        // that took a remedy back. What went is said; the other game's and where the last start begins stay.
        let wrong = GameID.steam(990_004), other = GameID.epic("990005")
        let lessons = StartRecipe.Learned(dllsOff: ["nvapi64", "nvngx"], runtimes: ["vcrun2019"], noAVX: true, steps: ["nvidia-interface", "missing-runtime"])
        LearnedFixes.keep(lessons, for: wrong)
        LearnedFixes.keep(StartRecipe.Learned(dllsOff: ["physxupdateloader"], steps: ["physx-update-loader"]), for: other)
        LearnedFixes.setLastLaunch(wrong, logMark: 77)
        check(LearnedFixes.learned(wrong) == lessons && LearnedFixes.noAVX(wrong) && LearnedFixes.winetricks(wrong) == ["vcrun2019"], "what a game learned is kept")
        check(lessons.summary == "DLLs off nvapi64, nvngx; runtimes vcrun2019; without AVX (nvidia-interface, missing-runtime)"
              && StartRecipe.Learned().summary.isEmpty, "… and can be said in a line: \(lessons.summary)")
        LaunchHealth.reset(wrong)
        check(LearnedFixes.learned(wrong) == lessons, "a layer chosen by hand resets the ways, not what was learned: its starts aren't watched")
        check(LearnedFixes.forget(wrong) == lessons, "a start over says what it forgets")
        check(LearnedFixes.learned(wrong) == StartRecipe.Learned() && !LearnedFixes.noAVX(wrong) && LearnedFixes.winetricks(wrong).isEmpty,
              "… and all of it is gone: DLLs, runtimes, the AVX hint, the rules' names")
        for part in ["dllsOff", "steps", "winetricks", "noAVX"] {
            check(UserDefaults.standard.object(forKey: "learned.\(part).\(wrong.key)") == nil, "no entry is left for \(part)")
        }
        check(LearnedFixes.lastLaunchMark(wrong) == 77, "where its last start begins in the log stays")
        check(LearnedFixes.learned(other).dllsOff == ["physxupdateloader"], "another game's lessons stay")
        check(LearnedFixes.forget(wrong) == StartRecipe.Learned(), "nothing to forget the second time")
        // The recipe of the next start is the way's and the profile's again.
        let afresh = StartRecipe.of(way: LaunchAttempt(graphics: .d3dmetal), learned: LearnedFixes.learned(wrong), profile: nil, d3dMetalEngine: true)
        check(afresh.dllOverrides["nvngx"] != "" && afresh.avx && afresh.steps == nil, "the next start has NVIDIA's interface and AVX back: \(afresh.dllOverrides)")
        LearnedFixes.forget(other)
        UserDefaults.standard.removeObject(forKey: "learned.logMark.\(wrong.key)")
        let dx11 = LaunchAttempt(graphics: .dxvk, arguments: ["-dx11"])
        check(dx11.label == GraphicsLayer.dxvk.label + " -dx11" && dx11.shortLabel == GraphicsLayer.dxvk.shortLabel + " -dx11"
              && LaunchAttempt(graphics: .dxmt).label == GraphicsLayer.dxmt.label, "a way's name says its layer and what's added")

        // MARK: Review from Steam's log
        let steam = FileManager.default.temporaryDirectory.appendingPathComponent("lht-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: steam.appendingPathComponent("logs"), withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        func session(seconds: TimeInterval, startedAt start: Date) {
            let lines = [
                "[\(formatter.string(from: start.addingTimeInterval(2)))] Game process added : AppID \(appID) \"C:\\game.exe\", ProcID 100, IP 0.0.0.0:0",
                "[\(formatter.string(from: start.addingTimeInterval(2 + seconds)))] Game process removed: AppID \(appID) \"C:\\game.exe\", ProcID 100",
            ]
            // Steam writes Windows line ends.
            try? (lines.joined(separator: "\r\n") + "\r\n").write(to: steam.appendingPathComponent("logs/console_log.txt"), atomically: true, encoding: .utf8)
        }
        LaunchHealth.reset(app)
        let now = Date().addingTimeInterval(-300)
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 6, startedAt: now)
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, false), "a 6 s session moves on")
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 600, startedAt: now)
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, true), "a 10 min session confirms")

        // Quit Game in the overlay is the player's end, however short (Sonic Mania on 1.11.).
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 6, startedAt: now)
        check(!LaunchHealth.quitByPlayer(app, since: now), "not quit by the player yet")
        LaunchHealth.playerQuit(app, at: now.addingTimeInterval(8))
        check(LaunchHealth.quitByPlayer(app, since: now), "quit in the overlay 8 s after its start")
        check(!LaunchHealth.quitByPlayer(app, since: now.addingTimeInterval(60)), "that was an earlier start")
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "a 6 s session the player quit: the way stays")
        LaunchHealth.reset(app)
        check(!LaunchHealth.quitByPlayer(app, since: now), "reset forgets it")

        // Closed at its own question – Unity's configuration window, Quit (The Forest on 3.11. went on
        // to DXVK for it): the player's choice, the way stays.
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 6, startedAt: now)
        check(!LaunchHealth.endedAtOwnQuestion(app, since: now), "not ended at a question yet")
        LaunchHealth.endedAtOwnQuestion(app, at: now.addingTimeInterval(7))
        check(LaunchHealth.endedAtOwnQuestion(app, since: now), "ended at its question 7 s after its start")
        check(!LaunchHealth.endedAtOwnQuestion(app, since: now.addingTimeInterval(60)), "that was an earlier start")
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "a 6 s session closed at its own question: the way stays")
        LaunchHealth.reset(app)
        check(!LaunchHealth.endedAtOwnQuestion(app, since: now), "reset forgets it")

        // Back to Nightforge from the curtain (22.12.2026): not judged, neither a failure (a short session) nor a success (a long one).
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 6, startedAt: now)
        check(!LaunchHealth.leftForNightforge(app, since: now), "not left yet")
        LaunchHealth.leftForNightforge(app, at: now.addingTimeInterval(3))
        check(LaunchHealth.leftForNightforge(app, since: now) && !LaunchHealth.leftForNightforge(app, since: now.addingTimeInterval(60)), "left 3 s in; an earlier one doesn't count for a later start")
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "a 6 s session after going back: the way isn't struck")
        LaunchHealth.reset(app)
        check(!LaunchHealth.leftForNightforge(app, since: now), "reset forgets it")
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 400, startedAt: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(4))
        LaunchHealth.leftForNightforge(app, at: now.addingTimeInterval(3))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "a long session after going back: the way isn't confirmed either")
        LaunchHealth.reset(app)

        // The curtain sank, then the player quit through Nightforge a few seconds in (OxyRail on 1.11., started again
        // on DXVK): looked in. Nothing against the way, and no proof of it: the picture may have been black.
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 6, startedAt: now)
        check(!LaunchHealth.showedPicture(app, since: now), "no picture yet")
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(4))
        check(LaunchHealth.showedPicture(app, since: now), "the curtain sank 4 s after its start")
        check(!LaunchHealth.showedPicture(app, since: now.addingTimeInterval(60)), "that was an earlier start's picture")
        LaunchHealth.playerQuit(app, at: now.addingTimeInterval(8))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "quit through Nightforge 4 s after its picture: the way stays, not confirmed")
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(4))
        LaunchHealth.playerQuit(app, at: now.addingTimeInterval(4 + LaunchHealth.briefPicture))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, true), "… a minute after it: the way is confirmed")
        LaunchHealth.reset(app)
        check(!LaunchHealth.showedPicture(app, since: now), "reset forgets the picture")
        // The same end without a quit through Nightforge proves nothing (GTFO, 5.12.2026): the next start takes the next way.
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 18, startedAt: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(4))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, false), "16 s of picture and gone: not confirmed, the next way")
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, false), "that start was judged: a second look changes nothing")
        LaunchHealth.reset(app)
        // A picture that stood: as before, three minutes of running count, less says nothing.
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 600, startedAt: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(20))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, true), "ten minutes with a picture: confirmed")
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 120, startedAt: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(20))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (0, false), "two minutes: neither confirmed nor moved on")
        LaunchHealth.reset(app)
        // A picture that came late and went soon counts as short, however long the game ran before it.
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 200, startedAt: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(188))
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, false), "14 s of picture after three minutes of loading: the next way")
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: now)
        LaunchHealth.pictureShown(app, at: now.addingTimeInterval(-30))
        session(seconds: 6, startedAt: now)
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == (1, false), "a picture from a start before doesn't count: 6 s moves on")
        LaunchHealth.reset(app)
        // Its picture stood still when it was last looked at; Nightforge was gone before the game, or the watch let it go.
        func frozen(_ still: Date?, quit: TimeInterval? = nil, moves: Bool = false, said: Bool = false) -> (index: Int, confirmed: Bool) {
            LaunchHealth.reset(app)
            LaunchHealth.recordStart(app, ladder, at: now)
            session(seconds: 250, startedAt: now)
            LaunchHealth.pictureShown(app, at: now.addingTimeInterval(20))
            if let still { LaunchHealth.noteStill(app, true, since: now, at: still) }
            if moves { LaunchHealth.noteStill(app, false, since: now) }
            if let quit { LaunchHealth.playerQuit(app, at: now.addingTimeInterval(quit)) }
            if said { LaunchHealth.saidNotStarting(app, at: now.addingTimeInterval(quit ?? 0)) }
            LaunchHealth.review(app, ladder, steamRoot: steam)
            return LaunchHealth.current(app, ladder)
        }
        let froze = now.addingTimeInterval(70)
        check(frozen(nil) == (0, true) && frozen(froze) == (0, false), "four minutes of Steam's log prove no way whose picture stood still")
        check(frozen(nil, quit: 200) == (0, true) && frozen(froze, quit: 200) == (1, false), "quit by the player on a picture that stood still: the next way")
        check(frozen(froze, moves: true) == (0, true) && frozen(now.addingTimeInterval(-5)) == (0, true),
              "one that moved again, or stood still in a start before: as any other")
        check(frozen(nil, quit: 200, said: true) == (0, false), "quit at the curtain's \"isn't starting?\": no proof, whatever stood before")
        LaunchHealth.reset(app)
        check(!LaunchHealth.stoodStill(app, since: now), "reset forgets the still picture")

        // MARK: Confirmations from before frames counted (Mafia II's, as it stood in the defaults on 31.10.2026)
        let mafia = GameID.gog("1816059595")
        let d3d9 = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d9]), profile: nil, vulkanLayer: true, kosmicKrisp: false)
        check(d3d9.map(\.id) == ["dxvk", "wined3d"], "DirectX 9 with Nightforge's Vulkan layer: DXVK, then WineD3D")
        check(LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d9]), profile: nil, vulkanLayer: false, kosmicKrisp: false).map(\.id)
              == ["wined3d"],
              "under winecx (no layer, DXVK never gets a device – L4D2, Mafia II): WineD3D only, nothing to move on to")
        // Mafia II's WineD3D start, 1.11.2026: two of DXVK's lines in the shared log ended it and moved it on to DXVK.
        let dxvkLines = "Failed to load ADL library\n[mvk-error] VK_ERROR_FEATURE_NOT_PRESENT: vkCreateDevice(): …\nerr:   DxvkAdapter: Failed to create device\n"
        check(!GameLog.graphicsFailed(in: dxvkLines, layer: .wined3d), "DXVK's failure isn't a WineD3D start failing")
        check(GameLog.graphicsFailed(in: dxvkLines, layer: .dxvk), "on DXVK it is")
        check(!GameLog.graphicsFailed(in: dxvkLines, layer: .dxmt) && !GameLog.graphicsFailed(in: dxvkLines, layer: .d3dmetal),
              "nor on DXMT or D3DMetal")
        UserDefaults.standard.set(Data(#"{"ladder":["dxvk","wined3d"],"confirmed":true,"index":0}"#.utf8), forKey: "launchHealth.gog.1816059595")
        check(LaunchHealth.current(mafia, d3d9) == (0, false), "an old confirmation is checked again at the next start, on the same way")
        check(LaunchHealth.peek(mafia, d3d9).map { $0.confirmed } == false, "and is no \"Runs great\" until then")
        check(LaunchHealth.confirmedWays()[mafia] == nil, "nor a way that ran well for the engine rollback")
        LaunchHealth.confirm(mafia, d3d9)
        check(LaunchHealth.current(mafia, d3d9) == (0, true) && LaunchHealth.confirmedWays()[mafia] == "dxvk", "confirmed anew: it counts")
        LaunchHealth.unconfirm(mafia, d3d9)
        check(LaunchHealth.current(mafia, d3d9) == (0, false), "a confirmed way that ended without a picture: unconfirmed, same way")
        LaunchHealth.confirm(mafia, d3d9)
        check(LaunchHealth.advance(mafia, d3d9) && LaunchHealth.current(mafia, d3d9) == (1, false), "a graphics error: on to WineD3D")
        LaunchHealth.reset(mafia)

        // MARK: A way is proven for what it was started with (step E4)
        let twoGame = GameID.steam(1_426_210)
        let twoWays = [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt, arguments: ["-dx11"])]
        let nothing = StartRecipe.Learned()
        let loaderOn = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"dllOverrides": {"physxupdateloader64": "native,builtin"}}"#.utf8))
        let plainStart = StartRecipe.of(way: twoWays[0], learned: nothing, profile: nil, d3dMetalEngine: true)
        let withLoader = StartRecipe.of(way: twoWays[0], learned: nothing, profile: loaderOn, d3dMetalEngine: true)
        LaunchHealth.reset(twoGame)
        // Confirmed before recipes were kept here, or by Steam's log alone: it holds for whatever it is started with.
        LaunchHealth.confirm(twoGame, twoWays)
        check(LaunchHealth.current(twoGame, twoWays) == (0, true) && LaunchHealth.holds(twoGame, twoWays, for: plainStart)
              && LaunchHealth.holds(twoGame, twoWays, for: withLoader), "a way confirmed without a recipe holds for any start")
        UserDefaults.standard.set(Data(#"{"ladder":["d3dmetal","dxmt -dx11"],"confirmed":true,"proof":2,"index":0}"#.utf8), forKey: "launchHealth.steam.1426210")
        check(LaunchHealth.current(twoGame, twoWays) == (0, true) && LaunchHealth.holds(twoGame, twoWays, for: withLoader),
              "what was saved before 14.11. reads on and keeps its value")
        // Its next good start puts the recipe on record: from then on the proof is that start's.
        LaunchHealth.confirm(twoGame, twoWays, recipe: plainStart)
        check(LaunchHealth.holds(twoGame, twoWays, for: plainStart) && !LaunchHealth.holds(twoGame, twoWays, for: withLoader),
              "confirmed with a recipe: proven for that start, not for one with other DLLs")
        var reordered = plainStart, renamed = plainStart
        reordered.arguments = ["-b", "-a"]
        renamed.steps = ["missing-runtime"]
        var ordered = plainStart
        ordered.arguments = ["-a", "-b"]
        LaunchHealth.confirm(twoGame, twoWays, recipe: ordered)
        check(LaunchHealth.holds(twoGame, twoWays, for: reordered) && !LaunchHealth.holds(twoGame, twoWays, for: plainStart),
              "the same arguments in another order are the same start, other arguments aren't")
        LaunchHealth.confirm(twoGame, twoWays, recipe: plainStart)
        check(LaunchHealth.holds(twoGame, twoWays, for: renamed), "which rule asked for a start doesn't make it another")
        // A confirmation without a recipe (Steam's log, `review`) leaves the one on record.
        LaunchHealth.confirm(twoGame, twoWays)
        check(!LaunchHealth.holds(twoGame, twoWays, for: withLoader), "a later confirmation without a recipe keeps what was proven")
        // Losing the confirmation or moving on takes the recipe along: the next way starts clean.
        LaunchHealth.unconfirm(twoGame, twoWays)
        check(LaunchHealth.current(twoGame, twoWays) == (0, false) && LaunchHealth.holds(twoGame, twoWays, for: withLoader),
              "unconfirmed: nothing proven, nothing to hold against a start")
        LaunchHealth.confirm(twoGame, twoWays, recipe: plainStart)
        LaunchHealth.advance(twoGame, twoWays, to: 1)
        LaunchHealth.confirm(twoGame, twoWays)
        check(LaunchHealth.current(twoGame, twoWays) == (1, true) && LaunchHealth.holds(twoGame, twoWays, for: withLoader),
              "the way before's recipe doesn't stand for the next way")
        LaunchHealth.confirm(twoGame, twoWays, recipe: plainStart)
        _ = LaunchHealth.advance(twoGame, twoWays)
        LaunchHealth.confirm(twoGame, twoWays)
        check(LaunchHealth.holds(twoGame, twoWays, for: withLoader), "nor after the list started over")
        LaunchHealth.reset(twoGame)

        // The detection of Unity's Reflex module leaves a way that carries alone (StartRecipe.ahead with the Reflex rule), and so
        // does the app's own remedy for Apple's nvapi64 under winecx (StartRecipe.appleNVAPI), which comes with it here.
        let sandrock = GameID.steam(1_084_600)
        let sandrockWays = [LaunchAttempt(graphics: .dxmt), LaunchAttempt(graphics: .dxvk)]
        let reflexRule = WayRules.builtIn.rules.first { $0.id == "reflex-module" }!
        func aheadFor(_ layer: GraphicsLayer) -> StartRecipe.Ahead {
            let proven = LaunchHealth.provenWith(sandrock, sandrockWays, way: LaunchAttempt(graphics: layer).id)
            return StartRecipe.ahead(rules: [reflexRule], layer: layer, d3dMetalEngine: true, handsOff: false, profile: nil,
                                     proven: proven.counts, provenRecipe: proven.recipe)
        }
        func reflexFor(_ layer: GraphicsLayer) -> Bool { !aheadFor(layer).applied.isEmpty }
        let sandrockPlain = StartRecipe.of(way: sandrockWays[0], learned: nothing, profile: nil, d3dMetalEngine: true)
        LaunchHealth.reset(sandrock)
        check(reflexFor(.dxmt) && aheadFor(.dxmt).applied.map(\.rule) == ["apple-nvapi", "reflex-module"], "a game never started: the detection applies")
        LaunchHealth.confirm(sandrock, sandrockWays, recipe: sandrockPlain)
        check(LaunchHealth.provenWith(sandrock, sandrockWays, way: "dxmt").counts && !reflexFor(.dxmt), "confirmed on DXMT with nvapi64 loaded: the detection stays out")
        let startsAs = StartRecipe.of(way: sandrockWays[0], learned: nothing, profile: nil, d3dMetalEngine: true, ahead: aheadFor(.dxmt))
        check(LaunchHealth.holds(sandrock, sandrockWays, for: startsAs), "… so its proof still holds for the start: no recipeChanged, no new watch")
        check(reflexFor(.dxvk), "… DXVK chosen by hand beside it isn't the way that was proven: the detection applies there")
        let sandrockAhead = StartRecipe.of(way: sandrockWays[0], learned: nothing, profile: nil, d3dMetalEngine: true,
                                           ahead: StartRecipe.ahead(rules: [reflexRule], layer: .dxmt, d3dMetalEngine: true, handsOff: false,
                                                                    profile: nil, proven: false, provenRecipe: nil))
        LaunchHealth.confirm(sandrock, sandrockWays, recipe: sandrockAhead)
        check(reflexFor(.dxmt) && LaunchHealth.holds(sandrock, sandrockWays, for: StartRecipe.of(way: sandrockWays[0], learned: nothing, profile: nil, d3dMetalEngine: true, ahead: aheadFor(.dxmt))),
              "confirmed with both out: the next start is that recipe again, held")
        LaunchHealth.reset(sandrock)
        LaunchHealth.confirm(sandrock, sandrockWays)
        check(!reflexFor(.dxmt), "confirmed without a recipe on record: the detection stays out")
        UserDefaults.standard.set(Data(#"{"ladder":["dxmt","dxvk"],"confirmed":false,"proof":2,"index":0,"stood":true}"#.utf8), forKey: "launchHealth.steam.1084600")
        check(LaunchHealth.provenWith(sandrock, sandrockWays, way: "dxmt").counts && !reflexFor(.dxmt),
              "a way that was proven until its recipe changed (recipeChanged) counts as one that ran: no new change")
        LaunchHealth.reset(sandrock)

        // Deliver Us Mars, 22.12.2026: proven on D3DMetal, chosen by hand on DXMT. D3DMetal's proof kept the remedy away from
        // DXMT, Apple's nvapi64 was loaded and the game hung at "Initializing Streamline"; with it out the picture came in 7 s.
        let mars = GameID.epic("mars-test")
        let marsWays = [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt, arguments: ["-dx11"]),
                        LaunchAttempt(graphics: .dxvk, arguments: ["-dx11"])]
        func marsRemedies(_ way: LaunchAttempt) -> [String] {
            let proven = LaunchHealth.provenWith(mars, marsWays, way: way.id)
            return StartRecipe.ahead(rules: [], layer: way.graphics, d3dMetalEngine: true, handsOff: false, profile: nil,
                                     proven: proven.counts, provenRecipe: proven.recipe).applied.map(\.rule)
        }
        LaunchHealth.reset(mars)
        LaunchHealth.confirm(mars, marsWays, recipe: StartRecipe.of(way: marsWays[0], learned: nothing, profile: nil, d3dMetalEngine: true))
        check(LaunchHealth.provenWith(mars, marsWays, way: "d3dmetal").counts && marsRemedies(marsWays[0]).isEmpty,
              "proven on D3DMetal: that way counts and stays as it is")
        check(!LaunchHealth.provenWith(mars, marsWays, way: "dxmt -dx11").counts && marsRemedies(marsWays[1]) == ["apple-nvapi"]
              && marsRemedies(marsWays[2]) == ["apple-nvapi"], "DXMT or DXVK chosen by hand beside it: Apple's nvapi64 stays out")
        check(LaunchHealth.current(mars, marsWays) == (0, true), "… and D3DMetal's proof is untouched by asking")
        check(!LaunchHealth.provenWith(mars, [], way: "dxmt").counts, "no list of ways: nothing is proven")
        LaunchHealth.reset(mars)

        // A way confirmed without a recipe takes one at its next start: what the record says it worked with, else
        // that start's own. It Takes Two, 15.11.: proven long before, started with a profile that changed its DLLs.
        LaunchHealth.confirm(twoGame, twoWays)
        LaunchHealth.adoptRecipe(twoGame, twoWays, recorded: plainStart, starting: withLoader)
        check(!LaunchHealth.holds(twoGame, twoWays, for: withLoader) && LaunchHealth.holds(twoGame, twoWays, for: plainStart),
              "the record's recipe: a start with other DLLs isn't proven")
        LaunchHealth.reset(twoGame)
        LaunchHealth.confirm(twoGame, twoWays)
        LaunchHealth.adoptRecipe(twoGame, twoWays, recorded: nil, starting: withLoader)
        check(LaunchHealth.holds(twoGame, twoWays, for: withLoader) && !LaunchHealth.holds(twoGame, twoWays, for: plainStart),
              "none on record: this start's, and from the next start on a change counts")
        LaunchHealth.adoptRecipe(twoGame, twoWays, recorded: plainStart, starting: plainStart)
        check(LaunchHealth.holds(twoGame, twoWays, for: withLoader), "a recipe on record already stays")
        LaunchHealth.reset(twoGame)
        LaunchHealth.recordStart(twoGame, twoWays)
        LaunchHealth.adoptRecipe(twoGame, twoWays, recorded: nil, starting: plainStart)
        LaunchHealth.confirm(twoGame, twoWays)
        check(LaunchHealth.holds(twoGame, twoWays, for: withLoader), "a way not confirmed takes none: its proof comes with its picture")
        LaunchHealth.reset(twoGame)

        // MARK: A confirmed way loses its confirmation only on evidence
        // The player quits after 20 s (OxyRail after 22 s) on a layer that logs no frames.
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: false, shortEndsBefore: 0) == .keep,
              "one short start without a picture: kept")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: false, shortEndsBefore: 1) == .unconfirm,
              "the second in a row: unconfirmed")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: true, pictureFor: LaunchHealth.briefPicture,
                                    playerQuit: true, shortEndsBefore: 1) == .confirm,
              "one that drew for a minute and was quit through Nightforge: confirmed, the count starts over")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: true, drew: false, shortEndsBefore: 0) == .unconfirm,
              "a crash in the log: unconfirmed")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: true, crashed: false, drew: false, shortEndsBefore: 0) == .nextWay,
              "a graphics error: the next way")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: false, shortEndsBefore: 0) == .nextWay,
              "a way not confirmed yet without a picture moves on, as before")
        // ABZU, 10.11.2026: a proven way ended before Direct3D now and then; the next start had a picture.
        let first = LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: false, shortEndsBefore: 0)
        check(LaunchHealth.startsAgainQuietly(first, alreadyAgain: false, ownLauncher: false, antiCheat: false),
              "a proven way that ended early with nothing against it starts once more")
        check(!LaunchHealth.startsAgainQuietly(first, alreadyAgain: true, ownLauncher: false, antiCheat: false),
              "once only")
        let second = LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: false, shortEndsBefore: 1)
        check(!LaunchHealth.startsAgainQuietly(second, alreadyAgain: false, ownLauncher: false, antiCheat: false),
              "the second short end in a row unconfirms instead")
        check(!LaunchHealth.startsAgainQuietly(first, alreadyAgain: false, ownLauncher: true, antiCheat: false),
              "not for a game that hands over to a launcher of its own: a second copy")
        check(!LaunchHealth.startsAgainQuietly(first, alreadyAgain: false, ownLauncher: false, antiCheat: true),
              "nor for one with an anti-cheat")
        for outcome in [LaunchHealth.Outcome.confirm, .unconfirm, .nextWay, .nextStart] {
            check(!LaunchHealth.startsAgainQuietly(outcome, alreadyAgain: false, ownLauncher: false, antiCheat: false),
                  "a picture, a crash or a graphics error: no quiet second start (\(outcome))")
        }
        // A picture – the curtain sank, or frame lines in the log – then the end soon after (GTFO, 5.12.2026).
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, shortEndsBefore: 0) == .nextStart,
              "a way not confirmed yet that showed a picture and ended: not confirmed, no start again by itself")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: true, drew: true, shortEndsBefore: 0) == .nextStart,
              "a crash after the picture: the same")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: true, crashed: false, drew: true, shortEndsBefore: 0) == .nextWay,
              "a graphics error still moves on, picture or not")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: true, drew: false, shortEndsBefore: 0) == .nextWay,
              "a crash without a picture moves on, as before")

        // MARK: An end soon after the picture (GTFO, 5.12.2026)
        let gtfo = GameID.steam(990_020)
        let gtfoWays = [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt), LaunchAttempt(graphics: .dxvk)]
        // Its first way, 14 s of picture, gone, nothing in any log.
        check(14 < LaunchHealth.briefPicture
              && LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 14, shortEndsBefore: 0) == .nextStart,
              "14 s of picture and gone: not confirmed")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: LaunchHealth.briefPicture,
                                    shortEndsBefore: 0) == .confirm, "a picture that stood a minute counts as before")
        // OxyRail: the player quit through Nightforge.
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 5, playerQuit: true,
                                    shortEndsBefore: 0) == .keep, "quit through Nightforge a few seconds in: nothing against the way, and no proof")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: false, playerQuit: true, shortEndsBefore: 0) == .keep,
              "quit before any picture: nothing learned")
        LaunchHealth.reset(gtfo)
        LaunchHealth.recordStart(gtfo, gtfoWays)
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .next(1) && LaunchHealth.current(gtfo, gtfoWays) == (1, false),
              "the next start takes the next way")
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .ignored && LaunchHealth.current(gtfo, gtfoWays) == (1, false),
              "the same end seen twice moves once")
        // The next way ends so too – back to the first with a picture; the third has its start before the game stays there.
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "dxmt") == .back(0) && LaunchHealth.current(gtfo, gtfoWays) == (0, false),
              "a second way ending so: back to the first that showed a picture")
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .next(2) && LaunchHealth.current(gtfo, gtfoWays) == (2, false),
              "ends so again there: the way that had no start yet")
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "dxvk") == .back(0)
              && LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .stays && LaunchHealth.current(gtfo, gtfoWays) == (0, false),
              "every way tried: it stays on the first that showed a picture")
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .next(1), "the second such end in a row begins the round again")
        LaunchHealth.reset(gtfo)
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal", stillPicture: true) == .next(1)
              && LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "dxmt", crashReport: true) == .next(2)
              && LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "dxvk", crashReport: true) == .next(0),
              "with evidence against each: one after the other, none to go back to, and round again")
        LaunchHealth.reset(gtfo)
        // … until it stands: confirmed, and what was tried is forgotten.
        LaunchHealth.confirm(gtfo, gtfoWays)
        // A confirmed way: one short end takes nothing back, two in a row unconfirm it, the third moves on – which is
        // how a way confirmed wrongly before 5.12.2026 is caught.
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .counted && LaunchHealth.current(gtfo, gtfoWays) == (0, true)
              && LaunchHealth.shortEnds(gtfo, gtfoWays) == 1, "one short end of a confirmed way: counted, nothing taken back")
        LaunchHealth.noteStart(gtfo, gtfoWays, short: false)
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .counted, "a start that stood in between starts the count over")
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .unconfirmed && LaunchHealth.current(gtfo, gtfoWays) == (0, false),
              "the second in a row: not confirmed any more, watched again on the same way")
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .next(1), "the next one moves on")
        // The next way fails without a picture, and the one after it too: back to the way that showed one.
        LaunchHealth.reset(gtfo)
        _ = LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal")
        check(LaunchHealth.advance(gtfo, gtfoWays) && LaunchHealth.current(gtfo, gtfoWays).index == 2
              && LaunchHealth.picturedWay(gtfo, gtfoWays) == 0, "DXMT without a picture: on to DXVK, D3DMetal remembered")
        check(!LaunchHealth.advance(gtfo, gtfoWays) && LaunchHealth.current(gtfo, gtfoWays) == (0, false),
              "none left: back to the way that showed a picture")
        check(LaunchHealth.advance(gtfo, gtfoWays) && LaunchHealth.current(gtfo, gtfoWays).index == 1
              && LaunchHealth.picturedWay(gtfo, gtfoWays) == nil, "once it fails without one itself, it's no way back to")
        // No way after it: one before it that had no start yet (the first had its, `advance`).
        LaunchHealth.reset(gtfo)
        LaunchHealth.advance(gtfo, gtfoWays, to: 2)
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "dxvk") == .next(1) && LaunchHealth.current(gtfo, gtfoWays) == (1, false),
              "none after it: the one before it without a start")
        LaunchHealth.reset(gtfo)
        check(LaunchHealth.endedBriefly(gtfo, Array(gtfoWays.prefix(1)), way: "d3dmetal") == .stays, "a game with one way stays on it")

        // MARK: An end soon after the picture with the player at the controls (God of War Ragnarök, 24.12.2026)
        // Proven on D3DMetal, looked into and left through its own menu twice within five minutes, 85 s and 58 s after Play:
        // "a second time in a row: its way isn't proven any more". Nightforge can't see such an end, but it sees the hands.
        func briefAtIt(_ way: String = "d3dmetal", _ ways: [LaunchAttempt]? = nil) -> LaunchHealth.BriefEnd {
            LaunchHealth.endedBriefly(gtfo, ways ?? gtfoWays, way: way, playerAtIt: true)
        }
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        check(briefAtIt() == .counted && briefAtIt() == .counted && LaunchHealth.current(gtfo, gtfoWays) == (0, true),
              "left through the game's menu twice in a row, the hands at the controls: its proven way stays proven")
        check(briefAtIt() == .counted && LaunchHealth.current(gtfo, gtfoWays) == (0, true) && LaunchHealth.shortEnds(gtfo, gtfoWays) == 3,
              "a third time too, and each is counted")
        check(LaunchHealth.playersEnds == 4 && briefAtIt() == .unconfirmed && LaunchHealth.current(gtfo, gtfoWays) == (0, false),
              "the fourth in a row takes the proof: a game that goes by itself while the player skips its intro looks the same")
        check(briefAtIt() == .next(1), "… and from there it is a way like any other: the next start takes the next one")
        // A start whose picture stood in between starts the count over, as without the hands.
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        _ = (briefAtIt(), briefAtIt(), briefAtIt())
        LaunchHealth.confirm(gtfo, gtfoWays)
        check(briefAtIt() == .counted && LaunchHealth.shortEnds(gtfo, gtfoWays) == 1, "a start that stood in between: counted from one again")
        // Nobody at the controls: as before, the second in a row – also right after ends that had the player's hands.
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal") == .unconfirmed && LaunchHealth.current(gtfo, gtfoWays) == (0, false),
              "the next one with nobody at the controls is the second in a row: not proven any more")
        // What is the way's own stays so, whatever the hands did.
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal", crashReport: true, playerAtIt: true) == .unconfirmed,
              "a crash report after the picture takes the proof at once, the player at the controls or not")
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        check(LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal", stillPicture: true, playerAtIt: true) == .unconfirmed,
              "… and so does a picture that stood still")
        // A way not proven gains nothing by it: GTFO's 14 s looked the same with a player skipping its intro.
        LaunchHealth.reset(gtfo)
        LaunchHealth.recordStart(gtfo, gtfoWays)
        check(briefAtIt() == .next(1) && LaunchHealth.current(gtfo, gtfoWays) == (1, false),
              "a way not proven yet: the next start takes the next way, hands or not")
        // A way proven until its recipe changed is judged as a proven one (`counts`).
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        LaunchHealth.recipeChanged(gtfo, gtfoWays)
        check(briefAtIt() == .counted && briefAtIt() == .counted && LaunchHealth.counts(gtfo, gtfoWays) && LaunchHealth.current(gtfo, gtfoWays).index == 0,
              "proven until its recipe changed, left twice by the player: it keeps its place and its standing")
        // A game with one way (God of War Ragnarök has D3DMetal alone).
        LaunchHealth.reset(gtfo)
        let oneWay = Array(gtfoWays.prefix(1))
        LaunchHealth.confirm(gtfo, oneWay)
        check(briefAtIt("d3dmetal", oneWay) == .counted && briefAtIt("d3dmetal", oneWay) == .counted && LaunchHealth.current(gtfo, oneWay) == (0, true),
              "God of War Ragnarök's two short looks: still proven")
        LaunchHealth.reset(gtfo)
        // The decision itself.
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: true, pictureFor: 25, playerAtIt: true,
                                    shortEndsBefore: 1) == .keep
              && LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: true, pictureFor: 25, playerAtIt: true,
                                       shortEndsBefore: 3) == .unconfirm
              && LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: true, pictureFor: 25, shortEndsBefore: 1) == .unconfirm,
              "earlyEnd: four in a row with the player at the controls, two without")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: false, playerAtIt: true, shortEndsBefore: 1) == .unconfirm
              && LaunchHealth.earlyEnd(trusted: true, graphicsFailed: true, crashed: false, drew: true, pictureFor: 25, playerAtIt: true,
                                       shortEndsBefore: 0) == .nextWay
              && LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 25, playerAtIt: true,
                                       shortEndsBefore: 0) == .nextStart,
              "earlyEnd: the hands excuse no end without a picture, no graphics error and no way that isn't proven")

        // MARK: The player's hands while the picture stands (HandsWatch)
        let handsStart = Date(timeIntervalSince1970: 1_800_000_000), handsPicture = handsStart.addingTimeInterval(30)
        func handsAt(_ seconds: TimeInterval) -> Date { handsStart.addingTimeInterval(seconds) }
        var hands = HandsWatch()
        check(!hands.atControls(since: handsPicture) && !hands.atControls(since: nil), "no look yet, or no picture: nobody at the controls")
        hands.look(at: handsAt(20), idle: 21, gone: false)   // the Play itself, a second before the start
        hands.look(at: handsAt(35), idle: 36, gone: false)
        check(!hands.atControls(since: handsPicture), "the press on Play, before the picture: not at the controls while it stood")
        hands.look(at: handsAt(40), idle: 2, gone: false)
        check(hands.atControls(since: handsPicture) && hands.lastUse == handsAt(38), "a key 8 s after the picture")
        hands.look(at: handsAt(45), idle: 7, gone: false)
        hands.look(at: handsAt(300), idle: .infinity, gone: false)
        check(hands.lastUse == handsAt(38), "an older or an unknown use changes nothing")
        // ⌘Q with no key before it: the game is gone at the next look, which still takes that use.
        var ownQuit = HandsWatch()
        ownQuit.look(at: handsAt(40), idle: 60, gone: false)
        ownQuit.look(at: handsAt(45), idle: 2, gone: true)
        check(ownQuit.atControls(since: handsPicture) && ownQuit.lastUse == handsAt(43), "the first look that misses the game takes the use that may have ended it")
        // The game went by itself, the player's hands off; back in Nightforge they press a button.
        var alone = HandsWatch()
        alone.look(at: handsAt(40), idle: 60, gone: false)
        alone.look(at: handsAt(45), idle: 65, gone: true)
        alone.look(at: handsAt(50), idle: 1, gone: true)
        alone.look(at: handsAt(55), idle: 2, gone: true)
        check(!alone.atControls(since: handsPicture), "what the hands do once the game is gone for two looks is Nightforge's, not the game's")
        // A launcher handing over: gone for a look, back, and the count of missed looks starts over.
        var handOver = HandsWatch()
        handOver.look(at: handsAt(40), idle: 60, gone: true)
        handOver.look(at: handsAt(45), idle: 65, gone: true)
        handOver.look(at: handsAt(50), idle: 70, gone: false)
        handOver.look(at: handsAt(55), idle: 1, gone: false)
        check(handOver.atControls(since: handsPicture), "seen again after a gap: its looks count again")

        // MARK: The Mac asleep during the watch (SleepWatch)
        func night(_ looks: [(wall: TimeInterval, awake: TimeInterval, running: Bool, picture: Bool)]) -> SleepWatch {
            var watch = SleepWatch()
            for look in looks { watch.look(at: handsAt(look.wall), awake: 1000 + look.awake, running: look.running, picture: look.picture) }
            return watch
        }
        let awake = night([(5, 5, true, false), (10, 10, true, true), (27, 27, true, true)])
        check(awake.slept == 0 && awake.underPicture == 0 && !awake.hidesEnd, "awake all the time: nothing taken off, a slow look isn't a nap")
        let lid = night([(5, 5, true, false), (10, 10, true, true), (310, 15, true, true)])
        check(lid.slept == 295 && lid.underPicture == 295 && !lid.hidesEnd, "lid shut for five minutes, the game goes on: none of it is running time or the picture's")
        let early = night([(5, 5, true, false), (305, 10, true, false), (310, 15, true, true)])
        check(early.slept == 295 && early.underPicture == 0, "asleep before the picture: only off its running time")
        let away = night([(5, 5, true, true), (305, 10, false, true), (310, 15, false, true)])
        check(away.hidesEnd && away.underPicture == 0, "gone when the Mac woke: its end isn't judged")
        let later = night([(5, 5, true, true), (305, 10, false, true), (310, 15, true, true), (315, 20, false, true), (320, 25, false, true)])
        check(!later.hidesEnd && later.slept == 295, "seen again after the nap and gone later: judged as ever")

        // MARK: Ways the cause of a failed start rules out
        // Guardians of the Galaxy, 22.12.2026: DXMT failed for want of DirectX 12, D3DMetal ran, the player left after 58 s –
        // and the next start was to be DXVK's.
        let guardians = GameID.steam(1_088_850)
        let guardiansWays = [LaunchAttempt(graphics: .dxmt), LaunchAttempt(graphics: .dxvk), LaunchAttempt(graphics: .d3dmetal)]
        func at() -> Int { LaunchHealth.current(guardians, guardiansWays).index }
        func brief(_ way: String, crash: Bool = false) -> LaunchHealth.BriefEnd {
            LaunchHealth.endedBriefly(guardians, guardiansWays, way: way, crashReport: crash)
        }
        LaunchHealth.reset(guardians)
        LaunchHealth.advance(guardians, guardiansWays, to: 2)
        check(brief("d3dmetal") == .next(1), "nothing known against DXVK: it gets its start, as before")
        for crash in [false, true] {
            LaunchHealth.reset(guardians)
            LaunchHealth.advance(guardians, guardiansWays, to: 2, ruledOut: [0, 1])
            check((1..<LaunchHealth.doubt).allSatisfy { _ in brief("d3dmetal", crash: crash) == .stays && at() == 2 },
                  "ruled out: the game stays where it drew\(crash ? ", crash report or not" : "")")
            check(brief("d3dmetal", crash: crash) == .next(1) && at() == 1, "the \(LaunchHealth.doubt)th in a row: the way that never had a start gets one")
            LaunchHealth.advance(guardians, guardiansWays, to: 2, ruledOut: [0, 1])
            check(brief("d3dmetal", crash: crash) == .stays, "… and once that failed for the same cause, the count begins again")
        }
        // Proven in between, and then two that end soon: the cause still holds.
        LaunchHealth.confirm(guardians, guardiansWays)
        check(brief("d3dmetal") == .counted && brief("d3dmetal") == .unconfirmed && brief("d3dmetal") == .stays && at() == 2, "a proof in between doesn't forget the cause")
        // A way that draws isn't ruled out, whatever was read.
        LaunchHealth.reset(guardians)
        LaunchHealth.advance(guardians, guardiansWays, to: 1, ruledOut: [0, 1])
        check(brief("dxvk") == .next(2) && brief("d3dmetal") == .back(1) && brief("dxvk") == .stays && brief("dxvk") == .next(2),
              "one that drew all the same: the cause was read wrongly, and the wandering is the one of any game")
        LaunchHealth.reset(guardians)
        check(brief("dxmt") == .next(1), "DXMT drew …")
        LaunchHealth.advance(guardians, guardiansWays, to: 2, ruledOut: [0, 1])
        check(brief("d3dmetal") == .back(0), "… and stays one to go back to after DXVK's failure")
        LaunchHealth.reset(guardians)
        _ = brief("dxmt")
        LaunchHealth.advance(guardians, guardiansWays, to: 2, ruledOut: [0, 1])
        LaunchHealth.confirm(guardians, guardiansWays)
        check(brief("d3dmetal") == .counted && brief("d3dmetal") == .unconfirmed && brief("d3dmetal") == .next(0),
              "… a cause that would rule out a way that drew rules out nothing, after D3DMetal's proof either")
        // Seen on the way ruled out itself: proven there, or only drawn.
        LaunchHealth.reset(guardians)
        LaunchHealth.advance(guardians, guardiansWays, to: 1, ruledOut: [0, 1])
        LaunchHealth.confirm(guardians, guardiansWays)
        check(brief("dxvk") == .counted && brief("dxvk") == .unconfirmed && brief("dxvk") == .next(2) && brief("d3dmetal") == .back(1)
              && brief("dxvk") == .next(0), "proven on a way ruled out: DXMT isn't any more either")
        let four = guardiansWays + [LaunchAttempt(graphics: .wined3d)]
        LaunchHealth.reset(guardians)
        LaunchHealth.advance(guardians, four, to: 1, ruledOut: [0, 1, 3])
        check(LaunchHealth.endedBriefly(guardians, four, way: "dxvk") == .next(2) && LaunchHealth.endedBriefly(guardians, four, way: "d3dmetal") == .back(1)
              && LaunchHealth.endedBriefly(guardians, four, way: "dxvk") == .next(3), "drawn on a way ruled out: Wine's own Direct3D isn't any more either")
        check(LaunchHealth.doubt == 4, "a player who looks in three times running stays on the way that runs")
        // Some ruled out, one open: that one, and the round goes on among the open ones.
        LaunchHealth.reset(guardians)
        LaunchHealth.advance(guardians, guardiansWays, to: 2, ruledOut: [0])
        check(brief("d3dmetal") == .next(1), "only the way ruled out is passed over")
        // Without a picture every way counts, as before.
        LaunchHealth.reset(guardians)
        LaunchHealth.advance(guardians, guardiansWays, to: 2, ruledOut: [0, 1])
        check(!LaunchHealth.advance(guardians, guardiansWays) && at() == 0, "the player says it didn't start: round to the first")
        check(brief("dxmt") == .next(1), "… and nothing is ruled out any more")
        // What was saved before 22.12.2026 knows nothing of it and is read as it was.
        UserDefaults.standard.set(Data(#"{"confirmed":false,"tried":[0],"ladder":["dxmt","dxvk","d3dmetal"],"index":2}"#.utf8), forKey: "launchHealth.\(guardians.key)")
        check(at() == 2 && brief("d3dmetal") == .next(1), "a state without it")
        // Within one Play: the finding's own word, a way before this one on the ladder too.
        let firstWays = [LaunchAttempt(graphics: .d3dmetal), LaunchAttempt(graphics: .dxmt), LaunchAttempt(graphics: .dxvk)]
        func inPlay(_ started: [String], _ next: NextStart.Step, _ out: [Int], locked: Bool = false) -> NextStart.Step {
            LaunchHealth.within(started, next: next, guardians, firstWays, ruledOut: out, locked: locked)
        }
        LaunchHealth.reset(guardians)
        check(inPlay(["dxmt"], .way(2, why: "needs-d3d12"), [1, 2]) == .way(0, why: nil), "DXMT's box: to D3DMetal before it, not to DXVK")
        check(inPlay(["dxmt"], .giveUp, [1, 2]) == .way(0, why: nil), "… nor to the end")
        check(inPlay(["d3dmetal", "dxmt"], .way(2, why: "needs-d3d12"), [1, 2]) == .way(2, why: "needs-d3d12"), "D3DMetal had its start in this Play: DXVK after all, as before")
        check(inPlay(["dxmt"], .way(2, why: nil), []) == .way(2, why: nil), "nothing ruled out: as before")
        check(inPlay(["dxmt"], .way(2, why: nil), [1, 2], locked: true) == .way(2, why: nil), "a game whose way never changes: nothing picked for it")
        LaunchHealth.reset(guardians)

        // MARK: A start that never came to a picture, past its first seconds
        LaunchHealth.reset(gtfo)
        let asked = Date()
        LaunchHealth.saidNotStarting(gtfo, at: asked)
        check(LaunchHealth.saidNotStarting(gtfo, since: asked.addingTimeInterval(-60)) && !LaunchHealth.saidNotStarting(gtfo, since: asked.addingTimeInterval(1)),
              "the player's word at the curtain holds for that start")
        check(LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: "dxmt") == .ignored
              && LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: "d3dmetal", locked: true) == .stays
              && LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: "d3dmetal") == .next(1), "a way not proven: the next one")
        LaunchHealth.reset(gtfo)
        LaunchHealth.advance(gtfo, gtfoWays, to: 2)
        check(LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: "dxvk") == .next(1), "past the last one: the one the diagnosis passed over")
        LaunchHealth.confirm(gtfo, gtfoWays)
        check(LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: "dxmt") == .counted && LaunchHealth.current(gtfo, gtfoWays) == (1, true)
              && LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: "dxmt") == .unconfirmed && LaunchHealth.current(gtfo, gtfoWays) == (1, false),
              "a proven one: the second in a row takes its proof, not its place")
        LaunchHealth.reset(gtfo)
        check(!LaunchHealth.saidNotStarting(gtfo, since: asked.addingTimeInterval(-60)), "reset forgets it")
        // The same word with the game still at work, as far as anyone saw: on a way not proven the second in a row counts.
        func notStarting(at date: Date) -> LaunchHealth.BriefEnd {
            LaunchHealth.saidNotStarting(gtfo, at: date)
            return LaunchHealth.endedWithoutPicture(gtfo, gtfoWays, way: gtfoWays[LaunchHealth.current(gtfo, gtfoWays).index].id, stillWorking: true)
        }
        check(notStarting(at: asked) == .counted && LaunchHealth.current(gtfo, gtfoWays) == (0, false), "\"isn't starting\" once, at work: the way stays")
        check(notStarting(at: asked.addingTimeInterval(300)) == .next(1), "the second in a row: the next way")
        check(notStarting(at: asked.addingTimeInterval(600)) == .counted, "which has a first time of its own")
        LaunchHealth.pictureShown(gtfo, at: asked.addingTimeInterval(700))
        check(notStarting(at: asked.addingTimeInterval(900)) == .counted && notStarting(at: asked.addingTimeInterval(1200)) == .next(2),
              "a picture in between starts it over")
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        check(notStarting(at: asked) == .counted && notStarting(at: asked.addingTimeInterval(300)) == .unconfirmed
              && notStarting(at: asked.addingTimeInterval(600)) == .next(1), "a proven way keeps its rule: noted, its proof, its place")

        // MARK: A way that was proven until its recipe changed
        LaunchHealth.reset(gtfo)
        check(!LaunchHealth.counts(gtfo, gtfoWays), "a new way doesn't count")
        LaunchHealth.confirm(gtfo, gtfoWays)
        LaunchHealth.recipeChanged(gtfo, gtfoWays)
        check(LaunchHealth.current(gtfo, gtfoWays) == (0, false) && LaunchHealth.counts(gtfo, gtfoWays), "after a new recipe: not proven, but it counts")
        func quitStill() -> LaunchHealth.BriefEnd {
            LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "d3dmetal", stillPicture: !LaunchHealth.counts(gtfo, gtfoWays))
        }
        check(quitStill() == .counted && LaunchHealth.current(gtfo, gtfoWays).index == 0, "quit on a picture that stood still: once, it stays")
        check(quitStill() == .unconfirmed && quitStill() == .next(1), "the second takes its standing, the third its place")

        // MARK: A start of an earlier way proves nothing for the one now
        LaunchHealth.reset(gtfo)
        LaunchHealth.advance(gtfo, gtfoWays, to: 1)
        LaunchHealth.confirm(gtfo, gtfoWays, way: "d3dmetal")
        check(LaunchHealth.current(gtfo, gtfoWays) == (1, false), "the watch of a start on another way confirms nothing")
        LaunchHealth.confirm(gtfo, gtfoWays, way: "dxmt")
        check(LaunchHealth.current(gtfo, gtfoWays) == (1, true), "… of one on this way does")
        LaunchHealth.reset(gtfo)

        // MARK: What an end through Nightforge says
        func quit(_ pictureFor: TimeInterval?, crash: Bool = false, still: Bool = false, said: Bool = false) -> LaunchHealth.QuitEnd {
            LaunchHealth.quitEnd(showedPicture: pictureFor != nil, pictureFor: pictureFor, crashReport: crash, standsStill: still, saidNotStarting: said)
        }
        check(quit(10) == .nothing && quit(59) == .nothing && quit(60) == .confirm, "its picture proves the way once it stood a minute")
        check(quit(600, crash: true) == .crashed && quit(600, still: true) == .stoodStill, "a crash report or a picture standing still: no proof")
        check(quit(600, said: true) == .nothing && quit(600, still: true, said: true) == .stoodStill, "nor one quit at the curtain's question")
        check(quit(nil) == .nothing && quit(nil, said: true) == .notStarted, "without a picture only the player's word at the curtain counts")
        func watched(_ verdict: LaunchHealth.Verdict, running: Bool? = nil, stands: Bool = false, byPlayer: Bool = false, stood: TimeInterval? = nil,
                     ranFor: TimeInterval = 50) -> LaunchHealth.Watched {
            LaunchHealth.watched(verdict, running: running ?? (verdict != .ended), still: .none, standsStill: stands, byPlayer: byPlayer, stood: stood,
                                 ranFor: ranFor, atOwnQuestion: false)
        }
        check(watched(.working, stood: 200) == .confirm && watched(.working, stands: true, stood: 200) == .goOn, "nothing is confirmed while its picture stands still")
        check(watched(.ended) == .endedWithoutPicture && watched(.ended, ranFor: 200) == .ended && watched(.ended, stood: 14) == .brief
              && watched(.ended, stood: 70) == .ended, "ended soon without a picture, later, right after one, after one that stood")
        // Frames logged before say "working" for good (`verdict`): gone with its picture standing still, the watch ends all the same.
        check(LaunchHealth.verdict(drewFrames: true, showedPicture: true, running: false, ranFor: 100, pictureFor: 80) == .working,
              "frames and a picture that stood: working, also once it's gone")
        check(watched(.working, running: false, stands: true, byPlayer: true, stood: 80) == .quit
              && watched(.working, running: false, stands: true, stood: 80) == .ended
              && watched(.working, running: false, stands: true, stood: 40) == .brief, "gone with its picture standing still: an end, no proof, and no more looks")
        check(watched(.working, running: false, stood: 80) == .confirm && watched(.working, running: false, byPlayer: true, stood: 80) == .confirm,
              "gone after a picture that moved to the end: it worked")
        check(watched(.watching, stood: 20) == .goOn && !LaunchHealth.looksGone(absent: 1, nextPlay: false) && LaunchHealth.looksGone(absent: 2, nextPlay: false)
              && LaunchHealth.looksGone(absent: 0, nextPlay: true), "gone: not seen twice, or the next Play of it has begun")

        // MARK: Before a Play gives up
        check(LaunchHealth.leftToTry(gtfo, gtfoWays, started: ["dxvk"], locked: false) == 0
              && LaunchHealth.leftToTry(gtfo, gtfoWays, started: ["d3dmetal", "dxvk"], locked: false) == 1
              && LaunchHealth.leftToTry(gtfo, gtfoWays, started: ["d3dmetal", "dxmt", "dxvk"], locked: false) == nil
              && LaunchHealth.leftToTry(gtfo, gtfoWays, started: ["dxvk"], locked: true) == nil, "every way has its start in a Play, none twice, and none where the way is fixed")
        LaunchHealth.advance(gtfo, gtfoWays, to: 1)
        _ = LaunchHealth.endedBriefly(gtfo, gtfoWays, way: "dxmt")
        check(LaunchHealth.leftToTry(gtfo, gtfoWays, started: ["dxvk"], locked: false) == 1, "the one that showed a picture first")
        func within(_ started: [String], _ next: NextStart.Step) -> NextStart.Step {
            LaunchHealth.within(started, next: next, gtfo, gtfoWays, locked: false)
        }
        LaunchHealth.reset(gtfo)
        check(within(["dxvk"], .giveUp) == .way(0, why: nil) && within(["dxvk", "d3dmetal"], .way(1, why: nil)) == .way(1, why: nil)
              && within(["dxvk", "d3dmetal", "dxmt"], .way(2, why: nil)) == .giveUp && within(["dxvk"], .keepsItsPlace) == .keepsItsPlace,
              "a Play that began on the last way: the two before it, and none a second time")
        // Its profile (DXMT first) starts a game over that was confirmed on D3DMetal.
        LaunchHealth.reset(gtfo)
        LaunchHealth.confirm(gtfo, gtfoWays)
        let gtfoProfile = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "dxmt"}"#.utf8))
        let gtfoLadder = LaunchHealth.attempts(for: GameAnalysis(apis: [.d3d11], engine: .unity), profile: gtfoProfile, hint: nil, game: gtfo,
                                             preset: .automatic, d3dMetal: true, vulkanLayer: true, kosmicKrisp: false).attempts
        check(gtfoLadder.map(\.id) == ["dxmt", "dxvk", "d3dmetal"] && LaunchHealth.current(gtfo, gtfoLadder) == (0, false),
              "GTFO's profile: DXMT first, the wrong confirmation doesn't carry over: \(gtfoLadder.map(\.id))")
        LaunchHealth.reset(gtfo)
        // How long the picture stood: from the curtain to the last look that saw it run.
        let began = Date()
        LaunchHealth.pictureShown(gtfo, at: began.addingTimeInterval(50))
        check(LaunchHealth.pictureStood(gtfo, since: began, until: began.addingTimeInterval(64)) == 14, "14 s of picture")
        check(LaunchHealth.pictureStood(gtfo, since: began, until: began.addingTimeInterval(40)) == 0, "gone before the next look: none")
        check(LaunchHealth.pictureStood(gtfo, since: began, until: nil) == nil
              && LaunchHealth.pictureStood(gtfo, since: began.addingTimeInterval(60), until: began.addingTimeInterval(90)) == nil,
              "not seen running, or no picture in this start: not known")
        LaunchHealth.reset(gtfo)

        // MARK: A Play while a start before still runs (Valheim started while OxyRail's first seconds were watched, 1.11.)
        check(LibraryModel.mayStart(launching: false, startsAgain: false), "nothing starting: Play starts")
        check(!LibraryModel.mayStart(launching: true, startsAgain: false), "the player's own start in progress: one at a time")
        check(LibraryModel.mayStart(launching: true, startsAgain: true), "Nightforge starting a game again another way gives way to a Play")
        // The player plays 2 minutes on D3DMetal (no frame lines), then quits.
        check(LaunchHealth.afterFirstSeconds(LaunchHealth.verdict(drewFrames: false, showedPicture: true, running: false, ranFor: 120)) == .keep,
              "two minutes without a frame line: the confirmation stays")
        check(LaunchHealth.afterFirstSeconds(.working) == .confirm && LaunchHealth.afterFirstSeconds(.watching) == .keep, "drew: confirmed")
        LaunchHealth.confirm(mafia, d3d9)
        LaunchHealth.noteStart(mafia, d3d9, short: true)
        check(LaunchHealth.current(mafia, d3d9) == (0, true) && LaunchHealth.shortEnds(mafia, d3d9) == 1, "a short start is counted, the way stays")
        LaunchHealth.noteStart(mafia, d3d9, short: false)
        check(LaunchHealth.shortEnds(mafia, d3d9) == 0, "a normal one in between starts the count over")
        LaunchHealth.reset(mafia)
        check(GameLog.crashed(in: "wine: Unhandled page fault on read access to 00000000 at address 7B00B1A2 (thread 0024), starting debugger..."),
              "Wine's crash line")
        check(!GameLog.crashed(in: "Failed to load ADL library\nerr:   DxvkAdapter: Failed to create device"), "other errors aren't a crash")

        // MARK: Steam that stopped taking commands (OxyRail, 31.10.2026, console_log as Steam wrote it)
        let took = #"[2026-10-31 16:36:11] ExecCommandLine: ""C:\Program Files (x86)\Steam\steam.exe" -no-cef-sandbox -cef-single-process -noverifyfiles -cef-disable-gpu -cef-disable-gpu-compositing -silent -applaunch 3907790""#
        check(SteamCommands.isLaunch(took[...], appID: 3907790), "Steam took the start")
        check(!SteamCommands.isLaunch(took[...], appID: 390779), "not another game's")
        // Helper runs from macOS's log: the client ran 0.22 s, and Steam logged the start in the same second.
        check(!SteamCommands.hung(steamWasReady: true, received: true, sentAgo: 0.223), "16:36:10.854–11.077: taken at once")
        check(!SteamCommands.hung(steamWasReady: true, received: false, sentAgo: 5), "not yet: Steam has its 15 s")
        // 16:52:32 and 17:21:24: the client ended as quickly, and console_log stayed at
        // "[16:46:43] STARTUP SlowJSMethodCall Messaging.PostMessage took 3.0ms".
        check(SteamCommands.hung(steamWasReady: true, received: false, sentAgo: 15), "a ready Steam that took nothing in 15 s: hung, signed in or not")
        check(!SteamCommands.hung(steamWasReady: false, received: false, sentAgo: 60),
              "a Steam still starting may lose a request: that's resent, not a hang")
        let oxyRail = steam.appendingPathComponent("oxyrail", isDirectory: true)
        try? FileManager.default.createDirectory(at: oxyRail.appendingPathComponent("logs"), withIntermediateDirectories: true)
        let oxyLog = oxyRail.appendingPathComponent("logs/console_log.txt")
        try? "[2026-10-31 16:39:34] Game process removed: AppID 3907790 \"\"C:\\Oxygen Train.exe\"\", ProcID 2828 \r\n".write(to: oxyLog, atomically: true, encoding: .utf8)
        var oxyWatcher = LaunchWatcher(steamRoot: oxyRail, appID: 3907790)
        func oxyAppend(_ text: String) {
            let handle = try? FileHandle(forWritingTo: oxyLog)
            _ = try? handle?.seekToEnd()
            try? handle?.write(contentsOf: Data((text + "\r\n").utf8))
            try? handle?.close()
        }
        oxyAppend("[2026-10-31 16:46:43] STARTUP SlowJSMethodCall Messaging.PostMessage took 3.0ms")
        _ = oxyWatcher.poll()
        check(!oxyWatcher.steamReceivedLaunch, "the hung Steam's last line isn't the start")
        oxyAppend(took)
        oxyAppend("[2026-10-31 16:36:11] GameAction [AppID 3907790, ActionID 3] : LaunchApp changed task to CheckShaderDepotManifest with \"\"")
        _ = oxyWatcher.poll()
        check(oxyWatcher.steamReceivedLaunch, "a working Steam's ExecCommandLine is")

        // MARK: Launch watcher on Steam's log
        let console = steam.appendingPathComponent("logs/console_log.txt")
        func write(_ lines: [String]) {
            try? (lines.map { "[2026-10-25 23:11:51] " + $0 }.joined(separator: "\r\n") + "\r\n")
                .write(to: console, atomically: true, encoding: .utf8)
        }
        func append(_ lines: [String]) {
            let handle = try? FileHandle(forWritingTo: console)
            _ = try? handle?.seekToEnd()
            try? handle?.write(contentsOf: Data((lines.map { "[2026-10-25 23:12:00] " + $0 }.joined(separator: "\r\n") + "\r\n").utf8))
            try? handle?.close()
        }
        let action = "GameAction [AppID \(appID), ActionID 1] : LaunchApp"
        write(["\(action) waiting for user response to CreatingProcess \"\"", "\(action) continues with user response \"CreatingProcess\"",
               "\(action) changed task to Completed with \"\""])
        var watcher = LaunchWatcher(steamRoot: steam, appID: appID)
        check(watcher.poll() == nil, "a finished launch earlier in the log isn't an open question")
        append(["ExecCommandLine: \"\"C:\\Steam\\steam.exe\" -silent -applaunch \(appID)\"", "\(action) waiting for user response to ShowEula \"\""])
        check(watcher.poll() == .licence, "a new licence question is seen, as the licence")
        check(watcher.steamReceivedLaunch, "Steam took the launch request")
        append(["\(action) continues with user response \"ShowEula\"", "Game process added : AppID \(appID) \"C:\\game.exe\", ProcID 7, IP 0.0.0.0:0"])
        check(watcher.poll() == .running, "then the game runs")
        write(["\(action) waiting for user response to ShowEula \"\""])
        watcher = LaunchWatcher(steamRoot: steam, appID: appID)
        check(watcher.poll() == .needsConfirmation, "a question still open from before is seen")

        try? FileManager.default.removeItem(at: steam)
        LaunchHealth.reset(app)

        // MARK: Log
        let log = """
        0124:err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\\\Program Files (x86)\\\\Steam\\\\steamapps\\\\common\\\\Some Game\\\\Game.exe") not found
        0124:err:module:import_dll Library d3dx9_43.dll (which is needed by L"C:\\\\Program Files (x86)\\\\Steam\\\\steamapps\\\\common\\\\Some Game\\\\Game.exe") not found
        0130:err:module:import_dll Library steamclient.dll (which is needed by L"C:\\\\Program Files (x86)\\\\Steam\\\\steam.exe") not found
        wine: Call from 00006FFFFFC2E3A4 to unimplemented function msvcp140.dll.?_Xbad_alloc@std@@YAXXZ, aborting
        [mvk-error] VK_ERROR_OUT_OF_DEVICE_MEMORY: vkCreateQueryPool(): Each occlusion query pool can support a maximum of 32768 queries.
        [mvk-error] VK_ERROR_OUT_OF_DEVICE_MEMORY: vkCreateQueryPool(): Each occlusion query pool can support a maximum of 32768 queries.
        err:   DXGI: Failed to create swap chain
        info:  Game: Game.exe
        """
        check(GameLog.missingRuntimes(in: log, gameFolder: "Some Game") == ["vcrun2013", "d3dx9", "vcrun2022"],
              "runtimes: \(GameLog.missingRuntimes(in: log, gameFolder: "Some Game"))")
        let errors = GameLog.errors(in: log)
        check(errors.count == 6, "errors without repeats: \(errors.count)")
        check(errors.first?.hasPrefix("err:module") == true, "thread ids dropped: \(errors.first ?? "")")
        check(errors.contains("err:   DXGI: Failed to create swap chain"), "DXVK's own error lines kept")
        // Every start carries +pid since step E5: the process's id stands before the thread's, and both differ
        // between equal lines – as does a time, with +timestamp. One error is one line.
        let withPids = """
        0810:0124:err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\\\Games\\\\Some Game\\\\Game.exe") not found
        0810:0128:err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\\\Games\\\\Some Game\\\\Game.exe") not found
        0a2c:0a30:err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\\\Games\\\\Some Game\\\\Game.exe") not found
          3.141:0810:0124:err:module:import_dll Library MSVCP120.dll (which is needed by L"C:\\\\Games\\\\Some Game\\\\Game.exe") not found
        0810:0124:err:module:import_dll Library d3dx9_43.dll (which is needed by L"C:\\\\Games\\\\Some Game\\\\Game.exe") not found
        """
        let fromPids = GameLog.errors(in: withPids)
        check(fromPids.count == 2 && fromPids.allSatisfy { $0.hasPrefix("err:module:import_dll") },
              "with +pid one error is one line, whatever process and thread said it: \(fromPids)")
        check(GameLog.withoutIDs("0124:err:module:x") == "err:module:x" && GameLog.withoutIDs("0810:0124:fixme:d3d:y") == "fixme:d3d:y"
              && GameLog.withoutIDs("err:   DXGI: z") == "err:   DXGI: z" && GameLog.withoutIDs("wine: Call from 00006FFF to x") == "wine: Call from 00006FFF to x"
              && GameLog.withoutIDs("[mvk-error] VK_ERROR: a") == "[mvk-error] VK_ERROR: a",
              "only the ids go, a line without them stays as it is")
        // Steam's driver probes and browser at every start (live test of Control, 3.11.2026).
        let steamNoise = """
        0098:err:module:import_dll Library SDL2.dll (which is needed by L"C:\\\\Program Files (x86)\\\\Steam\\\\bin\\\\gldriverquery.exe") not found
        0098:err:module:loader_init Importing dlls for L"C:\\\\Program Files (x86)\\\\Steam\\\\bin\\\\gldriverquery.exe" failed, status c0000135
        00a4:err:module:import_dll Library SDL2.dll (which is needed by L"C:\\\\Program Files (x86)\\\\Steam\\\\bin\\\\vulkandriverquery64.exe") not found
        00b0:err:module:import_dll Library dwrite.dll (which is needed by L"C:\\\\Program Files (x86)\\\\Steam\\\\bin\\\\cef\\\\cef.win7x64\\\\libcef.dll") not found
        00c0:err:module:LdrInitializeThunk "steamwebhelper.exe" failed to initialize, aborting
        """
        let withNoise = GameLog.errors(in: steamNoise + "\n" + log)
        check(withNoise == errors, "Steam's own helpers left out, steam.exe and the game kept: \(withNoise)")
        check(GameLog.errors(in: steamNoise).isEmpty, "…nothing left when Steam's noise was all there was")
        check(!GameLog.steamNoise(#"err:module:import_dll Library steam_api64.dll (which is needed by L"D:\\SteamLibrary\\steamapps\\common\\Bin Game\\bin\\game.exe") not found"#),
              "a game in a Steam library with a bin folder of its own isn't Steam's")

        // MARK: Programs that get the Direct3D layer
        let unreal = FileManager.default.temporaryDirectory.appendingPathComponent("lht-unreal-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: unreal.appendingPathComponent("Pal/Binaries/Win64"), withIntermediateDirectories: true)
        for path in ["Palworld.exe", "Pal/Binaries/Win64/Palworld-Win64-Shipping.exe"] {
            FileManager.default.createFile(atPath: unreal.appendingPathComponent(path).path, contents: Data())
        }
        check(Engine.executables(in: unreal) == ["Palworld-Win64-Shipping.exe", "Palworld.exe"],
              "Unreal's game program four levels down gets the layer: \(Engine.executables(in: unreal))")
        try? FileManager.default.removeItem(at: unreal)

        // MARK: Analysis of a made-up game folder
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lht-game-\(UUID().uuidString)", isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: folder.appendingPathComponent("EasyAntiCheat"), withIntermediateDirectories: true)
        try? fm.createDirectory(at: folder.appendingPathComponent("__Installer"), withIntermediateDirectories: true)
        writePE(folder.appendingPathComponent("Game.exe"), imports: ["KERNEL32.dll", "mscoree.dll"])
        writePE(folder.appendingPathComponent("__Installer/Touchup.exe"), imports: ["d3d12.dll"])
        for name in ["uplay_r1_loader64.dll", "WebView2Loader.dll"] { fm.createFile(atPath: folder.appendingPathComponent(name).path, contents: Data()) }
        check(PEImports.dlls(of: folder.appendingPathComponent("Game.exe")) == ["kernel32.dll", "mscoree.dll"], "the PE reader reads imports")
        var analysis = GameAnalysis.analyze(installDir: folder, launchExecutable: "Game.exe")
        check(analysis.usesDotNet, ".NET recognised")
        check(analysis.launcher == "Ubisoft Connect", "Ubisoft Connect recognised: \(analysis.launcher ?? "none")")
        check(analysis.usesWebView2, "WebView2 recognised")
        check(analysis.antiCheat == ["Easy Anti-Cheat"], "anti-cheat recognised")
        check(!analysis.apis.contains(.d3d12), "programs in __Installer don't count")
        try? fm.removeItem(at: folder.appendingPathComponent("uplay_r1_loader64.dll"))
        fm.createFile(atPath: folder.appendingPathComponent("__Installer/installerdata.xml").path, contents: Data())
        writePE(folder.appendingPathComponent("Game.exe"), imports: ["d3d9.dll"])
        analysis = GameAnalysis.analyze(installDir: folder, launchExecutable: "Game.exe")
        check(analysis.launcher == "EA app" && analysis.usesD3D9 && !analysis.usesDotNet, "EA app and DirectX 9: \(analysis)")
        try? fm.removeItem(at: folder)
        // A Source game: the program imports no graphics library, the renderer sits in bin/.
        try? fm.createDirectory(at: folder.appendingPathComponent("bin"), withIntermediateDirectories: true)
        writePE(folder.appendingPathComponent("left4dead2.exe"), imports: ["KERNEL32.dll"])
        fm.createFile(atPath: folder.appendingPathComponent("bin/shaderapidx9.dll").path, contents: Data())
        analysis = GameAnalysis.analyze(installDir: folder, launchExecutable: "left4dead2.exe")
        check(analysis.apis == [.d3d9] && ids(analysis) == ["dxvk", "wined3d"], "Source game: DirectX 9 ladder: \(analysis)")
        check(!analysis.usesDLSS, "no DLSS library: no DLSS")
        fm.createFile(atPath: folder.appendingPathComponent("nvngx_dlss.dll").path, contents: Data())
        check(GameAnalysis.analyze(installDir: folder, launchExecutable: "left4dead2.exe").usesDLSS,
              "NVIDIA's DLSS library beside the game (Control): DLSS")
        try? fm.removeItem(at: folder)
        check(GameLog.graphicsFailed(in: "warn:  DXVK: No state cache file found\nerr:   DxvkBuffer: Failed to create buffer:\nerr:     size:  65536"),
              "DXVK's failed buffer counts as a failed start")
        check(GameLog.graphicsFailed(in: "err:   DxvkAdapter: Failed to create device"), "DXVK's failed device counts as a failed start")
        check(GameLog.d3dMetalStart("Control", environment: ["D3DM_ENABLE_METALFX": "1", D3DMetalPace.marker: "1", "D3DM_VENDOR_ID": ""], retina: true)
              == "Control starts on D3DMetal: D3DM_ENABLE_METALFX=1 NIGHTFORGE_D3DMETAL_PACE=1 D3DM_VENDOR_ID=0 D3DM_DEVICE_ID=0 D3DM_SUPPORT_DXR=0 retina=1",
              "a D3DMetal start's settings in the game log: names and 1/0, an emptied one is 0")
        check(!GameLog.graphicsFailed(in: "warn:  DXVK: No state cache file found\nerr:   DXGI: Failed to create swap chain"),
              "other DXVK errors don't end a game")
        check(GameLog.missingRuntimes(in: "0040:err:mscoree:CLRRuntimeInfo_GetRuntimeHost Wine Mono is not installed", gameFolder: "x")
              == [GameLog.wineMono], "missing Mono recognised")

        // MARK: Frame pacing
        let paceLog = """
        info:  [nightforge-dxmt] Game: 41.0 FPS over 10 s, frames 24.4 ms on average, slowest 60 ms
        info:  [nightforge-dxmt] Game: 52.5 FPS over 60 s, frames 19.0 ms on average, slowest 48 ms
        [nightforge-vulkan] GAME.EXE: 55.0 FPS over 60 s, frames 18.2 ms on average, slowest 40 ms
        [nightforge-vulkan] Other.exe: 120.0 FPS over 60 s, frames 8.3 ms on average, slowest 9 ms
        [nightforge-vulkan] swapchain 1512x982 format 44 colour space 0
        """
        check(FramePacing.rates(in: paceLog, programs: ["Game.exe"]) == [52.5, 55.0],
              "frame rates: full minutes of the game's own programs, DXMT without .exe")
        check(FramePacing.periods(in: paceLog, programs: ["Game.exe"]).map(\.seconds) == [10, 60, 60], "every period of the game, 10 s ones too")
        check(FramePacing.logged(in: paceLog, programs: ["Game.exe"]).map(\.layer) == ["dxmt", "dxmt", "vulkan"], "… and who logged it")

        // MARK: Confirmed once it draws
        // Mafia II behind "PhysX SDK not initialized" for a minute (31.10.2026): its whole part of wine.log.
        let errorBox = "Failed to load ADL library\n"
        check(!LaunchHealth.drewFrames(in: errorBox, programs: ["mafia2.exe", "launcher.exe"]), "an error box draws no frames")
        check(LaunchHealth.drewFrames(in: "[nightforge-vulkan] mafia2.exe: 60.0 FPS over 10 s, frames 16.7 ms on average, slowest 30 ms",
                                      programs: ["mafia2.exe"]), "DXVK through Nightforge's Vulkan layer: drawing")
        check(LaunchHealth.drewFrames(in: "info:  [nightforge-dxmt] Overcooked2: 55.0 FPS over 10 s, frames 18.2 ms on average, slowest 788 ms",
                                      programs: ["Overcooked2.exe"]), "DXMT: drawing")
        check(!LaunchHealth.drewFrames(in: "info:  [nightforge-dxmt] Overcooked2: 55.0 FPS over 10 s, frames 18.2 ms on average, slowest 788 ms",
                                       programs: ["mafia2.exe"]), "another game's frames don't count")
        // D3DMetal's lines (tests/D3DMetalPaceTest) are FramePacing's: a way on D3DMetal is proven by its picture and three minutes,
        // whether Nightforge held a limit there (then it logs frames) or not.
        let onD3DMetal = "info:  [nightforge-d3dmetal] DeadIsland-Win64-Shipping: 58.0 FPS over 10 s, frames 17.2 ms on average, slowest 80 ms\n"
            + "info:  [nightforge-d3dmetal] DeadIsland-Win64-Shipping: 59.1 FPS over 10 s, frames 16.9 ms on average, slowest 34 ms"
        let island: Set<String> = ["DeadIsland-Win64-Shipping.exe"]
        check(FramePacing.periods(in: onD3DMetal, programs: island).count == 2 && !LaunchHealth.drewFrames(in: onD3DMetal, programs: island),
              "D3DMetal's frames before a crash: read, but no proof")
        check(LaunchHealth.verdict(drewFrames: LaunchHealth.drewFrames(in: onD3DMetal, programs: island), showedPicture: true, running: true,
                                   ranFor: 100, pictureFor: 90) == .watching, "its black window after 90 s: still watching, not proven")
        check(LaunchHealth.drewFrames(in: onD3DMetal + "\ninfo:  [nightforge-dxmt] DeadIsland-Win64-Shipping: 41.0 FPS over 10 s, frames 24.4 ms on average, slowest 60 ms",
                                      programs: island), "a line of DXMT's beside them counts")
        check(LaunchHealth.verdict(drewFrames: true, showedPicture: false, running: true, ranFor: 35) == .working, "frames: confirmed")
        // DXMT's first frame line comes 10 s after the first frame: not before the picture has stood (GTFO's 14 s).
        check(LaunchHealth.verdict(drewFrames: true, showedPicture: true, running: true, ranFor: 35, pictureFor: 14) == .watching,
              "frames under a young picture: still watching")
        check(LaunchHealth.verdict(drewFrames: true, showedPicture: true, running: true, ranFor: 90,
                                   pictureFor: LaunchHealth.briefPicture) == .working, "… confirmed once it has stood")
        check(LaunchHealth.verdict(drewFrames: true, showedPicture: true, running: false, ranFor: 40, pictureFor: 14) == .ended,
              "gone before that: ended, frames or not")
        check(LaunchHealth.verdict(drewFrames: false, showedPicture: true, running: true, ranFor: LaunchHealth.drawingWindow,
                                   pictureFor: 14) == .watching, "three minutes with a picture that has only just come: still watching")
        check(LaunchHealth.verdict(drewFrames: false, showedPicture: true, running: true, ranFor: 60) == .watching,
              "running without a frame yet: still watching")
        check(LaunchHealth.verdict(drewFrames: false, showedPicture: true, running: false, ranFor: 62) == .ended,
              "ended after a minute without a frame: not confirmed")
        check(LaunchHealth.verdict(drewFrames: false, showedPicture: true, running: true, ranFor: LaunchHealth.drawingWindow) == .working,
              "nothing logs frames (wined3d, D3DMetal): three minutes of running with a picture count")
        // Overwatch on D3DMetal (1.11.2026): no window, 0 % CPU – three minutes of that aren't working.
        check(LaunchHealth.verdict(drewFrames: false, showedPicture: false, running: true, ranFor: LaunchHealth.drawingWindow * 2) == .watching,
              "running without ever showing a window: still watching, not confirmed")
        LaunchHealth.reset(app)
        LaunchHealth.recordStart(app, ladder, at: now)
        session(seconds: 70, startedAt: now)
        let unwatched = LaunchHealth.current(app, ladder)
        LaunchHealth.review(app, ladder, steamRoot: steam)
        check(LaunchHealth.current(app, ladder) == unwatched && unwatched == (0, false),
              "unwatched, 70 s in Steam's log: neither confirmed nor moved on")

        check(FramePacing.candidates(refreshRate: 120, upTo: 60) == [60, 40, 30], "120 Hz: 60, 40, 30")
        check(FramePacing.candidates(refreshRate: 60, upTo: 60) == [60, 30], "60 Hz: 60, 30")
        check(FramePacing.Context(refreshRate: 120, upscaling: true, graphics: .dxmt)
              != FramePacing.Context(refreshRate: 120, upscaling: true, graphics: .d3dmetal),
              "a limit learned on one layer doesn't carry over to another")
        let context = FramePacing.Context(refreshRate: 120, upscaling: true)
        var pacing = FramePacing.State(context: context, ranWith: 60)
        check(FramePacing.next(pacing, rates: [59.8, 60], standard: 60) == pacing, "two minutes say nothing")
        pacing = FramePacing.next(pacing, rates: [50, 52, 55, 58, 59], standard: 60)
        check(pacing.limit == 40, "can't hold 60 → 40")
        pacing.ranWith = 40
        for _ in 0..<2 { pacing = FramePacing.next(pacing, rates: [40, 40, 39.9], standard: 60) }
        check(pacing.limit == 40 && !pacing.trying, "holding 40 keeps it for a while")
        pacing = FramePacing.next(pacing, rates: [40, 40, 39.9], standard: 60)
        check(pacing.limit == nil && pacing.trying, "after three sessions, 60 is tried again")
        pacing.ranWith = 60
        pacing = FramePacing.next(pacing, rates: [50, 51, 53, 60], standard: 60)
        check(pacing.limit == 40 && pacing.waitBeforeTrying == 6, "the try failed: back to 40, next try later")
        var steady = FramePacing.State(context: context, ranWith: 60)
        steady = FramePacing.next(steady, rates: [59.6, 60, 60, 45], standard: 60)
        check(steady.limit == nil, "a short dip doesn't lower the limit")
        // A 60 Hz TV has nothing between 60 and 30: only a game that misses 60 most of the time goes there.
        let television = FramePacing.State(context: FramePacing.Context(refreshRate: 60, upscaling: false), ranWith: 60)
        let godOfWar = [60, 60, 60, 60, 59.7, 59.8, 60, 59.7, 59.6, 47.4, 52.5, 55.7, 42, 41.6, 39.2, 40.1, 55.1, 19.5]
        let evening = FramePacing.next(television, rates: godOfWar, standard: 60)
        check(evening.limit == nil && evening.heldSessions == 1, "60 Hz: a stretch at 40 FPS doesn't halve a game that mostly holds 60")
        check(FramePacing.next(television, rates: [40, 41, 42, 60], standard: 60).limit == 30, "60 Hz: a game that mostly misses 60 gets an even 30")
        steady = FramePacing.next(FramePacing.State(context: context, ranWith: 60), rates: [33, 34, 35], standard: 60)
        check(steady.limit == 30, "far below 40 → 30")

        // MARK: Hardware
        check(GameOptions.standardFrameLimit(120, lowPower: false) == 60 && GameOptions.standardFrameLimit(120, lowPower: true) == 40,
              "120 Hz: 60, in Low Power Mode 40")
        check(GameOptions.standardFrameLimit(60, lowPower: false) == 60 && GameOptions.standardFrameLimit(60, lowPower: true) == 30,
              "60 Hz: 60, in Low Power Mode 30")
        check(GameOptions.standardFrameLimit(0, lowPower: true) == 0, "unknown refresh rate: no limit")
        // Metal shows a frame at the first refresh once 1/limit has passed since the one before (presentDrawable:
        // afterMinimumDuration:): a limit a hair under an even share waits for one refresh more, 55 FPS instead of 82.5 at 165 Hz.
        for rate in [50, 60, 75, 90, 100, 120, 144, 165, 175, 240] {
            for lowPower in [false, true] {
                let limit = GameOptions.standardFrameLimit(rate, lowPower: lowPower)
                let refreshes = Double((rate >= 100 ? 2 : 1) + (lowPower ? 1 : 0)), waits = Double(rate) / Double(limit)
                check(waits <= refreshes && waits > refreshes - 0.5,
                      "\(rate) Hz\(lowPower ? " in Low Power Mode" : ""): \(limit) lets a frame up after \(Int(refreshes)) refreshes")
            }
        }
        check(GameOptions.standardFrameLimit(165, lowPower: false) == 83 && GameOptions.standardFrameLimit(75, lowPower: true) == 38, "rounded up")
        check(GameOptions.standardFrameLimit(59, lowPower: false) == 60 && GameOptions.standardFrameLimit(119, lowPower: true) == 40,
              "59.94 and 119.88 Hz cut off to whole ones: as 60 and 120")
        check(FramePacing.candidates(refreshRate: 165, upTo: 83) == [83, 55, 33] && FramePacing.candidates(refreshRate: 59, upTo: 60) == [60, 30],
              "the steps below stay even shares")
        // A fixed 60, chosen or "Most compatible": the next even share above it where 60 doesn't divide the screen's rate.
        for (rate, limit) in [(60, 60), (59, 60), (120, 60), (119, 60), (240, 60), (50, 60), (0, 60), (75, 75), (100, 100), (144, 72), (165, 83), (175, 88)] {
            check(GameOptions.fitting(60, refreshRate: rate) == limit, "60 at \(rate) Hz: \(GameOptions.fitting(60, refreshRate: rate))")
        }
        for limit in [0, 30, 40, 120] { check(GameOptions.fitting(limit, refreshRate: 144) == limit, "\(limit) stays as chosen") }
        check(GameOptions.fitting(60, refreshRate: 144, ceiling: 60) == 60 && GameOptions.fitting(60, refreshRate: 144, ceiling: 90) == 72,
              "never past the limit the game's profile sets")
        var compatible = GameOptions()
        compatible.preset = .compatible
        check(compatible.resolved(refreshRate: 144, profile: nil).effectiveFrameLimit(displayRefreshRate: 144) == 72
                && compatible.resolved(refreshRate: 120, profile: nil).effectiveFrameLimit(displayRefreshRate: 120) == 60, "Most compatible: 72 at 144 Hz, 60 at 120")
        Hardware.set(.init(retina: false, lowPower: false))
        check(!GameOptions().effectiveUpscaling(), "no MetalFX on a screen without Retina")
        var forced = GameOptions()
        forced.upscaling = .on
        check(forced.effectiveUpscaling(), "MetalFX switched on stays on without Retina")
        Hardware.set(.init(retina: true, lowPower: true))
        check(GameOptions().effectiveFrameLimit(displayRefreshRate: 120) == 40,
              "Low Power Mode starts one share lower")

        // Wine's Retina mode for a start: a game whose DLSS works on D3DMetal (its profile says so) gets it
        // with MetalFX. Control's DLSS library alone isn't enough: greyed out there, under 20 FPS at full Retina.
        Hardware.set(.init(retina: true, lowPower: false))
        var dlss = GameAnalysis()
        dlss.usesDLSS = true
        func profiled(_ json: String) -> GameProfile? { try? JSONDecoder().decode(GameProfile.self, from: Data(json.utf8)) }
        let works = profiled(#"{"dlss": true}"#)
        let automatic = GameOptions()
        check(automatic.retina(profile: works, layer: .d3dmetal, analysis: dlss),
              "DLSS known to work on D3DMetal, a Retina screen: Retina mode")
        check(!automatic.retina(profile: nil, layer: .d3dmetal, analysis: dlss),
              "DLSS beside the game but not known to work (Control): none")
        check(!automatic.retina(profile: works, layer: .d3dmetal, analysis: GameAnalysis())
              && !automatic.retina(profile: works, layer: .dxmt, analysis: dlss) && !automatic.retina(profile: works, layer: .d3dmetal, analysis: nil),
              "without DLSS beside the game, on another layer or unknown: none (the game would draw every pixel)")
        var noUpscaling = GameOptions()
        noUpscaling.upscaling = .off
        check(!noUpscaling.retina(profile: works, layer: .d3dmetal, analysis: dlss)
              && !automatic.retina(profile: profiled(#"{"dlss": true, "metalFX": false}"#), layer: .d3dmetal, analysis: dlss),
              "MetalFX off, by hand or by the profile: none")
        check(automatic.retina(profile: profiled(#"{"retina": true}"#), layer: .dxmt, analysis: nil)
              && !automatic.retina(profile: profiled(#"{"retina": false, "dlss": true}"#), layer: .d3dmetal, analysis: dlss),
              "a profile's word on Retina counts either way")
        Hardware.set(.init(retina: false, lowPower: false))
        var upscaled = GameOptions()
        upscaled.upscaling = .on
        check(!automatic.retina(profile: works, layer: .d3dmetal, analysis: dlss) && !upscaled.retina(profile: works, layer: .d3dmetal, analysis: dlss),
              "a screen without Retina: none, even with MetalFX switched on")
        Hardware.set(.init(retina: true, lowPower: false))
        check(FramePacing.Context(refreshRate: 120, upscaling: true, graphics: .dxmt, lowPower: true)
              != FramePacing.Context(refreshRate: 120, upscaling: true, graphics: .dxmt),
              "Low Power Mode learns apart from normal play")
        Hardware.set(.init())

        // MARK: Installed games
        // Registry keys from the online fixes: a game's own settings and drive letters, nothing that
        // reaches every program in the prefix, and no key that could start lines of its own.
        for key in [#"HKEY_CURRENT_USER\Software\Sierra On-Line\Gabriel Knight 3"#,
                    #"HKEY_LOCAL_MACHINE\Software\Wow6432Node\Ubisoft\Launcher"#,
                    #"HKEY_LOCAL_MACHINE\System\MountedDevices"#] {
            check(Engine.isAllowedRegistryKey(key), "registry key \(key) allowed")
        }
        for key in [#"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run"#,
                    #"HKEY_LOCAL_MACHINE\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\RunOnce"#,
                    #"HKEY_CURRENT_USER\Software\Classes\exefile\shell"#, #"HKEY_CURRENT_USER\Software\Wine\Drivers"#,
                    #"HKEY_CLASSES_ROOT\exefile"#, #"HKEY_LOCAL_MACHINE\System\CurrentControlSet\Services"#,
                    "HKEY_CURRENT_USER\\Software\\Game]\n[HKEY_CURRENT_USER\\Software\\Microsoft", #"HKEY_CURRENT_USER\Software\"#] {
            check(!Engine.isAllowedRegistryKey(key), "registry key \(key.debugDescription) refused")
        }
        // A game's programs name their AppDefaults section: a file name can't close it and open another.
        for name in ["Game.exe", "Baldur's Gate 3 (x64).exe", "UE4-Win64-Shipping.exe", "Ünïcødé – Spiel.exe"] {
            check(Engine.isPlainProgramName(name), "program \(name) gets its settings")
        }
        let planted = "x.exe]\n[HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run]\n\"a\"=\"b\"\n[y.exe"
        for name in [planted, "a[b.exe", "line\nbreak.exe", "tab\t.exe", "back\\slash.exe", "del\u{7F}.exe", ""] {
            check(!Engine.isPlainProgramName(name), "program \(name.debugDescription) is skipped")
        }
        let programs = fm.temporaryDirectory.appendingPathComponent("nf-programs-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: programs, withIntermediateDirectories: true)
        for name in ["Game.exe", planted.replacingOccurrences(of: "/", with: "-")] {
            try? Data().write(to: programs.appendingPathComponent(name))
        }
        let found = Engine.executables(in: programs)
        check(found.count == 2 && found.filter(Engine.isPlainProgramName) == ["Game.exe"],
              "a planted name is found in the folder but gets no section: \(found.map(\.debugDescription))")
        try? fm.removeItem(at: programs)

        // Migration from Nachtschicht into a Nightforge folder that already exists: the prefix it lacks
        // comes over, what it has stays its own.
        let migration = fm.temporaryDirectory.appendingPathComponent("nf-migration-\(UUID().uuidString)")
        let oldFolder = migration.appendingPathComponent("Nachtschicht"), newFolder = migration.appendingPathComponent("Nightforge")
        for folder in [oldFolder.appendingPathComponent("Prefix/drive_c"), oldFolder.appendingPathComponent("Components"),
                       newFolder.appendingPathComponent("Components")] {
            try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        try? "old".write(to: oldFolder.appendingPathComponent("Components/manifest.json"), atomically: true, encoding: .utf8)
        try? "new".write(to: newFolder.appendingPathComponent("Components/manifest.json"), atomically: true, encoding: .utf8)
        check(LegacyMigration.moveContents(of: oldFolder, into: newFolder), "migration into an existing folder succeeds")
        check(fm.fileExists(atPath: newFolder.appendingPathComponent("Prefix/drive_c").path), "the old prefix comes over")
        check((try? String(contentsOf: newFolder.appendingPathComponent("Components/manifest.json"), encoding: .utf8)) == "new",
              "what the new folder has stays")
        try? fm.removeItem(at: migration)

        // A problem report leaves out who the player is.
        let line = GameLog.redacted(#"err:module:open C:\users\Thomas\Documents\x.dll and /Users/thomas/Library/y, drive_c/users/thomas/z, [U:1:2000000001] 76561199960265729"#,
                                    home: "/Users/thomas", user: "thomas")
        check(!line.lowercased().contains("thomas"), "the account name is gone: \(line)")
        check(!line.contains("2000000001") && !line.contains("76561199960265729"), "Steam ids are gone: \(line)")
        check(line.contains(#"C:\users\<user>\Documents"#) && line.contains("~/Library"), "the rest of the path stays: \(line)")
        // Wine prints paths with doubled backslashes, and a game's command line carries Epic's sign-in
        // (an exchange code that works as a password for a few minutes) and the account's name.
        let wineLine = GameLog.redacted(#"err:module:import_dll Library X.dll (which is needed by L"C:\\users\\thomas\\AppData\\x.exe -AUTH_LOGIN=unused -AUTH_PASSWORD=0a1b2c3d4e5f -AUTH_TYPE=exchangecode -epicapp=Potoo -epicusername=thomas -epicuserid=9f8e7d6c5b4a -epicovt=Z:\\Users\\thomas\\ovt") not found"#,
                                        home: "/Users/thomas", user: "thomas")
        check(!wineLine.lowercased().contains("thomas"), "the account name is gone from Wine's doubled paths: \(wineLine)")
        check(!wineLine.contains("0a1b2c3d4e5f") && !wineLine.contains("9f8e7d6c5b4a"), "Epic's sign-in arguments are gone: \(wineLine)")
        check(wineLine.contains("-AUTH_TYPE=exchangecode") && wineLine.contains("-epicapp=Potoo") && wineLine.contains("Library X.dll"),
              "what helps stays: \(wineLine)")
        let quoted = GameLog.redacted(#"start "-epicusername=Jane Doe" -epicusername="Jane Doe" -epicuserid=abc123 end"#, home: "/Users/thomas", user: "thomas")
        check(!quoted.contains("Jane") && !quoted.contains("Doe") && !quoted.contains("abc123") && quoted.hasSuffix(" end"), "names with a space too: \(quoted)")
        let secrets = GameLog.redacted(#"{"access_token":"eyJabc.def","refresh_token": "r3fr3sh"} Authorization: Bearer abcdef0123456789 write to me@example.com, userdata\\2000000001\\config"#,
                                       home: "/Users/thomas", user: "thomas")
        for secret in ["eyJabc", "r3fr3sh", "abcdef0123456789", "me@example.com", "2000000001"] {
            check(!secret.isEmpty && !secrets.contains(secret), "\(secret) is gone: \(secrets)")
        }
        // A token on its own, an address with its port, a BattleTag (audit of 24.12.2026); versions and numbered things stay.
        let bare = GameLog.redacted("jwt eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0In0.c2lnbmF0dXJl end, to 203.0.113.7:27018, SomeName#21345 joined", home: "/Users/thomas", user: "thomas")
        check(bare == "jwt <token> end, to <ip>:27018, <battletag> joined", "token, address and BattleTag are gone: \(bare)")
        let versions = "driver 31.0.101.4502, version 4.7.3.15, 127.0.0.1:27060, thread 12345, screen #2"
        check(GameLog.redacted(versions, home: "/Users/thomas", user: "thomas") == versions, "versions, this Mac's own address and numbers stay")
        check(GameLog.redacted(bare, home: "/Users/thomas", user: "thomas") == bare, "twice changes nothing")
        check(GameLog.redacted(#"users\thomasine\x C:\users\tom\x"#, home: "/Users/thomas", user: "thomas") == #"users\thomasine\x C:\users\tom\x"#,
              "another name that starts the same stays")
        check(GameLog.errors(in: "0124:err:module:foo L\"C:\\\\users\\\\thomas\\\\x.exe -AUTH_PASSWORD=zzzz1111\"", limit: 5).joined().contains("zzzz1111") == false,
              "error lines for a report are redacted")

        // Audit N7, with lines from a real wine.log and Steam log (2026-11-01), names changed: an external
        // drive named after its owner, the Mac's names, the account's temp folder, a GOG user id.
        let machine = GameLog.machineNameList(["Jane’s MacBook Pro", "Janes-MacBook-Pro.local", "Janes-MacBook-Pro", "Janes-MacBook-P", "Ma", "Box"])
        check(machine == ["Janes-MacBook-Pro.local", "Jane’s MacBook Pro", "Janes-MacBook-Pro", "Janes-MacBook-P", "Box"],
              "the Mac's names, longest first, from 3 characters on – a shorter one would eat words: \(machine)")
        check(GameLog.machineNames.allSatisfy { $0.count >= 3 } && GameLog.machineNames == GameLog.machineNames, "this Mac's names read, and read again alike")
        func scrub(_ line: String) -> String { GameLog.redacted(line, home: "/Users/jane", user: "jane", machine: machine) }
        let tracked = scrub(#"[2026-11-01 15:39:01] Game process added : AppID 2357570 ""Z:\Volumes\Jane SSD\Nightforge Games\steamapps\common\Overwatch\Overwatch.exe"", ProcID 1876, IP 0.0.0.0:0"#)
        check(tracked.contains(#"Z:\Volumes\<drive>\Nightforge Games\steamapps\common\Overwatch\Overwatch.exe"#) && !tracked.contains("Jane"),
              "Steam's Z:\\Volumes\\<name>: the drive's name goes, the rest of the path stays: \(tracked)")
        let mesa = scrub(#"[2026-11-01 15:39:01] Setting MESA_GLSL_CACHE_DIR=Z:\Volumes\Jane SSD\Nightforge Games\steamapps\shadercache\2357570 MESA_DISK_CACHE_READ_ONLY_FOZ_DBS=steam_cache"#)
        check(mesa.contains(#"Z:\Volumes\<drive>\Nightforge Games"#) && mesa.hasSuffix("steam_cache"), "a drive in an environment line: \(mesa)")
        let doubled = scrub(#"0124:err:module:import_dll Library d3d12.dll (needed by L"Z:\\Volumes\\Jane SSD\\Games\\x.exe") not found"#)
        check(doubled.contains(#"Z:\\Volumes\\<drive>\\Games\\x.exe"#) && !doubled.contains("Jane"), "Wine's doubled backslashes: \(doubled)")
        let dyld = scrub(#"dyld[23696]: tried: '/Volumes/Jane SSD/Nightforge Games/hide-steam-dock.dylib' (no such file), '/System/Volumes/Preboot/Cryptexes/x'"#)
        check(dyld.contains("'/Volumes/<drive>/Nightforge Games/hide-steam-dock.dylib'") && !dyld.contains("Jane"), "a Mac path: \(dyld)")
        let host = scrub("[2026-10-23 19:56:50] SteamUI: INFO: Storing new config params ?LOCAL_HOSTNAME=Janes-MacBook-Pro&LANGUAGE=german&COUNTRY=")
        check(host.contains("LOCAL_HOSTNAME=<computer>&LANGUAGE=german"), "Steam's LOCAL_HOSTNAME: \(host)")
        let netbios = scrub("fixme:netapi32:NetWkstaGetInfo COMPUTERNAME=JANES-MACBOOK-P, host janes-macbook-pro.local, named Jane’s MacBook Pro")
        check(!netbios.lowercased().contains("janes") && !netbios.contains("Jane’s"), "Wine's NetBIOS name, the host and computer names: \(netbios)")
        let temp = scrub("err:winediag: /private/var/folders/x7/abcd1234efgh5678/T/com.apple.x and /var/folders/x7/abcd1234efgh5678/C/y")
        check(temp.contains("/private/var/folders/<id>/T/com.apple.x") && temp.contains("/var/folders/<id>/C/y"), "the account's temp folder: \(temp)")
        let others = scrub("launchd[1]: uid 501 (jane) is owner jane; a path /Users/jane/x and janet, jane_doe stay")
        check(!others.contains("(jane)") && !others.contains("owner jane") && others.contains("~/x") && others.contains("janet") && others.contains("jane_doe"),
              "the account name in other programs' lines, as a word only: \(others)")
        let gog = scrub(#"GET https://galaxy-library.gog.com/users/50000000000000001/releases {"user_id": "50000000000000001", "galaxy_user_id":50000000000000001}"#)
        check(!gog.contains("50000000000000001") && gog.contains("users/<gog user>/releases"), "GOG user ids: \(gog)")
        // Names with letters beyond ASCII: as Wine writes them in L"…", and with "ü" as two characters, as the Mac's paths have it.
        do {
            let mill = ["J\u{FC}rgens-Mac"]
            func sent(_ line: String) -> String {
                GameLog.outbound(line, home: "/Users/jm", user: "jm", fullName: "J\u{FC}rgen M\u{FC}ller", accounts: ["K\u{E4}ferchen"], machine: mill, kept: [])
            }
            let escaped = sent(#"0124:err:module:import_dll Library d3d12.dll (needed by L"Z:\\Volumes\\J\x00fcrgens Platte\\Games\\x.exe") not found"#)
            check(escaped == #"0124:err:module:import_dll Library d3d12.dll (needed by L"Z:\\Volumes\\<drive>\\Games\\x.exe") not found"#,
                  "a drive's name with an umlaut goes whole: \(escaped)")
            let first = sent(#"L"Z:\\Volumes\\\x00dcberspiel\\Games\\x.exe""#)
            check(first == #"L"Z:\\Volumes\\<drive>\\Games\\x.exe""#, "… one that begins with it, too: \(first)")
            for line in ["save J\u{FC}rgen, K\u{E4}ferchen on J\u{FC}rgens-Mac", "save Ju\u{308}rgen, Ka\u{308}ferchen on Ju\u{308}rgens-Mac",
                         #"save J\x00fcrgen, K\x00e4ferchen on J\x00fcrgens-Mac"#] {
                check(sent(line) == "save <user>, <account> on <computer>", "the player's, the account's and the Mac's name, however the umlaut is written: \(sent(line))")
            }
            check(GameLog.spelledOut(#"C:\\x00fc\\x64\x \x000a \xd83d\xde00"#) == #"C:\\x00fc\\x64\x \x000a "# + "\u{1F600}", "a folder called x00fc stays, a line break isn't made")
        }
        check(scrub(tracked) == tracked && scrub(host) == host && scrub(temp) == temp, "redacting twice changes nothing, the temp folder's <id> too")
        check(!GameTest.leaks(tracked + host + temp, home: "/Users/jane", user: "jane", machine: machine)
              && GameTest.leaks(#"Z:\Volumes\Jane SSD\x"#, home: "/Users/jane", user: "jane", machine: machine)
              && GameTest.leaks("LOCAL_HOSTNAME=janes-macbook-pro", home: "/Users/jane", user: "jane", machine: machine),
              "the game test's second check knows drives and the Mac's names too")

        // Winetricks verbs from the online fixes: install verbs pass, commands and options don't.
        for verb in ["vcrun2019", "d3dcompiler_47", "xact_x64"] {
            check(Engine.isSafeWinetricksVerb(verb), "winetricks verb \(verb) allowed")
        }
        for verb in ["annihilate", "list", "--self-update", "-q", "../x.verb", "a b", "VCRUN", ""] {
            check(!Engine.isSafeWinetricksVerb(verb), "winetricks verb \(verb) refused")
        }
        // Nor verbs that change the whole shared prefix, Steam and every game with it: the Windows
        // versions (one game's is windowsVersion, per program) and winetricks' other settings.
        for verb in ["win7", "win10", "win11", "winxp", "win95", "win98", "winme", "nt40", "vista", "win2k8r2",
                     "dsound", "remove_mono", "sandbox", "isolate_home", "forcemono", "native_oleaut32"] {
            check(!Engine.isSafeWinetricksVerb(verb), "winetricks verb \(verb) refused: it would change the whole prefix")
        }
        check(Engine.windowsVersionVerbs.count == 19 && Engine.windowsVersionVerbs.isSubset(of: Engine.sharedPrefixUnsafeVerbs),
              "all of winetricks' Windows versions are on the list")

        // Covers are kept at the size they're drawn, other art as it is.
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 1800, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!
        let jpeg = bitmap.representation(using: .jpeg, properties: [:])!
        func pixels(_ image: NSImage?) -> (Int, Int)? {
            image?.cgImage(forProposedRect: nil, context: nil, hints: nil).map { ($0.width, $0.height) }
        }
        let cover = pixels(ArtworkStore.decode(jpeg, kind: .cover))
        check(cover.map { $0 == (427, 640) } == true, "a cover comes down to 427×640: \(String(describing: cover))")
        check(pixels(ArtworkStore.decode(jpeg, kind: .hero)).map { $0 == (1200, 1800) } == true, "hero art keeps its size")

        if CommandLine.arguments.count > 1 {
            let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
            let common = root.appendingPathComponent("steamapps/common")
            for folder in (try? FileManager.default.contentsOfDirectory(at: common, includingPropertiesForKeys: nil)) ?? [] {
                let analysis = GameAnalysis.analyze(installDir: folder, launchExecutable: nil)
                guard !analysis.apis.isEmpty || analysis.engine != .other else { continue }
                print("  \(folder.lastPathComponent): \(analysis.summary) → " +
                      LaunchHealth.attempts(for: analysis, profile: nil).map(\.label).joined(separator: " → "))
            }
        }

        // The first start with new graphics says shaders are being built; the second doesn't.
        let shaderDefaults = TestDefaults.suite("launch-phase")
        func component(_ id: String, _ version: String, _ kind: Component.Kind) -> Component {
            try! JSONDecoder().decode(Component.self, from: Data("""
                {"id":"\(id)","kind":"\(kind.rawValue)","version":"\(version)","url":"https://x/\(id).tar","sha256":"","size":1,"license":"MIT","source":"https://x"}
                """.utf8))
        }
        let before = [component("dxmt", "0.80", .graphics), component("winetricks", "1", .tool)]
        let signature = LaunchPhase.graphicsSignature(runner: "/wine/4.7.3/bin/wine", layer: .dxmt, components: before)
        check(LaunchPhase.isFirstStart(.steam(570), signature: signature, defaults: shaderDefaults), "a game never started builds shaders")
        LaunchPhase.recordStart(.steam(570), signature: signature, defaults: shaderDefaults)
        check(!LaunchPhase.isFirstStart(.steam(570), signature: signature, defaults: shaderDefaults), "the second start doesn't")
        let toolUpdate = LaunchPhase.graphicsSignature(runner: "/wine/4.7.3/bin/wine", layer: .dxmt,
                                                       components: [component("dxmt", "0.80", .graphics), component("winetricks", "2", .tool)])
        check(toolUpdate == signature, "a tool update doesn't touch the shaders")
        let graphicsUpdate = LaunchPhase.graphicsSignature(runner: "/wine/4.7.3/bin/wine", layer: .dxmt,
                                                           components: [component("dxmt", "0.81", .graphics)])
        check(LaunchPhase.isFirstStart(.steam(570), signature: graphicsUpdate, defaults: shaderDefaults), "a graphics update does")
        let otherLayer = LaunchPhase.graphicsSignature(runner: "/wine/4.7.3/bin/wine", layer: .dxvk, components: before)
        check(LaunchPhase.isFirstStart(.steam(570), signature: otherLayer, defaults: shaderDefaults), "so does another layer")
        let otherEngine = LaunchPhase.graphicsSignature(runner: "/wine/4.8/bin/wine", layer: .dxmt, components: before)
        check(otherEngine == signature, "a new Wine build doesn't: DXMT's cache is outside the engine")
        // Every signature seen, not only the last (MGS V between D3DMetal and DXMT, 15.11.2026): a way back is no first start.
        LaunchPhase.recordStart(.steam(570), signature: otherLayer, defaults: shaderDefaults)
        check(!LaunchPhase.isFirstStart(.steam(570), signature: signature, defaults: shaderDefaults)
              && !LaunchPhase.isFirstStart(.steam(570), signature: otherLayer, defaults: shaderDefaults), "back to the way before: no shaders line")
        LaunchPhase.recordStart(.steam(570), signature: signature, defaults: shaderDefaults)
        check(LaunchPhase.seenSignatures(.steam(570), defaults: shaderDefaults) == [otherLayer, signature], "once each, the newest last")
        // The entry from before the update holds the last one alone, as a string: taken over, no line at the next start.
        shaderDefaults.set("old-signature", forKey: "shaders.\(GameID.steam(571).key)")
        check(!LaunchPhase.isFirstStart(.steam(571), signature: "old-signature", defaults: shaderDefaults), "the single entry from before counts")
        LaunchPhase.recordStart(.steam(571), signature: "new-signature", defaults: shaderDefaults)
        check(LaunchPhase.seenSignatures(.steam(571), defaults: shaderDefaults) == ["old-signature", "new-signature"], "and is kept with the new one")
        // A bound: the oldest go once there are more.
        for index in 0..<(LaunchPhase.signaturesKept + 2) { LaunchPhase.recordStart(.steam(572), signature: "s\(index)", defaults: shaderDefaults) }
        let lastSeen = LaunchPhase.seenSignatures(.steam(572), defaults: shaderDefaults)
        check(lastSeen.count == LaunchPhase.signaturesKept && lastSeen.last == "s\(LaunchPhase.signaturesKept + 1)"
              && LaunchPhase.isFirstStart(.steam(572), signature: "s0", defaults: shaderDefaults)
              && !LaunchPhase.isFirstStart(.steam(572), signature: "s2", defaults: shaderDefaults), "the last \(LaunchPhase.signaturesKept) are kept")
        // Only what builds the layer's shaders counts (30.11.2026): an update of the controller support or the engine fixes
        // said "Preparing shaders …" at the next start of every game.
        let wine = "/wine/4.7.3/bin/wine"
        let installed = [component("dxmt", "0.80", .graphics), component("graphics", "11.18-dxmt0.80-17", .graphics),
                         component("dxvk-macos", "1.10.3", .graphics), component("dxvk", "3.1.1", .graphics),
                         component("moltenvk", "1.4.2", .graphics), component("d3dmetal", "3.0", .graphics),
                         component("gamepad", "4.7.3-15", .graphics), component("enginefix", "4.7.3-4", .graphics)]
        func replaced(_ id: String, _ version: String) -> [Component] {
            installed.map { $0.id == id ? component(id, version, .graphics) : $0 }
        }
        for layer in [GraphicsLayer.dxmt, .dxvk, .d3dmetal, .wined3d] {
            let now = LaunchPhase.graphicsSignature(runner: wine, layer: layer, components: installed)
            check(now == LaunchPhase.graphicsSignature(runner: wine, layer: layer, components: replaced("gamepad", "4.7.3-16"))
                  && now == LaunchPhase.graphicsSignature(runner: wine, layer: layer, components: replaced("enginefix", "4.7.3-5")),
                  "\(layer): the controller support and the engine fixes build no shaders")
        }
        let dxmtNow = LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: installed)
        check(dxmtNow == LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: replaced("moltenvk", "1.4.3"))
              && dxmtNow == LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: replaced("d3dmetal", "3.1")),
              "DXMT's shaders don't care for MoltenVK or D3DMetal")
        check(dxmtNow != LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: replaced("dxmt", "0.81"))
              && dxmtNow != LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: replaced("graphics", "11.18-dxmt0.81-1")),
              "a DXMT update counts")
        let dxvkNow = LaunchPhase.graphicsSignature(runner: wine, layer: .dxvk, components: installed)
        check(dxvkNow == LaunchPhase.graphicsSignature(runner: wine, layer: .dxvk, components: replaced("dxmt", "0.81"))
              && dxvkNow != LaunchPhase.graphicsSignature(runner: wine, layer: .dxvk, components: replaced("moltenvk", "1.4.3"))
              && dxvkNow != LaunchPhase.graphicsSignature(runner: wine, layer: .dxvk, components: replaced("dxvk-macos", "1.10.4")),
              "DXVK's count DXVK and MoltenVK, not DXMT")
        let wined3dNow = LaunchPhase.graphicsSignature(runner: wine, layer: .wined3d, components: installed)
        check(wined3dNow == LaunchPhase.graphicsSignature(runner: wine, layer: .wined3d, components: replaced("dxvk-macos", "1.10.4"))
              && wined3dNow != LaunchPhase.graphicsSignature(runner: "/wine/4.8/bin/wine", layer: .wined3d, components: installed),
              "WineD3D's only the engine")
        // D3DMetal: the version in the engine, which a beta put in by hand changes without the list; its caches are per version.
        let d3dm30 = LaunchPhase.graphicsSignature(runner: wine, layer: .d3dmetal, components: installed, d3dMetal: "3.0")
        let d3dm40 = LaunchPhase.graphicsSignature(runner: wine, layer: .d3dmetal, components: installed, d3dMetal: "4.0b3")
        check(d3dm30 != d3dm40, "another D3DMetal in the engine counts")
        check(LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: installed, d3dMetal: "4.0b3") == dxmtNow, "but not for DXMT")
        LaunchPhase.recordStart(.steam(573), signature: d3dm30, defaults: shaderDefaults)
        LaunchPhase.recordStart(.steam(573), signature: d3dm40, defaults: shaderDefaults)
        check(!LaunchPhase.isFirstStart(.steam(573), signature: d3dm30, defaults: shaderDefaults), "back to 3.0 finds its shaders")
        // Starts recorded before still count: with the Wine build in front (up to 5.12.2026), and with every graphics
        // build in it (up to 30.11.2026). The entries below are as those versions stored them.
        let all = installed.map { "\($0.id)@\($0.version)" }.sorted().joined(separator: "|")
        shaderDefaults.set(["\(wine)|dxmt|\(all)"], forKey: "shaders.\(GameID.steam(574).key)")
        check(!LaunchPhase.isFirstStart(.steam(574), signature: dxmtNow, defaults: shaderDefaults), "the signature with every build counts")
        shaderDefaults.set(["/wine/4.6/bin/wine|dxmt|dxmt@0.80|graphics@11.18-dxmt0.80-17",
                            "\(wine)|dxmt|dxmt@0.80|graphics@11.18-dxmt0.80-17",
                            "\(wine)|d3dmetal|d3dmetal@3.0|in-engine@4.0b3",
                            "\(wine)|wined3d"], forKey: "shaders.\(GameID.steam(575).key)")
        check(!LaunchPhase.isFirstStart(.steam(575), signature: dxmtNow, defaults: shaderDefaults)
              && !LaunchPhase.isFirstStart(.steam(575), signature: d3dm40, defaults: shaderDefaults)
              && !LaunchPhase.isFirstStart(.steam(575), signature: wined3dNow, defaults: shaderDefaults), "so does the one with the Wine build")
        check(LaunchPhase.isFirstStart(.steam(575), signature: d3dm30, defaults: shaderDefaults), "3.0 wasn't in the engine then")
        check(LaunchPhase.seenSignatures(.steam(575), defaults: shaderDefaults) == [dxmtNow, d3dm40, wined3dNow],
              "two engines' starts on one cache are one entry")
        let dxmtLater = LaunchPhase.graphicsSignature(runner: wine, layer: .dxmt, components: replaced("dxmt", "0.81"))
        check(LaunchPhase.isFirstStart(.steam(575), signature: dxmtLater, defaults: shaderDefaults), "a real update is still a first start")
        check(!LaunchPhase.isFirstStart(.steam(576), signature: d3dm30, cache: .usable, defaults: shaderDefaults),
              "a cache on disk: no line, though nothing is remembered")
        check(!LaunchPhase.isFirstStart(.steam(575), signature: d3dm40, defaults: shaderDefaults)
              && LaunchPhase.isFirstStart(.steam(575), signature: d3dm40, cache: .otherMacOS, defaults: shaderDefaults),
              "a cache of the macOS before an update: the line, though the start is remembered")
        LaunchPhase.forgetStarts(layer: .dxmt, defaults: shaderDefaults)
        check(LaunchPhase.seenSignatures(.steam(575), defaults: shaderDefaults) == [d3dm40, wined3dNow], "only DXMT's starts are forgotten")
        check(Set([LaunchPhase.startingSteam, .signingIn, .signingInAgain, .steamCloudSync, .settingUp, .settingUpDotNet, .restartingSteam,
                   .restartingSteamForGame, .retrying("DXVK"), .startingSteamForMac, .signInInSteamWindow].map(\.hint)).count == 11,
              "every phase explains itself differently")

        // "Save battery when unplugged": 30 FPS on battery, nothing changes plugged in or with the setting off.
        check(PowerSource.cappedLimit(60, onBattery: true, saveBattery: true) == 30, "60 becomes 30 on battery")
        check(PowerSource.cappedLimit(24, onBattery: true, saveBattery: true) == 24, "a lower limit stays")
        check(PowerSource.cappedLimit(0, onBattery: true, saveBattery: true) == 30, "no limit becomes 30")
        check(PowerSource.cappedLimit(60, onBattery: false, saveBattery: true) == 60, "plugged in: as it was")
        check(PowerSource.cappedLimit(60, onBattery: true, saveBattery: false) == 60, "setting off: as it was")
        let power = PowerSource.current()
        check(power.level.map { (0...1).contains($0) } ?? true, "battery level reads as 0…1: \(String(describing: power.level))")

        // A too weak charger (3.5), with the values of the real case from 27.10.: 18 W, −1236 mA while "charging".
        let weak = PowerSource(onBattery: false, level: 0.41, adapterWatts: 18)
        var charger = ChargerCheck()
        check(charger.add(weak, batteryCurrent: -1236) == .weak(watts: 18), "an 18 W charger warns at once")
        charger = ChargerCheck()
        check(charger.add(weak, batteryCurrent: 0) == .weak(watts: 18), "also when nothing flows yet: 18 W is too little for games")
        let strong = PowerSource(onBattery: false, level: 0.8, adapterWatts: 96)
        charger = ChargerCheck()
        check(charger.add(strong, batteryCurrent: 0) == nil, "96 W at the charge limit: no warning")
        check(charger.add(strong, batteryCurrent: 2400) == nil, "96 W charging: no warning")
        check((0..<5).map { _ in charger.add(strong, batteryCurrent: -40) }.allSatisfy { $0 == nil }, "a trickle around 0 is no drain")
        charger = ChargerCheck()
        check(charger.add(strong, batteryCurrent: -1500) == nil && charger.add(strong, batteryCurrent: -1500) == nil,
              "one or two draining readings are no warning yet (a short peak)")
        check(charger.add(strong, batteryCurrent: -1500) == .draining, "three in a row: the charger can't keep up")
        check(charger.add(strong, batteryCurrent: 300) == .draining && charger.add(strong, batteryCurrent: 300) == .draining,
              "the warning stays over a short charge (no flicker)")
        check(charger.add(strong, batteryCurrent: 300) == nil, "three good readings: gone again")
        let unknown = PowerSource(onBattery: false, level: 0.5, adapterWatts: nil)
        charger = ChargerCheck()
        _ = charger.add(unknown, batteryCurrent: -900); _ = charger.add(unknown, batteryCurrent: -900)
        check(charger.add(unknown, batteryCurrent: -900) == .draining, "without the watts the drain alone warns")
        check(charger.add(PowerSource(onBattery: true, level: 0.5), batteryCurrent: -900) == nil, "on battery: that's the battery pill's job")
        check(charger.add(unknown, batteryCurrent: -900) == nil, "plugged in again: counting starts over")
        charger = ChargerCheck()
        check(charger.add(PowerSource(onBattery: false, level: nil, adapterWatts: 18), batteryCurrent: nil) == nil,
              "no battery (desktop Mac): nothing to warn about")
        let live = PowerSource.reading()
        check(live.source.adapterWatts.map { $0 > 0 } ?? true, "adapter watts read as a positive number: \(String(describing: live.source.adapterWatts))")

        // MARK: Which program starts (Control: Control.exe hands over to Control_DX11.exe; Control_DX12.exe beside it)
        let controlDir = FileManager.default.temporaryDirectory.appendingPathComponent("lh-control-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: controlDir) }
        for name in ["Control.exe", "Control_DX11.exe", "Control_DX12.exe", "VC_redist.x64.exe", "crs-handler.exe", "crs-uploader.exe", "Tools/Editor.exe"] {
            let file = controlDir.appendingPathComponent(name)
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: file.path, contents: Data("MZ".utf8))
        }
        let launcher = controlDir.appendingPathComponent("Control.exe")
        func started(_ layer: GraphicsLayer, chosen: String = "", profile: String? = nil) -> String {
            GameProgram.resolve(store: launcher, installDir: controlDir, layer: layer, chosen: chosen, profile: profile).lastPathComponent
        }
        check(started(.d3dmetal) == "Control_DX12.exe", "on D3DMetal its DirectX 12 program starts")
        check(started(.dxmt) == "Control.exe" && started(.dxvk) == "Control.exe", "on DXMT and DXVK the store's")
        check(started(.d3dmetal, chosen: "Control_DX11.exe") == "Control_DX11.exe", "the player's pick comes first")
        check(started(.dxmt, profile: "Control_DX12.exe") == "Control_DX12.exe", "then the profile's")
        check(started(.dxmt, chosen: "Tools\\Editor.exe") == "Editor.exe", "a Windows path inside the game folder")
        check(started(.dxmt, chosen: "../../etc/passwd") == "Control.exe" && started(.dxmt, chosen: "Gone.exe") == "Control.exe"
              && started(.dxmt, chosen: "Tools") == "Control.exe", "nothing outside the game folder, gone or a folder: the store's")
        let elsewhere = controlDir.deletingLastPathComponent().appendingPathComponent("lh-elsewhere-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: elsewhere) }
        try? FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: elsewhere.appendingPathComponent("Other.exe").path, contents: Data("MZ".utf8))
        try? FileManager.default.createSymbolicLink(at: controlDir.appendingPathComponent("Linked"), withDestinationURL: elsewhere)
        check(started(.dxmt, profile: "Linked\\Other.exe") == "Control.exe", "nor one behind a folder the game linked in from elsewhere")
        check(GameAnalysis.programs(near: launcher, in: controlDir) == ["Control.exe", "Control_DX11.exe", "Control_DX12.exe"],
              "the programs to pick from: beside the store's, no installers, no crash reporters")
        var picked = GameOptions()
        check(!(String(data: (try? JSONEncoder().encode(picked)) ?? Data(), encoding: .utf8) ?? "").contains("program"),
              "an automatic program isn't stored")
        picked.program = "Control_DX12.exe"
        let stored = (try? JSONEncoder().encode(picked)).flatMap { try? JSONDecoder().decode(GameOptions.self, from: $0) }
        check(stored?.program == "Control_DX12.exe" && stored?.preset == picked.preset, "a picked program is kept")
        let profileWithProgram = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"executable": "Control_DX12.exe"}"#.utf8))
        check(profileWithProgram?.executable == "Control_DX12.exe", "a profile can name the program")
        let controlAnalysis = GameAnalysis(apis: [.d3d11, .d3d12], d3d12Program: "Control_DX12.exe")
        let d3dMetalProfile = try? JSONDecoder().decode(GameProfile.self, from: Data(#"{"graphics": "d3dmetal"}"#.utf8))
        check(D3DMetalSupply.needed(by: controlAnalysis, picked: .automatic, profile: d3dMetalProfile),
              "a profile naming D3DMetal for a game with its own DirectX 12 program asks for D3DMetal")
        check(!D3DMetalSupply.needed(by: controlAnalysis, picked: .automatic, profile: nil)
              && !D3DMetalSupply.needed(by: GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal), picked: .automatic, profile: d3dMetalProfile),
              "without the profile, or for one program drawing both (Wukong), it isn't asked")
        check(GameAnalysis(apis: [.d3d11, .d3d12], engine: .unreal).preferD3D12Arguments == ["-dx12"]
              && GameAnalysis(apis: [.d3d11]).preferD3D12Arguments.isEmpty, "the switch to DirectX 12 only where both are")

        // With an anti-cheat the way never changes by itself: not after a failed start, not after a short one.
        let cheat = GameID.steam(900_777)
        let ways = [LaunchAttempt(graphics: .dxmt), LaunchAttempt(graphics: .dxvk), LaunchAttempt(graphics: .d3dmetal)]
        LaunchHealth.reset(cheat)
        LaunchHealth.recordStart(cheat, ways)
        check(!LaunchHealth.advance(cheat, ways, locked: true) && LaunchHealth.current(cheat, ways).index == 0,
              "locked: a failed start keeps its way")
        LaunchHealth.advance(cheat, ways, to: 2, locked: true)
        check(LaunchHealth.current(cheat, ways).index == 0, "locked: nor is a way picked for it")
        check(LaunchHealth.endedBriefly(cheat, ways, way: ways[0].id, locked: true) == .stays
              && LaunchHealth.current(cheat, ways).index == 0, "locked: a picture that ended soon keeps the way")
        LaunchHealth.advance(cheat, ways, to: 1)
        LaunchHealth.confirm(cheat, ways)
        check(!LaunchHealth.advance(cheat, ways, locked: true) && LaunchHealth.current(cheat, ways) == (1, false),
              "locked: a proven way that failed loses its proof and stays")
        check(LaunchHealth.advance(cheat, ways) && LaunchHealth.current(cheat, ways).index == 2, "unlocked it moves on")
        LaunchHealth.reset(cheat)

        // MARK: A crash report since the start stops the confirming (Dead Island 2, 13.12.2026)
        // Picture, crash report 21 s later, the black window stayed, the player closed it after 172 s.
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 172, playerQuit: true,
                                    crashReport: true, shortEndsBefore: 0) == .nextStart,
              "a way not proven, picture, crash report, the player quit: not confirmed, the next start takes the next way")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 172, crashReport: true,
                                    shortEndsBefore: 0) == .nextStart, "… also when the game ended by itself after a minute of picture")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: true, pictureFor: 172, playerQuit: true,
                                    crashReport: true, shortEndsBefore: 0) == .unconfirm, "a proven way loses its proof on that")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 172, playerQuit: true,
                                    shortEndsBefore: 0) == .confirm, "the player quit after a picture, no report: as before")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 90,
                                    shortEndsBefore: 0) == .confirm, "an ordinary run with a picture, no report: confirmed as before")
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: false, playerQuit: true, crashReport: true,
                                    shortEndsBefore: 0) == .keep, "no picture: the report changes nothing here (the diagnosis reads it)")
        check(LaunchHealth.mayConfirm(crashReports: 0) && !LaunchHealth.mayConfirm(crashReports: 2), "confirming needs no crash report")
        check(LaunchHealth.mayConfirm(crashReports: 0, still: .none) && !LaunchHealth.mayConfirm(crashReports: 0, still: .suspect),
              "nor while its picture may be standing still (StillPicture; the signs themselves in SelfHealTest)")
        // A still picture after the picture counts like a crash report there (14.12.2026).
        check(LaunchHealth.earlyEnd(trusted: false, graphicsFailed: false, crashed: false, drew: true, pictureFor: 90, stillPicture: true,
                                    shortEndsBefore: 0) == .nextStart, "a still picture: not confirmed, the next start takes the next way")
        check(LaunchHealth.earlyEnd(trusted: true, graphicsFailed: false, crashed: false, drew: true, pictureFor: 90, stillPicture: true,
                                    shortEndsBefore: 0) == .unconfirm, "… a proven way loses its proof")
        // The state: the way keeps its place, then the next one is taken.
        let dead = GameID.steam(900_778)
        let deadWays = [LaunchAttempt(graphics: .dxmt, arguments: ["-dx11"]), LaunchAttempt(graphics: .d3dmetal)]
        LaunchHealth.reset(dead)
        check(LaunchHealth.endedBriefly(dead, deadWays, way: deadWays[0].id, crashReport: true) == .next(1)
              && LaunchHealth.current(dead, deadWays).index == 1, "Dead Island 2: the report moves it on to the next way")
        LaunchHealth.reset(dead)

        print(failures == 0 ? "✓ all checks passed" : "\(failures) checks failed")
        exit(failures == 0 ? 0 : 1)
    }
}
