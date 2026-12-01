import CoreGraphics; import ImageIO; import Foundation
// bbox <base.png> <shot.png>: pixel box "x y w h" where shot differs from base (ignoring btop's quadrant,
// the bar row and the editor status line, which change by themselves), padded by 20 px.
func load(_ p: String) -> (Int, Int, [UInt8]) {
  let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!
  let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
  let w = img.width, h = img.height
  var buf = [UInt8](repeating: 0, count: w * h * 4)
  let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
  return (w, h, buf)
}
let (w, h, a) = load(CommandLine.arguments[1]); let (_, _, b) = load(CommandLine.arguments[2])
var minX = w, minY = h, maxX = 0, maxY = 0
var cols = [Int](repeating: 0, count: w), rows = [Int](repeating: 0, count: h)
for y in stride(from: 0, to: h, by: 2) {
  if y < 64 || y > h - 70 { continue }
  for x in stride(from: 0, to: w, by: 2) {
    if x < w / 2 && y > h / 2 { continue }
    let i = (y * w + x) * 4
    let d = abs(Int(a[i]) - Int(b[i])) + abs(Int(a[i+1]) - Int(b[i+1])) + abs(Int(a[i+2]) - Int(b[i+2]))
    if d > 40 { cols[x] += 1; rows[y] += 1 }
  }
}
// keep only rows/cols with a real run of differences (a panel), not stray cursor/clock pixels
for x in 0..<w where cols[x] > 20 { minX = min(minX, x); maxX = max(maxX, x) }
for y in 0..<h where rows[y] > 20 { minY = min(minY, y); maxY = max(maxY, y) }
let p = 20
let x0 = max(0, minX - p), y0 = max(0, minY - p), x1 = min(w, maxX + p), y1 = min(h, maxY + p)
print(x0, y0, x1 - x0, y1 - y0)
