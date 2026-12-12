import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    minSize = NSSize(width: 480, height: 600)
    // Only the very first launch gets a default size; afterwards AppKit
    // restores the user's own window frame.
    if !UserDefaults.standard.bool(forKey: "folio.didSizeFirstWindow") {
      UserDefaults.standard.set(true, forKey: "folio.didSizeFirstWindow")
      setContentSize(NSSize(width: 1280, height: 800))
      center()
    }

    RegisterGeneratedPlugins(registry: flutterViewController)
    PdfPlugin.register(with: flutterViewController.registrar(forPlugin: "Pdf"))
    IncomingFilesPlugin.register(
      with: flutterViewController.registrar(forPlugin: "IncomingFiles"))

    super.awakeFromNib()
  }
}
