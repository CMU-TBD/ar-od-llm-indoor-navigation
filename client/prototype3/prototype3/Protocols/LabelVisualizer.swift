//
//  BoundingBoxDrawer.swift
//  prototype3
//
//  Created by Oscar Romero on 2/28/23.
//

import Foundation

protocol LabelVisualizer {
    var removeLabels: Bool { get set } // true to remove labels from object detection and text recognition from screen
    func addLabels (labels boundingBoxesAndLabels: [BoundingBox], color: UIColor) // add/print labels of recognized objects on the screen
}
