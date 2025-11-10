//
//  SessionData.swift
//  prototype3
//
//  Created by Oscar Romero on 12/23/22.
//

import Foundation
import OrderedCollections

/// This is a container for all the sessions and their corresponding anchors

public class SessionData: Codable {
    
    var data = [String: OrderedDictionary<String, AnchorData>]()
                
    public static func mapAll(_ dictionary: [String: Any]) -> SessionData? {
        var sessionData = SessionData()
        for (sessionId, session) in dictionary {
            let session = session as! [String: Any]
            sessionData.data[sessionId] = OrderedDictionary<String, AnchorData>()
            for (anchorId, anchor) in session {
                sessionData.data[sessionId]![anchorId] = AnchorData.map(anchor as! [String : Any])
            }
        }
        return sessionData
    }
    
    public static func mapSession(_ dictionary: [String: Any]) -> OrderedDictionary<String, AnchorData>? {
        var sessionData = OrderedDictionary<String, AnchorData>()
        for (anchorId, anchor) in dictionary {
            sessionData[anchorId] = AnchorData.map(anchor as! [String : Any])
        }
        return sessionData
    }        
}
