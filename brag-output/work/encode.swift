// encode <out.mp4> <audio.wav> <poster.png|-> <raw...>: 1920x1080 RGBA frames at 30 fps -> H.264 + AAC.
import AVFoundation
import AppKit
let a = CommandLine.arguments, W = 1920, H = 1080, size = W * H * 4
let out = URL(fileURLWithPath: a[1]); try? FileManager.default.removeItem(at: out)
let wr = try! AVAssetWriter(outputURL: out, fileType: .mp4); wr.shouldOptimizeForNetworkUse = true
let color = [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2]
let v = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H, AVVideoColorPropertiesKey: color,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoExpectedSourceFrameRateKey: 30, AVVideoMaxKeyFrameIntervalKey: 60]])
let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: v, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
let au = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192000])
wr.add(v); wr.add(au); wr.startWriting(); wr.startSession(atSourceTime: .zero)
let asset = AVURLAsset(url: URL(fileURLWithPath: a[2])), rd = try! AVAssetReader(asset: asset)
let ro = AVAssetReaderTrackOutput(track: asset.tracks(withMediaType: .audio)[0], outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
rd.add(ro); rd.startReading()
let g = DispatchGroup(); g.enter()
au.requestMediaDataWhenReady(on: DispatchQueue(label: "a")) { while au.isReadyForMoreMediaData { if let s = ro.copyNextSampleBuffer() { au.append(s) } else { au.markAsFinished(); g.leave(); return } } }
var poster: [UInt8]? = nil
if a[3] != "-" { poster = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: a[3]))) }
var n = 0
for f in a[4...] {
  let h = FileHandle(forReadingAtPath: f)!
  while true {
    let more: Bool = autoreleasepool {
      guard let d = try! h.read(upToCount: size), d.count == size else { return false }
      while !v.isReadyForMoreMediaData { usleep(1000) }
      var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
      CVPixelBufferLockBaseAddress(pb!, []); let dst = CVPixelBufferGetBaseAddress(pb!)!.assumingMemoryBound(to: UInt8.self), row = CVPixelBufferGetBytesPerRow(pb!)
      let src = (n == 0 && poster != nil) ? Data(poster!) : d
      src.withUnsafeBytes { p in let s = p.bindMemory(to: UInt8.self).baseAddress!
        DispatchQueue.concurrentPerform(iterations: H) { y in let o = dst + y * row, i = s + y * W * 4
          var x = 0; while x < W * 4 { o[x] = i[x + 2]; o[x + 1] = i[x + 1]; o[x + 2] = i[x]; o[x + 3] = 255; x += 4 } } }
      CVPixelBufferUnlockBaseAddress(pb!, [])
      ad.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: 30)); n += 1; return true }
    if !more { break }
  }
}
v.markAsFinished(); g.wait(); let s = DispatchSemaphore(value: 0); wr.endSession(atSourceTime: CMTime(value: CMTimeValue(n), timescale: 30)); wr.finishWriting { s.signal() }; s.wait()
print("frames", n, "status", wr.status.rawValue, wr.error.map { "\($0)" } ?? "ok")
