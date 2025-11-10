//
//  TransitController.swift
//  prototype3
//
//  Created by Oscar Romero on 2/12/24.
//

import Foundation


class TransitController {
    public var enabled = true
    var speechController: SpeechController!
    var buses = [String: TimeInterval]()
    var tic = 0 // a counter that thriggers both fetch and consumeRealTime every <interval> seconds
    var interval = DispatchTimeInterval.seconds(5) // consumeRealTime is triggered every 5 secs (tic time)
    var numTics = 6 // fetch is triggered every 6 tics, that is, 6 x 5 = 30 secs
    var approachingTime = TimeInterval(5) // only utter buses that arrive in 5 secs
    // creates the instance and guarantees that it's unique
    private static var instance: TransitController?
    
    private init (speech speechController: SpeechController) {
        self.speechController = speechController
        consumeRealTime()
    }
    
    public class func getInstace(speech speechController: SpeechController) -> TransitController {
        if (instance == nil) {
            instance = TransitController(speech: speechController)
        }
        return instance!
    }
        
    func fetch(){
        networkQueue.asyncAfter(deadline: .now() + interval, execute: { [self] in
            if (enabled && tic % numTics == 0) {
                let json = Utils.makeRequest(host: Globals.conv,
                                             path: "fetch-buses",
                                             postString: [:],
                                             doSync: true)
                let result = Utils.fromJsonToDict(text: json)
                buses.removeAll()
                for (bus, time) in result! {
                    // update the real-time arrivals
                    buses[bus] = TimeInterval(time as! Int)
                }
                //print("<<>>! fetch. buses: \(buses)")
            }
            fetch()
        })
    }
    
    
    func consumeRealTime() {
        networkQueue.asyncAfter(deadline: .now() + interval, execute: { [self] in
            let currentTimeInterval = Date().timeIntervalSince1970
            var toRemove = [String]()
            for (bus, time) in buses {
                if (time - currentTimeInterval <= approachingTime) {
                    coreWorkflowQueue.async(){ [self] in
                        speechController.textToSpeech(text: "Bus \(bus) is arriving",
                                                      priority: .high)
                    }
                    toRemove.append(bus)
                }
            }
            for bus in toRemove {
                buses.removeValue(forKey: bus)
            }
            //print("<<>>! consumeRealTime. buses: \(buses)")
            tic += 1
            consumeRealTime()
        })
    }
}
