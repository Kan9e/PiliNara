import Flutter
import UIKit

enum PlayerOrientation {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "pilinara/player/orientation",
                                       binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard ["inspect", "reconcile"].contains(call.method), let target = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let controller = registrar.viewController,
            let window = controller.viewIfLoaded?.window,
            let scene = window.windowScene else {
        result(["status": "unavailable", "scene": "no attached player window"])
        return
      }
      func snapshot(_ status: String) -> [String: Any] {
        ["status": status, "scene": name(scene.interfaceOrientation),
         "activation": scene.activationState.rawValue,
         "window": NSCoder.string(for: window.bounds.size),
         "phone": UIDevice.current.userInterfaceIdiom == .phone,
         "supportedMask": controller.supportedInterfaceOrientations.rawValue]
      }
      if call.method == "inspect" {
        result(snapshot("before"))
        return
      }
      guard scene.activationState == .foregroundActive else {
        result(snapshot("unavailable"))
        return
      }
      // Multitasking on iPad can legitimately give Flutter a tall landscape window.
      guard UIDevice.current.userInterfaceIdiom == .phone,
            #available(iOS 16.0, *), target != "all",
            name(scene.interfaceOrientation) != target else {
        result(snapshot("observed"))
        return
      }
      let mask: UIInterfaceOrientationMask
      switch target {
      case "portraitUp": mask = .portrait
      case "portraitDown": mask = .portraitUpsideDown
      case "landscapeLeft": mask = .landscapeLeft
      case "landscapeRight": mask = .landscapeRight
      default: result(snapshot("unknown target")); return
      }
      let before = name(scene.interfaceOrientation)
      controller.setNeedsUpdateOfSupportedInterfaceOrientations()
      window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
      var denial: NSError?
      scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { denial = $0 as NSError }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
        var state = snapshot("requested")
        state["before"] = before
        if let denial {
          state["status"] = "denied"
          state["error"] = "\(denial.domain) \(denial.code) \(denial.localizedDescription)"
        }
        result(state)
      }
    }
  }

  private static func name(_ value: UIInterfaceOrientation) -> String {
    switch value {
    case .portrait: return "portraitUp"
    case .portraitUpsideDown: return "portraitDown"
    case .landscapeLeft: return "landscapeLeft"
    case .landscapeRight: return "landscapeRight"
    default: return "unknown"
    }
  }
}
