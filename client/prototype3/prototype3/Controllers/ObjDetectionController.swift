//
//  ObjDetectionController.swift
//  prototype3
//
//  Created by Oscar Romero on 5/12/23.
//

import Foundation


struct DetectedObject {
    let label: String
    let confidence: Float
    let index: Int
    
    public var description: String { return "{label: \(label), index: \(index)}" }
}

struct BoundingBox {
    let rect: CGRect
    let object: DetectedObject
    let orientation: UIImage.Orientation
}


public class ObjDetectionController: NSObject {
    
    var detectedObjects : [String: [String: Any]] = [:]
    let AVOID_LABELS = ["furniture",
                        "container",
                        "tableware",
                        "kitchen appliance",
                        "home appliance",
                        "electronic device"
    ]
    

    func detectObjects(params: (CGFloat, CGFloat, UIImage)) -> [BoundingBox] {
        fatalError("detectObjects(params:) has not been implemented")
    }
    
    func addDetectedObject(_ object: AnyObject, _ standardizedRect: CGRect) -> String {
        fatalError("addDetectedObject() has not been implemented")
    }
    
    func stop() {
        detectedObjects.removeAll()
    }
}
