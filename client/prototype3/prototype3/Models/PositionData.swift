//
//  Position.swift
//  prototype3
//
//  Created by Oscar Romero on 9/21/23.
//

import Foundation

import Foundation

public class PositionData: Hashable {
    
    var id: String!
    var screenPoint: CGPoint!
    var worldPoint: SCNVector3!
    var distance: Float!
    
    init(id: String,
         screenPoint: CGPoint,
         worldPoint: SCNVector3,
         distance: Float) {
        self.id = id
        self.screenPoint = screenPoint
        self.worldPoint = worldPoint
        self.distance = distance
    }
    
    
    /// we need to do this so we can add PositionData to a Set
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public static func ==(lhs: PositionData, rhs: PositionData) -> Bool {
        return lhs.id == rhs.id
    }
}
