import Foundation
import UIKit
import WebKit
import Capacitor
import UserNotifications

/// MedReminderBridgePlugin — iOS counterpart of the Android shell's native
/// surface for Medication Reminder: `BillingBridge` (Play Billing) +
/// `AndroidBridge` (the MainActivity Bridge surfaces the shipped web core
/// actually calls: scheduleAlarm / cancelAlarm / notifStatus /
/// requestNotifs / setSubScreen, plus saveTextFile / saveBlob for the
/// export path). A document-start user script defines both objects with
/// the exact JS-facing names/signatures the core calls; StoreKit 2
/// (product medreminder_pro_unlock, $0.99 non-consumable) backs billing
/// and UNUserNotificationCenter backs the reminder alarms, so the core
/// runs unchanged apart from the approved iOS cuts (promo-code entry
/// removed; store wording). Billing state is pushed through
/// `window.__onBilling` as a JSON string, matching the Android push
/// format:
///   {"owned": <bool>, "status": ..., "price": "...", "debug": "..."}
/// The core reads notification status synchronously (notifStatus()), so
/// it is served from a JS-side cache that native seeds at document start
/// and refreshes on every change — the same mirror pattern as the EMS
/// Field Calc port. Blob-anchor downloads (the core's CSV / PDF export
/// and JSON backup path) are intercepted exactly like the Android
/// shell's BLOB_SHIM and routed to the share sheet via saveBlob.
/// Safe-area insets are pushed through `window.__setInsets`, mirroring
/// the Android shell's CSS-var transport. The core's promo-code entry is
/// cut from the iOS copy (Jim's 2026-12-02 ruling: promo-code entry
/// never ships on iOS), so the promo grant path has no writer on this
/// platform and a restored Android backup's entitlement field is simply
/// ignored (shape-tolerated, never applied).
@objc(MedReminderBridgePlugin)
public class MedReminderBridgePlugin: CAPPlugin, CAPBridgedPlugin,
    UNUserNotificationCenterDelegate {

    public let identifier = "MedReminderBridgePlugin"
    public let jsName = "MedReminderBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "billingBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRefresh", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveTextFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveBlob", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "scheduleAlarm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cancelAlarm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestNotifs", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "syncNotifStatus", returnType: CAPPluginReturnPromise)
    ]

    private static let shimJS = #"""
