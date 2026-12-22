import Flutter
import UIKit
import WidgetKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    if #available(iOS 16.2, *), userActivity.activityType == NSUserActivityTypeLiveActivity {
      RestNotification.shared.open()
      return
    }
    super.scene(scene, continue: userActivity)
  }
}
