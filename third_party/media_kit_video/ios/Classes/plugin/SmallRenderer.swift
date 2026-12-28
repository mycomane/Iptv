// Ajout de Trivue : dessine l'image avec le processeur, en petit. iOS interdit
// la puce graphique dès que l'appli passe en arrière-plan.
import Accelerate
import CoreVideo
import Foundation

final class SmallRenderer {
  private static let maxWidth: CGFloat = 960

  private let updateCallback: () -> Void
  private var context: OpaquePointer?
  private var pool: CVPixelBufferPool?
  private var size = CGSize.zero

  init?(handle: OpaquePointer, updateCallback: @escaping () -> Void) {
    self.updateCallback = updateCallback
    let status = MPV_RENDER_API_TYPE_SW.withCString { api -> CInt in
      var params: [mpv_render_param] = [
        mpv_render_param(
          type: MPV_RENDER_PARAM_API_TYPE,
          data: UnsafeMutableRawPointer(mutating: api)),
        mpv_render_param(type: MPV_RENDER_PARAM_INVALID, data: nil),
      ]
      return mpv_render_context_create(&context, handle, &params)
    }
    guard status >= 0 else {
      NSLog("SmallRenderer: \(String(cString: mpv_error_string(status)))")
      return nil
    }
    mpv_render_context_set_update_callback(
      context,
      { Unmanaged<SmallRenderer>.fromOpaque($0!).takeUnretainedValue().updateCallback() },
      Unmanaged.passUnretained(self).toOpaque())
  }

  /// À appeler avant de lâcher l'objet.
  func dispose() {
    guard let context = context else { return }
    mpv_render_context_set_update_callback(context, nil, nil)
    mpv_render_context_free(context)
    self.context = nil
  }

  func render(_ video: CGSize) -> CVPixelBuffer? {
    guard let context = context, let pixels = buffer(for: video) else {
      return nil
    }
    CVPixelBufferLockBaseAddress(pixels, [])
    defer { CVPixelBufferUnlockBaseAddress(pixels, []) }
    guard let base = CVPixelBufferGetBaseAddress(pixels) else { return nil }
    var stride = CVPixelBufferGetBytesPerRow(pixels)
    var dimensions: [Int32] = [Int32(size.width), Int32(size.height)]
    let status = "bgr0".withCString { format in
      dimensions.withUnsafeMutableBytes { dimensions in
        withUnsafeMutablePointer(to: &stride) { stride -> CInt in
          var params: [mpv_render_param] = [
            mpv_render_param(
              type: MPV_RENDER_PARAM_SW_SIZE, data: dimensions.baseAddress),
            mpv_render_param(
              type: MPV_RENDER_PARAM_SW_FORMAT,
              data: UnsafeMutableRawPointer(mutating: format)),
            mpv_render_param(
              type: MPV_RENDER_PARAM_SW_STRIDE,
              data: UnsafeMutableRawPointer(stride)),
            mpv_render_param(type: MPV_RENDER_PARAM_SW_POINTER, data: base),
            mpv_render_param(type: MPV_RENDER_PARAM_INVALID, data: nil),
          ]
          return mpv_render_context_render(context, &params)
        }
      }
    }
    guard status >= 0 else { return nil }
    // mpv laisse la transparence à zéro : iOS n'afficherait rien.
    var image = vImage_Buffer(
      data: base, height: vImagePixelCount(size.height),
      width: vImagePixelCount(size.width),
      rowBytes: CVPixelBufferGetBytesPerRow(pixels))
    vImageOverwriteChannelsWithScalar_ARGB8888(
      255, &image, &image, 0x1, vImage_Flags(kvImageNoFlags))
    return pixels
  }

  private func buffer(for video: CGSize) -> CVPixelBuffer? {
    let scale = min(1, SmallRenderer.maxWidth / video.width)
    let wanted = CGSize(
      width: max(2, (video.width * scale / 2).rounded() * 2),
      height: max(2, (video.height * scale / 2).rounded() * 2))
    if pool == nil || wanted != size {
      size = wanted
      pool = nil
      let attributes: [CFString: Any] = [
        kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey: Int(size.width),
        kCVPixelBufferHeightKey: Int(size.height),
        kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary,
      ]
      CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
    }
    guard let pool = pool else { return nil }
    var pixels: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixels)
    return pixels
  }
}
