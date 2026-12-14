import UIKit
import Capacitor

/// Bridge view controller for Medication Reminder. Registers the
/// app-local MedReminderBridgePlugin plugin before the page loads.
class ViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(MedReminderBridgePlugin())
    }
}
