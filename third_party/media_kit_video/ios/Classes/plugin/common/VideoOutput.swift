#if canImport(Flutter)
  import Flutter
#elseif canImport(FlutterMacOS)
  import FlutterMacOS
#endif

/// Ajout de Trivue : [ended] est appelé quand plus personne ne dessine, donc
/// quand mpv peut se fermer.
final class OutputLife {
  var ended: (() -> Void)?

  deinit {
    if let ended = ended { DispatchQueue.main.async(execute: ended) }
  }
}

/// Ajout de Trivue : ce que mpv appelle depuis son fil. La texture, elle,
/// pourrait déjà être en train de disparaître.
final class UpdateHook {
  let call: () -> Void

  init(_ call: @escaping () -> Void) { self.call = call }
}

// This class creates and manipulates the different types of FlutterTexture,
// handles resizing, rendering calls, and notify Flutter when a new frame is
// available to render.
//
// To improve the user experience, a worker is used to execute heavy tasks on a
// dedicated thread.
public class VideoOutput: NSObject {
  // Will be called on the main thread
  public typealias TextureUpdateCallback = (Int64, CGSize) -> Void

  private static let isSimulator: Bool = {
    let isSim: Bool
    #if targetEnvironment(simulator)
      isSim = true
    #else
      isSim = false
    #endif
    return isSim
  }()

  private let handle: OpaquePointer
  private let enableHardwareAcceleration: Bool
  private let registry: FlutterTextureRegistry
  private let textureUpdateCallback: TextureUpdateCallback
  private let worker: Worker = .init()
  let life = OutputLife()
  private var width: Int64?
  private var height: Int64?
  private var texture: ResizableTextureProtocol!
  private var textureId: Int64 = -1
  private var currentSize: CGSize = CGSize.zero
  private var disposed: Bool = false

  // Trivue : [small] remplace [hardware] quand l'image est dans la petite
  // fenêtre ou l'appli en arrière-plan. [switching] protège l'échange.
  private let switching = NSRecursiveLock()
  private var hardware: TextureHW?
  private var small: SmallRenderer?
  private var decoder = "auto-safe"

  init(
    handle: Int64,
    configuration: VideoOutputConfiguration,
    registry: FlutterTextureRegistry,
    textureUpdateCallback: @escaping TextureUpdateCallback
  ) {
    let handle = OpaquePointer(bitPattern: Int(handle))
    assert(handle != nil, "handle casting")

    self.handle = handle!
    width = configuration.width
    height = configuration.height
    enableHardwareAcceleration = configuration.enableHardwareAcceleration
    self.registry = registry
    self.textureUpdateCallback = textureUpdateCallback

    super.init()

    PictureInPicture.shared.add(self)
    let reduced = PictureInPicture.shared.reduced
    worker.enqueue {
      self._init(reduced: reduced)
    }
  }

  deinit {
    worker.cancel()

    disposed = true
    small?.dispose()
    disposeTextureId()
  }

  public func setSize(width: Int64?, height: Int64?) {
    worker.enqueue {
      self.width = width
      self.height = height
    }
  }

  /// Passe au petit rendu, sur le fil de l'image.
  func reduce() {
    worker.enqueue { [weak self] in self?.reduceNow() }
  }

  /// Rend la main une fois la puce graphique lâchée.
  func reduceNow() {
    switching.lock()
    defer { switching.unlock() }
    guard let hardware = hardware, small == nil else { return }
    let track = property("vid") ?? "auto"
    decoder = property("hwdec") ?? decoder
    let position = property("time-pos")
    mpv_set_property_string(handle, "vid", "no")
    hardware.detach()
    startSmall()
    mpv_set_property_string(handle, "vid", track == "no" ? "auto" : track)
    PictureInPicture.shared.redrawn(position)
  }

  /// Revient à la puce graphique.
  func restore() {
    worker.enqueue { [weak self] in
      guard let that = self else { return }
      that.switching.lock()
      defer { that.switching.unlock() }
      guard let small = that.small else { return }
      let track = that.property("vid") ?? "auto"
      let position = that.property("time-pos")
      mpv_set_property_string(that.handle, "vid", "no")
      small.dispose()
      that.small = nil
      that.hardware?.attach()
      that.currentSize = .zero
      mpv_set_property_string(that.handle, "hwdec", that.decoder)
      mpv_set_property_string(
        that.handle, "vid", track == "no" ? "auto" : track)
      PictureInPicture.shared.redrawn(position)
    }
  }

