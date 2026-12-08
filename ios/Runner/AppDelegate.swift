import AudioToolbox
import CoreLocation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Created at launch so that a location event which relaunches a terminated
    // app has a delegate to be delivered to.
    _ = JourneyMonitor.shared
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "my_assistant/ios_journey",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      JourneyMonitor.shared.handle(call, result: result)
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if notification.request.identifier.hasPrefix(JourneyMonitor.notificationPrefix) {
      completionHandler([.banner, .list, .sound])
    } else {
      super.userNotificationCenter(
        center, willPresent: notification, withCompletionHandler: completionHandler)
    }
  }

  override func applicationWillTerminate(_ application: UIApplication) {
    JourneyMonitor.shared.warnAboutTermination()
    super.applicationWillTerminate(application)
  }
}

/// Background half of the destination alarm. iOS does not allow timed location
/// checks while suspended, so this relies on region monitoring around the
/// destination, backed up by significant location changes. Neither is
/// continuous tracking, and both can relaunch a terminated app.
final class JourneyMonitor: NSObject, CLLocationManagerDelegate {
  static let shared = JourneyMonitor()
  static let notificationPrefix = "destination_alarm"

  private static let regionId = "destination"
  private static let journeyKey = "journeyMonitor.journey"
  private static let rungKey = "journeyMonitor.rungId"
  private static let soundName = "destination_alarm.wav"
  /// One notification sound lasts at most 30 s, so the alarm is repeated.
  private static let repeats = 10
  private static let repeatSpacing: TimeInterval = 30

  private let manager = CLLocationManager()
  private let defaults = UserDefaults.standard
  private var vibration: Timer?

  override private init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "arm":
      arm(arguments)
      result(manager.authorizationStatus == .authorizedAlways)
    case "ring":
      guard let id = arguments["id"] as? String,
        let title = arguments["title"] as? String,
        let body = arguments["body"] as? String
      else {
        result(FlutterError(code: "arguments", message: "Missing alarm details", details: nil))
        return
      }
      ring(id: id, title: title, body: body) { error in
        result(error.map { FlutterError(code: "alarm", message: $0.localizedDescription, details: nil) })
      }
    case "hasRung":
      let rung = defaults.string(forKey: Self.rungKey)
      result(rung != nil && rung == arguments["id"] as? String)
    case "disarm":
      disarm()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func arm(_ journey: [String: Any]) {
    defaults.set(journey, forKey: Self.journeyKey)
    prepareSound()
    manager.requestAlwaysAuthorization()
    startMonitoring()
  }

  private func startMonitoring() {
    guard let journey = defaults.dictionary(forKey: Self.journeyKey),
      let latitude = journey["latitude"] as? Double,
      let longitude = journey["longitude"] as? Double,
      let radius = journey["radius"] as? Double
    else { return }
    guard CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else {
      warn("This device cannot monitor the destination in the background.")
      return
    }
    let region = CLCircularRegion(
      center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
      radius: min(radius, manager.maximumRegionMonitoringDistance),
      identifier: Self.regionId
    )
    region.notifyOnExit = false
    manager.startMonitoring(for: region)
    // Entry events are not sent to someone who is already inside.
    manager.requestState(for: region)
    if CLLocationManager.significantLocationChangeMonitoringAvailable() {
      manager.startMonitoringSignificantLocationChanges()
    }
  }

  private func stopMonitoring() {
    for region in manager.monitoredRegions where region.identifier == Self.regionId {
      manager.stopMonitoring(for: region)
    }
    manager.stopMonitoringSignificantLocationChanges()
  }

