// Encoder limits of this Mac for the VR stream, without a game: VideoToolbox with the settings of
// TrailBridge's streamer, a moving synthetic picture, time from submitting a frame to its output.
//   swiftc -O -o /tmp/encbench engine/vr/encbench.swift
//   encbench <h264|hevc|hevc10> <width> <height> <fps, 0 = as fast as it goes> <seconds> <Mbit/s>
//            [sessions side by side = 1] [low-latency rate control = 1] [bgra|nv12]
import Foundation
import VideoToolbox
import CoreVideo

let a = CommandLine.arguments
guard a.count >= 7 else { print("usage"); exit(2) }
let codecName = a[1], width = Int(a[2])!, height = Int(a[3])!, fps = Int(a[4])!, seconds = Double(a[5])!, mbit = Int(a[6])!
let sessions = a.count > 7 ? Int(a[7])! : 1
let lowLatency = a.count > 8 ? a[8] == "1" : true
let nv12 = a.count > 9 && a[9] == "nv12"
let codec: CMVideoCodecType = codecName == "h264" ? kCMVideoCodecType_H264 : kCMVideoCodecType_HEVC
let profile: CFString = codecName == "h264" ? kVTProfileLevel_H264_High_AutoLevel
    : codecName == "hevc10" ? kVTProfileLevel_HEVC_Main10_AutoLevel : kVTProfileLevel_HEVC_Main_AutoLevel

// One detailed source image with a margin; every frame is a shifted crop (a head turn), plus a moving block.
let margin = 256, sw = width + margin, sh = height + margin
var source = [UInt8](repeating: 0, count: sw * sh * 4)
var seed: UInt64 = 0x9E3779B97F4A7C15
func rnd() -> UInt64 { seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17; return seed }
let cell = 24, gw = sw / cell + 2, gh = sh / cell + 2
var grid = [Float](repeating: 0, count: gw * gh * 3)
for i in 0..<grid.count { grid[i] = Float(rnd() & 0xFF) }
for y in 0..<sh {
    let gy = y / cell, fy = Float(y % cell) / Float(cell)
    for x in 0..<sw {
        let gx = x / cell, fx = Float(x % cell) / Float(cell)
        let fine = Float((x * 7 + y * 13) % 17) * 1.5          // fine texture on top of the smooth part
        for c in 0..<3 {
            let p00 = grid[(gy * gw + gx) * 3 + c], p10 = grid[(gy * gw + gx + 1) * 3 + c]
            let p01 = grid[((gy + 1) * gw + gx) * 3 + c], p11 = grid[((gy + 1) * gw + gx + 1) * 3 + c]
            let v = (p00 * (1 - fx) + p10 * fx) * (1 - fy) + (p01 * (1 - fx) + p11 * fx) * fy
            source[(y * sw + x) * 4 + c] = UInt8(max(0, min(255, v * 0.8 + fine)))
        }
        source[(y * sw + x) * 4 + 3] = 255
    }
}
let frameCount = 24
var buffers: [CVPixelBuffer] = []
let attrs: [CFString: Any] = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferMetalCompatibilityKey: true]
for f in 0..<frameCount {
    var pb: CVPixelBuffer?
    CVPixelBufferCreate(nil, width, height, nv12 ? kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange : kCVPixelFormatType_32BGRA,
        attrs as CFDictionary, &pb)
    let buffer = pb!
    CVPixelBufferLockBaseAddress(buffer, [])
    let dx = (f * 9) % margin, dy = (f * 4) % margin
    let bx = (f * 37) % (width - 200), by = height / 3
    if nv12 {
        let yBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 0)!.assumingMemoryBound(to: UInt8.self)
        let yStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let cBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 1)!.assumingMemoryBound(to: UInt8.self)
        let cStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
        source.withUnsafeBufferPointer { src in
            for y in 0..<height {
                let row = ((y + dy) * sw + dx) * 4
                for x in 0..<width {
                    let b = Int(src[row + x * 4]), g = Int(src[row + x * 4 + 1]), r = Int(src[row + x * 4 + 2])
                    yBase[y * yStride + x] = UInt8(16 + (66 * r + 129 * g + 25 * b) >> 8)
                    if y & 1 == 0, x & 1 == 0 {
                        cBase[(y / 2) * cStride + x] = UInt8(128 + (-38 * r - 74 * g + 112 * b) >> 8)
                        cBase[(y / 2) * cStride + x + 1] = UInt8(128 + (112 * r - 94 * g - 18 * b) >> 8)
                    }
                }
            }
        }
        for y in by..<(by + 160) { memset(yBase + y * yStride + bx, Int32(40 + f * 8), 200) }
    } else {
        let base = CVPixelBufferGetBaseAddress(buffer)!, stride = CVPixelBufferGetBytesPerRow(buffer)
        source.withUnsafeBytes { src in
            for y in 0..<height {
                memcpy(base + y * stride, src.baseAddress! + ((y + dy) * sw + dx) * 4, width * 4)
            }
        }
        for y in by..<(by + 160) { memset(base + y * stride + bx * 4, Int32(40 + f * 8), 200 * 4) }
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    buffers.append(buffer)
}