  private func startSmall() {
    small = SmallRenderer(handle: handle) { [weak self] in
      self?.updateCallback()
    }
    // Sans la puce graphique, les images décodées doivent être recopiées.
    mpv_set_property_string(handle, "hwdec", "videotoolbox-copy")
  }

  private func property(_ name: String) -> String? {
    guard let value = mpv_get_property_string(handle, name) else { return nil }
    defer { mpv_free(value) }
    return String(cString: value)
  }

  private func _init(reduced: Bool) {
    let enableHardwareAcceleration =
      VideoOutput.isSimulator ? false : enableHardwareAcceleration

    NSLog(
      "VideoOutput: enableHardwareAcceleration: \(enableHardwareAcceleration)"
    )

    if VideoOutput.isSimulator {
      NSLog(
        "VideoOutput: warning: hardware rendering is disabled in the iOS simulator, due to an incompatibility with OpenGL ES"
      )
    }

    if enableHardwareAcceleration {
      let hardware = TextureHW(
        handle: handle,
        detached: reduced,
        life: life,
        // Use `weak self` to prevent memory leaks
        updateCallback: { [weak self]() in
          guard let that = self else {
            return
          }
          that.updateCallback()
        }
      )
      texture = SafeResizableTexture(hardware)
      switching.lock()
      self.hardware = hardware
      if reduced { startSmall() }
      switching.unlock()
    } else {
      texture = SafeResizableTexture(
        TextureSW(
          handle: handle,
          life: life,
          // Use `weak self` to prevent memory leaks
          updateCallback: { [weak self]() in
            guard let that = self else {
              return
            }
            that.updateCallback()
          }
        )
      )
    }

    DispatchQueue.main.sync { [weak self]() in
      guard let that = self else {
        return
      }
      that.registerTextureId()
    }
  }

  // Must be run on the main thread
  private func registerTextureId() {
    // Textures must be registered on the platform thread.
    textureId = registry.register(texture)
    // textureUpdateCallback must run on the main thread
    textureUpdateCallback(textureId, CGSize(width: 0, height: 0))
  }

  private func disposeTextureId() {
    let registry_ = self.registry
    let textureId_ = self.textureId
    textureId = -1
    DispatchQueue.main.async {
      // Textures must be unregistered on the platform thread
      registry_.unregisterTexture(textureId_)
    }
  }

  public func updateCallback() {
    worker.enqueue {
      self._updateCallback()
    }
  }

  private func _updateCallback() {
    let size = videoSize

    if size.width == 0 || size.height == 0 {
      return
    }

    switching.lock()
    if let small = small {
      let pixels = disposed ? nil : small.render(size)
      switching.unlock()
      if let pixels = pixels { PictureInPicture.shared.show(pixels) }
      return
    }
    let resized = currentSize != size
    if resized {
      currentSize = size
      texture.resize(size)
    }
    if !disposed { texture.render(size) }
    switching.unlock()

    if resized {
      DispatchQueue.main.sync { [weak self] in
        guard let that = self else { return }
        // textureUpdateCallback must run on the main thread
        that.textureUpdateCallback(that.textureId, size)
      }
    }

    if disposed {
      return
    }

    if let pixels = hardware?.copyPixelBuffer()?.takeRetainedValue() {
      PictureInPicture.shared.show(pixels)
    }
    DispatchQueue.main.sync { [weak self] in
      guard let that = self else { return }
      // Textures must be marked as available from the main thread
      that.registry.textureFrameAvailable(that.textureId)
    }
  }

    private var videoSize: CGSize {
        // fixed size
        if width != nil && height != nil {
            return CGSize(
                width: Double(width!),
                height: Double(height!)
            )
        }
        
        let params = MPVHelpers.getVideoOutParams(handle)
        return CGSize(
            width: Double(width ?? (params.rotate == 0 || params.rotate == 180
                                    ? params.dw
                                    : params.dh)),
            height: Double(height ?? (params.rotate == 0 || params.rotate == 180
                                      ? params.dh
                                      : params.dw))
        )
  }
}
