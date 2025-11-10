//
//  WorkingMemoryController.swift
//  prototype3
//
//  Created by Oscar Romero on 12/13/23.
//

import Foundation



class WorkingMemoryController {
    
    var boundingBoxesAndLabels: [BoundingBox] = []
    var objectPositions : [String: ObjectPosition] = [:]
    var instructionsQueue: [String] = []
    var visitedWaypoints: [VisitedWaypoint] = []
    var allPositions: [String: PositionData] = [:]
    
    
    
    // singleton
    // creates the instance and guarantees that it's unique
    private static let instance = WorkingMemoryController()
    
    private init() {
        
    }
    
    public class func getInstance() -> WorkingMemoryController {
        return instance
    }
}
