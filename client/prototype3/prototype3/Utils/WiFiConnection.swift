//
//  WiFiConnection.swift
//  prototype3
//
//  Created by Oscar Romero on 4/12/23.
//

import Foundation
import Network

// This class checks whether the status of the
// internet connection. This is helpful to decide
// whether to relocate anchors

class WiFiConnection {
    private let reconnected = "The Internet connection has been restored"
    private let lostConnection = "The Internet connection is offline"
    private let speechController: SpeechController?
    private let monitor = NWPathMonitor()
    private var viewController: UIViewController!
    private var priorStatus: NWPath.Status = .satisfied
    private var hasDisconnected = false
    private var hasUtteredDisconnected = false
    private let minDuration = DispatchTimeInterval.seconds(2) // at least 2 seconds should pass before notifying the user
    
    
    // creates the instance and guarantees that it's unique
    private static var instance: WiFiConnection?
    
    private init(controller: UIViewController) throws {
        viewController = controller
        speechController = try SpeechController.getInstance()
        monitor.pathUpdateHandler = { [self] path in
            if (priorStatus != path.status) {
                if path.status == .satisfied {
                    hasDisconnected = false
                    if (hasUtteredDisconnected) {
                        hasUtteredDisconnected = false
                        speechController?.textToSpeech(text: reconnected,
                                                       priority: .high)
                        //GUIHelper.showAlert(message: reconnected,
                        //                    controller: viewController)
                        if (viewController is BaseAnchorsViewController) {
                            (viewController as! BaseAnchorsViewController).relocate(useVoice: false)
                        }
                    }
                } else {
                    hasDisconnected = true
                    utilQueue.asyncAfter(deadline: .now() + minDuration){ [self] in
                        if (hasDisconnected) {
                            hasUtteredDisconnected = true
                            speechController?.textToSpeech(text: lostConnection,
                                                           priority: .high)
                            //GUIHelper.showAlert(message: reconnected,
                            //                    controller: viewController)
                        }
                    }
                }
                priorStatus = path.status
            }
        }
        let queue = DispatchQueue(label: "local.util.wifi", target: utilQueue)
        monitor.start(queue: queue)
    }
    
    public class func getInstance(controller: UIViewController) throws -> WiFiConnection? {
        if (instance == nil) {
            instance = try WiFiConnection(controller: controller)
        }
        return instance
    }
    
    public func isDisconnected() -> Bool {
        return priorStatus == .unsatisfied
    }
}
