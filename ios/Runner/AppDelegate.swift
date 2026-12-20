// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Platform configuration for ios/Runner/AppDelegate.swift.

import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {





  private lazy var flutterEngine: FlutterEngine = {
    let engine = FlutterEngine.init(name: "io.flutter")
    engine.run(withEntrypoint: "io.flutter")
    return engine
  }()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {



    GeneratedPluginRegistrant.register(with: flutterEngine)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
