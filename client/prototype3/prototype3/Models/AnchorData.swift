//
//  AnchorData.swift
//  prototype3
//
//  Created by Oscar Romero on 12/21/22.
//

import Foundation

public class AnchorData: Codable, Hashable {
    
    var anchorId: String!
    var session: String!
    var anchor: String!
    var type: String!
    var category: String!
    var floor: Float!
    var properties: [String: String]!
    var links: [String: Float]!
    var batch: String!
    var shouldRelocate: Bool!
    var isRef: Bool!
    var timestamp: String!
    
    init(anchorId: String,
         session: String,
         anchor: String,
         type: String,
         category: String,
         floor: Float,
         properties: [String: String],
         links: [String: Float],
         isRef: Bool,
         batch: String="1",
         shouldRelocate: Bool=false,
         timestamp: String="") {
        self.anchorId = anchorId
        self.session = session
        self.anchor = anchor
        self.type = type
        self.category = category
        self.floor = floor
        self.properties = properties
        self.links = links
        self.batch = batch
        self.shouldRelocate = shouldRelocate
        self.isRef = isRef
        self.timestamp = timestamp
    }
    
    
    public static func map(_ dictionary: [String: Any]) -> AnchorData? {
        guard let anchorId = dictionary["anchorId"] as? String else { return nil }
        guard let session = dictionary["session"] as? String else { return nil }
        guard let anchor = dictionary["anchor"] as? String else { return nil }
        let type = dictionary["type", default: ""] as! String
        let category = dictionary["category", default: ""] as! String
        let floor = dictionary["floor", default: ""] as! Float
        let properties = dictionary["properties", default: [String: String]()] as! [String: String]
        print(dictionary["links", default: [String: Float]()] as! [String: Float])
        let links = dictionary["links", default: [String: Float]()] as! [String: Float]
        let batch = dictionary["batch", default: "1"] as! String
        let shouldRelocate = dictionary["shouldRelocate", default: false] as! Bool
        let isRef = dictionary["isRef", default: false] as! Bool
        let timestamp = dictionary["timestamp", default: ""] as! String
        
        return AnchorData(anchorId: anchorId,
                          session: session,
                          anchor: anchor,
                          type: type,
                          category: category,
                          floor: floor,
                          properties: properties,
                          links: links,
                          isRef: isRef,
                          batch: batch,
                          shouldRelocate: shouldRelocate,
                          timestamp: timestamp)
    }
    
    /// we need to do this so we can add AnchorData to a Set
    public func hash(into hasher: inout Hasher) {
        hasher.combine(anchorId)
    }
    
    public static func ==(lhs: AnchorData, rhs: AnchorData) -> Bool {
        return lhs.anchorId == rhs.anchorId && lhs.anchor == rhs.anchor
    }
            
}



extension AnchorData: CustomDebugStringConvertible {
    public var debugDescription: String {
        "anchor: \(anchor!) [\(anchorId!)]"
    }
}
