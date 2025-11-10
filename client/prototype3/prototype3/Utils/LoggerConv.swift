//
//  LoggerConv.swift
//  prototype3
//
//  Created by Oscar Romero on 2/24/23.
//

import Foundation

// This class logs conversational turns (user and system turns)
// to the server using a conversation id (current time)

public class LoggerConv {
    var log: [Any]!
    var conversationId = ""
    
    // creates the instance and guarantees that it's unique
    private static let instance = LoggerConv()
    
    private init() {
        log = []
    }
    
    public func reset() {
        log = []
    }
    
    public class func getInstance() -> LoggerConv {
        return instance
    }
    
    public func setConvId(_ session: String){
        conversationId = "\(Utils.getTimestamp(format: "MM.dd.YY_HH.mm.SS"))__\(session)"
        reset()
    }
        
    
    public func addUserTurn(utterance: String, intent: String, entity: String, controller: UIViewController) {
        var entry = [String: String]()
        entry["speaker"] = "USER"
        entry["utterance"] = utterance
        entry["intent"] = intent
        entry["entity"] = entity
        log.append(entry)
        do {
            Utils.makeRequest(host: Globals.conv,
                              path: "add-log",
                              postString: ["conversation": conversationId, "entry": try Utils.toJsonAnyEncodable(entry as AnyObject)],
                              doSync: false)
        } catch {
            GUIHelper.showAlert(message: "User turn cannot be encoded to json", controller: controller)
        }
    }
    
    public func addSystemTurn(turn: AnyObject, controller: UIViewController) {
        log.append(turn)
        var turn = turn
        do {
            Utils.makeRequest(host: Globals.conv,
                              path: "add-log",
                              postString: ["conversation": conversationId, "entry": try Utils.toJsonAnyEncodable(turn)],
                              doSync: false)
        } catch {
            GUIHelper.showAlert(message: "System turn cannot be encoded to json", controller: controller)
        }
    }
    
    public func getConversationId() -> String {
        return conversationId
    }
}