  private func disarm() {
    stopMonitoring()
    defaults.removeObject(forKey: Self.journeyKey)
    defaults.removeObject(forKey: Self.rungKey)
    vibration?.invalidate()
    vibration = nil
    let ids = (0..<Self.repeats).map { "\(Self.notificationPrefix)_\($0)" }
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: ids)
    center.removeDeliveredNotifications(withIdentifiers: ids)
  }

  /// The single place the alarm is raised, so it happens once per journey no
  /// matter whether Dart, the region or a location change detects arrival.
  private func ring(
    id: String, title: String, body: String, completion: @escaping (Error?) -> Void
  ) {
    startVibrating()
    if defaults.string(forKey: Self.rungKey) == id {
      completion(nil)
      return
    }
    defaults.set(id, forKey: Self.rungKey)
    stopMonitoring()
    prepareSound()

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = UNNotificationSound(named: UNNotificationSoundName(Self.soundName))
    content.interruptionLevel = .timeSensitive

    let center = UNUserNotificationCenter.current()
    for index in 0..<Self.repeats {
      let delay = 1 + Double(index) * Self.repeatSpacing
      let request = UNNotificationRequest(
        identifier: "\(Self.notificationPrefix)_\(index)",
        content: content,
        trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
      )
      center.add(request) { [weak self] error in
        guard index == 0 else { return }
        DispatchQueue.main.async {
          // Forget the attempt so that it is retried.
          if error != nil { self?.defaults.removeObject(forKey: Self.rungKey) }
          completion(error)
        }
      }
    }
  }

  private func ringFromBackground() {
    guard let journey = defaults.dictionary(forKey: Self.journeyKey),
      let id = journey["id"] as? String,
      let name = journey["name"] as? String,
      defaults.string(forKey: Self.rungKey) != id
    else { return }
    ring(id: id, title: "Wake up! Near \(name)", body: "You are within 5 km of your destination.") {
      [weak self] error in
      if error != nil { self?.startMonitoring() }
    }
  }

  /// Vibrates for as long as the app is on screen and the alarm is not stopped.
  private func startVibrating() {
    guard vibration == nil, UIApplication.shared.applicationState == .active else { return }
    vibration = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
      AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }
  }

  func warnAboutTermination() {
    guard let journey = defaults.dictionary(forKey: Self.journeyKey),
      defaults.string(forKey: Self.rungKey) != journey["id"] as? String
    else { return }
    warn(
      manager.authorizationStatus == .authorizedAlways
        ? "The app was closed. Reopen it for more reliable checks."
        : "The app was closed and cannot ring the alarm. Reopen it."
    )
  }

  private func warn(_ message: String) {
    let content = UNMutableNotificationContent()
    content.title = "Journey alarm needs attention"
    content.body = message
    content.sound = .default
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: "journey_warning", content: content, trigger: nil))
  }

  /// Writes a 28 s two-tone alarm where notification sounds are looked up.
  private func prepareSound() {
    let files = FileManager.default
    guard let library = files.urls(for: .libraryDirectory, in: .userDomainMask).first else {
      return
    }
    let folder = library.appendingPathComponent("Sounds")
    let file = folder.appendingPathComponent(Self.soundName)
    if files.fileExists(atPath: file.path) { return }

    let rate = 22050
    let count = rate * 28
    var data = Data()
    func text(_ value: String) { data.append(contentsOf: value.utf8) }
    func number<T: FixedWidthInteger>(_ value: T) {
      withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
    }
    text("RIFF")
    number(UInt32(36 + count * 2))
    text("WAVEfmt ")
    number(UInt32(16))
    number(UInt16(1))  // PCM
    number(UInt16(1))  // mono
    number(UInt32(rate))
    number(UInt32(rate * 2))
    number(UInt16(2))
    number(UInt16(16))
    text("data")
    number(UInt32(count * 2))
    for sample in 0..<count {
      let time = Double(sample) / Double(rate)
      let quarter = Int(time * 4)
      let pitch = quarter % 2 == 0 ? 880.0 : 1320.0
      let audible = quarter % 8 < 6
      let wave = sin(2 * Double.pi * pitch * time) >= 0 ? 1.0 : -1.0
      number(Int16(audible ? wave * 30000 : 0))
    }
    try? files.createDirectory(at: folder, withIntermediateDirectories: true)
    try? data.write(to: file)
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if manager.authorizationStatus == .authorizedAlways { startMonitoring() }
  }

  func locationManager(
    _ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion
  ) {
    if region.identifier == Self.regionId, state == .inside { ringFromBackground() }
  }

  func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
    if region.identifier == Self.regionId { ringFromBackground() }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let journey = defaults.dictionary(forKey: Self.journeyKey),
      let latitude = journey["latitude"] as? Double,
      let longitude = journey["longitude"] as? Double,
      let radius = journey["radius"] as? Double,
      let location = locations.last,
      location.horizontalAccuracy >= 0,
      -location.timestamp.timeIntervalSinceNow < 120
    else { return }
    let distance = location.distance(from: CLLocation(latitude: latitude, longitude: longitude))
    // Very coarse fixes are left to region monitoring.
    if distance <= radius && location.horizontalAccuracy <= 1000 {
      ringFromBackground()
    }
  }

  func locationManager(
    _ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error
  ) {
    warn("Background monitoring failed. Keep the app open.")
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // Transient failures are expected; the region stays monitored.
  }
}
