import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// Kept alive for the life of the window.
  private var windowChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    minSize = NSSize(width: 480, height: 600)
    // Restore the frame the user left; the very first launch gets a default
    // size. The autosave name keeps it from then on, whether or not AppKit's
    // own state restoration runs.
    if !setFrameUsingName("FolioMain") {
      setContentSize(NSSize(width: 1280, height: 800))
      center()
    }
    setFrameAutosaveName("FolioMain")

    RegisterGeneratedPlugins(registry: flutterViewController)
    PdfPlugin.register(with: flutterViewController.registrar(forPlugin: "Pdf"))
    IncomingFilesPlugin.register(
      with: flutterViewController.registrar(forPlugin: "IncomingFiles"))

    let window = FlutterMethodChannel(
      name: "xyz.agle.mdviewer/window",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    window.setMethodCallHandler { [weak self] call, result in
      if call.method == "close" {
        self?.performClose(nil)
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    windowChannel = window

    super.awakeFromNib()
  }
}
