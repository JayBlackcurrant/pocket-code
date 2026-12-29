import AVFoundation
import AppKit
let a = CommandLine.arguments, asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let v = asset.tracks(withMediaType: .video)[0], au = asset.tracks(withMediaType: .audio)
let r = try! AVAssetReader(asset: asset), o = AVAssetReaderTrackOutput(track: v, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
r.add(o); r.startReading(); var n = 0, bad = 0, prev = -1.0
while let s = o.copyNextSampleBuffer() { let t = CMSampleBufferGetPresentationTimeStamp(s).seconds; if n > 0 && abs(t - prev - 1/30) > 0.002 { bad += 1 }; prev = t; n += 1 }
print("decoded frames", n, "timing gaps", bad, "size", v.naturalSize, "fps", v.nominalFrameRate, "video s", v.timeRange.duration.seconds, "audio s", au.map { $0.timeRange.duration.seconds })
let g = AVAssetImageGenerator(asset: asset); g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
for f in a[2...] { let i = try! g.copyCGImage(at: CMTime(value: CMTimeValue(Int(f)!), timescale: 30), actualTime: nil)
  try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "stills/\(f).png")) }