final class Run {
    var session: VTCompressionSession!
    var times: [Double] = []
    var bytes = 0
    var pending = 0
    let lock = NSLock()
    let idle = DispatchSemaphore(value: 0)
}
func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e6 }

func makeRun() -> Run {
    let run = Run()
    var spec: [CFString: Any] = [kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: kCFBooleanTrue!]
    if lowLatency { spec[kVTVideoEncoderSpecification_EnableLowLatencyRateControl] = kCFBooleanTrue }
    var s: VTCompressionSession?
    let status = VTCompressionSessionCreate(allocator: nil, width: Int32(width), height: Int32(height), codecType: codec,
        encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil, compressedDataAllocator: nil,
        outputCallback: nil, refcon: nil, compressionSessionOut: &s)
    guard status == noErr, let session = s else { print("create failed \(status)"); exit(1) }
    func set(_ k: CFString, _ v: CFTypeRef) { _ = VTSessionSetProperty(session, key: k, value: v) }
    set(kVTCompressionPropertyKey_RealTime, kCFBooleanTrue)
    set(kVTCompressionPropertyKey_ProfileLevel, profile)
    if codecName == "h264" { set(kVTCompressionPropertyKey_H264EntropyMode, kVTH264EntropyMode_CABAC) }
    set(kVTCompressionPropertyKey_AllowFrameReordering, kCFBooleanFalse)
    set(kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality, kCFBooleanTrue)
    let bitrate = mbit * 1_000_000 / sessions
    set(kVTCompressionPropertyKey_AverageBitRate, NSNumber(value: bitrate))
    set(kVTCompressionPropertyKey_DataRateLimits, [NSNumber(value: bitrate / 8 * 5 / 4), NSNumber(value: 1)] as CFArray)
    let rate = fps > 0 ? fps : 72
    set(kVTCompressionPropertyKey_ExpectedFrameRate, NSNumber(value: rate))
    set(kVTCompressionPropertyKey_MaxKeyFrameInterval, NSNumber(value: rate * 2))
    VTCompressionSessionPrepareToEncodeFrames(session)
    run.session = session
    return run
}

func encode(_ run: Run, _ index: Int) {
    let started = now()
    run.lock.lock(); run.pending += 1; run.lock.unlock()
    let pts = CMTime(value: CMTimeValue(index), timescale: CMTimeScale(fps > 0 ? fps : 72))
    let status = VTCompressionSessionEncodeFrame(run.session, imageBuffer: buffers[index % frameCount], presentationTimeStamp: pts,
        duration: .invalid, frameProperties: nil, infoFlagsOut: nil) { status, _, sample in
        let done = now()
        run.lock.lock()
        if status == noErr, let sample, let block = CMSampleBufferGetDataBuffer(sample) {
            run.times.append(done - started); run.bytes += CMBlockBufferGetDataLength(block)
        }
        run.pending -= 1
        run.lock.unlock()
        run.idle.signal()
    }
    if status != noErr { print("encode failed \(status)"); exit(1) }
}

let runs = (0..<sessions).map { _ in makeRun() }
let begin = now()
var index = 0
if fps > 0 {
    let interval = 1000.0 / Double(fps)
    while now() - begin < seconds * 1000 {
        for run in runs { encode(run, index) }
        index += 1
        let next = begin + Double(index) * interval
        let wait = next - now()
        if wait > 0 { usleep(UInt32(wait * 1000)) }
    }
} else {
    while now() - begin < seconds * 1000 {            // free run: next frame as soon as the last one is out
        for run in runs { encode(run, index) }
        for run in runs { run.idle.wait() }
        index += 1
    }
}
for run in runs { VTCompressionSessionCompleteFrames(run.session, untilPresentationTimeStamp: .invalid) }
let elapsed = (now() - begin) / 1000
var all: [Double] = []; var bytes = 0
for run in runs { all += run.times.dropFirst(10); bytes += run.bytes }
all.sort()
func pct(_ p: Double) -> Double { all.isEmpty ? 0 : all[min(all.count - 1, Int(Double(all.count) * p))] }
let label = "\(codecName) \(width)x\(height)" + (sessions > 1 ? " x\(sessions)" : "") + (lowLatency ? "" : " noLL") + (nv12 ? " nv12-in" : "")
print(String(format: "%@ | %@ | frames %d | out %.1f fps | encode p50 %.1f p95 %.1f p99 %.1f ms | %.0f Mbit/s",
    label, fps > 0 ? "\(fps) Hz" : "free", index, Double(index) / elapsed, pct(0.5), pct(0.95), pct(0.99),
    Double(bytes) * 8 / elapsed / 1e6))