(function(){
  if (window.BillingBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.MedReminderBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.__mrBillingState = '';
  window.__mrNotifStatus = 'prompt';
  window.BillingBridge = {
    getState: function(){ callNative('billingRefresh', {}); return window.__mrBillingState || ''; },
    refresh: function(){ callNative('billingRefresh', {}); },
    buy: function(){ callNative('billingBuy', {}); },
    restore: function(){ callNative('billingRestore', {}); }
  };
  window.AndroidBridge = {
    saveTextFile: function(name, content){ callNative('saveTextFile', {name: name || 'export.txt', content: content || ''}); },
    saveBlob: function(b64, name){ callNative('saveBlob', {base64: b64 || '', name: name || 'export.txt'}); },
    setSubScreen: function(sub){ window.__mrSubScreen = sub; },
    scheduleAlarm: function(id, delayMs, title, body){ callNative('scheduleAlarm', {id: id, delayMs: delayMs, title: title || '', body: body || ''}); },
    cancelAlarm: function(id){ callNative('cancelAlarm', {id: id}); },
    notifStatus: function(){ callNative('syncNotifStatus', {}); return window.__mrNotifStatus || 'prompt'; },
    requestNotifs: function(){ callNative('requestNotifs', {}); }
  };
  // Blob-download shim — mirrors the Android shell's BLOB_SHIM exactly:
  // intercept <a download> clicks on blob: URLs and hand the bytes to native.
  function blobToB64(blob, cb){ var r = new FileReader(); r.onload = function(){ cb((r.result || '').split(',')[1] || ''); }; r.readAsDataURL(blob); }
  document.addEventListener('click', function(e){
    var a = e.target && e.target.closest ? e.target.closest('a[download]') : null;
    if (!a) return;
    var href = a.getAttribute('href') || '';
    if (href.indexOf('blob:') === 0) {
      e.preventDefault();
      fetch(href).then(function(r){ return r.blob(); }).then(function(b){
        blobToB64(b, function(b64){ try { window.AndroidBridge.saveBlob(b64, a.getAttribute('download') || 'export.txt'); } catch(x){} });
      }).catch(function(){});
    }
  }, true);
  // Safe-area insets -> the page's __setInsets transport (Android parity).
  function probeInsets(){ try {
    var d = document.createElement('div');
    d.style.cssText = 'position:fixed;top:0;left:0;width:0;visibility:hidden;padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)';
    (document.documentElement || document.body).appendChild(d);
    var cs = getComputedStyle(d);
    var t = parseFloat(cs.paddingTop) || 0, b = parseFloat(cs.paddingBottom) || 0;
    d.remove();
    if (window.__setInsets) window.__setInsets(Math.round(t), Math.round(b));
  } catch(e){} }
  document.addEventListener('DOMContentLoaded', function(){ probeInsets(); setTimeout(probeInsets, 600); });
  window.addEventListener('resize', probeInsets);
})();
"""#

    private let store = StoreKitManager()

    override public func load() {
        if let webView = bridge?.webView {
            webView.configuration.userContentController.addUserScript(
                WKUserScript(source: MedReminderBridgePlugin.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        UNUserNotificationCenter.current().delegate = self
        store.onState = { [weak self] json in self?.pushBilling(json) }
        store.onToast = { [weak self] msg in self?.toast(msg) }
        store.refresh()
        refreshNotifCache()
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        for delay in [2.0, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.pushBilling(self.store.stateJSON())
                self.refreshNotifCache()
            }
        }
    }

    @objc private func appDidBecomeActive() {
        store.refresh()
        refreshNotifCache()
        eval("window.__onNativeResume&&window.__onNativeResume()")
    }

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.bridge?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func jsStringLiteral(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }

    private func pushBilling(_ json: String) {
        eval("window.__mrBillingState=\(jsStringLiteral(json));window.__onBilling&&window.__onBilling(\(jsStringLiteral(json)))")
    }

    private func pushNotifStatus(_ status: String) {
        eval("window.__mrNotifStatus=\(jsStringLiteral(status))")
    }

    private func toast(_ msg: String) {
        eval("window.toast&&window.toast(\(jsStringLiteral(msg)))")
    }

    private func refreshNotifCache() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let s: String
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: s = "granted"
            case .denied: s = "denied"
            default: s = "prompt"
            }
            self?.pushNotifStatus(s)
        }
    }

    // MARK: - Billing

    @objc func billingBuy(_ call: CAPPluginCall) { store.buy(); call.resolve() }
    @objc func billingRestore(_ call: CAPPluginCall) { store.restore(); call.resolve() }
    @objc func billingRefresh(_ call: CAPPluginCall) { store.refresh(); call.resolve() }

    // MARK: - File export (share sheet)

    private func presentShare(items: [Any], _ call: CAPPluginCall) {
        DispatchQueue.main.async { [weak self] in
            guard let vc = self?.bridge?.viewController else { call.resolve(); return }
            let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = activity.popoverPresentationController {
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            }
            vc.present(activity, animated: true, completion: nil)
            call.resolve()
        }
    }

    @objc func saveTextFile(_ call: CAPPluginCall) {
        let name = call.getString("name") ?? "export.txt"
        let content = call.getString("content") ?? ""
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            presentShare(items: [url], call)
        } catch {
            presentShare(items: [content], call)
        }
    }

    @objc func saveBlob(_ call: CAPPluginCall) {
        let name = call.getString("name") ?? "export.txt"
        let base64 = call.getString("base64") ?? ""
        guard let data = Data(base64Encoded: base64) else {
            presentShare(items: [base64], call)
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            presentShare(items: [url], call)
        } catch {
            call.resolve()
        }
    }

    // MARK: - Reminder alarms (AndroidBridge surface)
    //
    // Android arms one exact one-shot alarm per medication (its next dose)
    // with AlarmManager and re-arms on every state change; the iOS
    // equivalent is a one-shot UNTimeIntervalNotificationTrigger request
    // per alarm id. Scheduling with an id that is already pending
    // replaces it, matching Android's FLAG_UPDATE_CURRENT semantics, and
    // cancelAlarm drops the pending request for that id. iOS needs no
    // reboot re-arm store: pending requests persist across restarts by
    // themselves.

    private func alarmIdentifier(_ id: Int) -> String { "medalarm-\(id)" }

    @objc func scheduleAlarm(_ call: CAPPluginCall) {
        let id = call.getInt("id") ?? 0
        let delayMs = call.getDouble("delayMs") ?? 0
        let content = UNMutableNotificationContent()
        content.title = (call.getString("title") ?? "").isEmpty
            ? "Medication reminder" : (call.getString("title") ?? "")
        content.body = call.getString("body") ?? ""
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(delayMs / 1000.0, 1.0), repeats: false)
        let request = UNNotificationRequest(identifier: alarmIdentifier(id),
                                            content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        call.resolve()
    }

    @objc func cancelAlarm(_ call: CAPPluginCall) {
        let id = call.getInt("id") ?? 0
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [alarmIdentifier(id)])
        call.resolve()
    }

    @objc func requestNotifs(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
                self?.refreshNotifCache()
            }
        call.resolve()
    }

    @objc func syncNotifStatus(_ call: CAPPluginCall) {
        refreshNotifCache()
        call.resolve()
    }

    // MARK: - UNUserNotificationCenterDelegate

    public func userNotificationCenter(_ center: UNUserNotificationCenter,
                                       willPresent notification: UNNotification,
                                       withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
