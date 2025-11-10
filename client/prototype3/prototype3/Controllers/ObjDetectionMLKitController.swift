//
//  ObjDetectionMLKitController.swift
//  prototype3
//
//  Created by Oscar Romero on 8/24/22.
//

import Foundation
import MLKit
import MLImage


public class ObjDetectionMLKitController: ObjDetectionController {
        
    var objectDetector: ObjectDetector? 
    var tookPhoto = false
    
    override init(){
        guard let localModelFilePath = Bundle.main.path(
                forResource: Globals.localModelFile.name,
                ofType: Globals.localModelFile.type)
        else {
            print("Failed to find custom local model file.")
            return
        }
        let localModel = LocalModel(path: localModelFilePath)
        // The `options.detectorMode` defaults to `.stream`
        let options = CustomObjectDetectorOptions(localModel: localModel)
        options.shouldEnableClassification = true
        options.shouldEnableMultipleObjects = true
        objectDetector = ObjectDetector.objectDetector(options: options)
    }
    
    deinit {
        stop()
        objectDetector = nil
    }

    
    override func detectObjects(params: (CGFloat, CGFloat, UIImage)) -> [BoundingBox] {
        var boundingBoxes: [BoundingBox] = []
        if (Globals.enableObjectDetection) {
            do {
                let (viewWidth, viewHeight, image) = params
                let visionImage = VisionImage.init(image: image)
                visionImage.orientation = image.imageOrientation                
                if let objects = try self.objectDetector?.results(in: visionImage) {
                    guard let mlImage = MLImage.init(image: image) else {
                        print("Failed to create MLImage from sample buffer.")
                        return boundingBoxes
                    }
                    let height = mlImage.height
                    let width = mlImage.width
                    
                    detectedObjects.removeAll()
                    for object in objects {
                        let normalizedRect = CGRect(
                            x: object.frame.origin.x / width,
                            y: object.frame.origin.y / height,
                            width: object.frame.size.width / width,
                            height: object.frame.size.height / height
                        )
                        
                        let standardizedRect = CGRect(
                            x: normalizedRect.minX * viewWidth,
                            y: normalizedRect.minY * viewHeight,
                            width: (normalizedRect.maxX - normalizedRect.minX) * viewWidth,
                            height: (normalizedRect.maxY - normalizedRect.minY) * viewHeight
                        )
                        
                        let obj = addDetectedObject(object, standardizedRect)
                        boundingBoxes.append(BoundingBox(rect: standardizedRect,
                                                         object: obj,
                                                         orientation: visionImage.orientation))
                        
                        let labels = object.labels.enumerated().map { (index, label) in "Label \(index): \(label.text), \(label.confidence), \(label.index)"}.joined(separator: ", ")
                    }                    
                }
            } catch let error {
                print("Failed to detect objects with error: \(error.localizedDescription).")
            }
        }
        return boundingBoxes
    }
    
    func saveImage(image: UIImage, filename: String) {
        //UIImageWriteToSavedPhotosAlbum(image, self, #selector(saveCompleted), nil)
    }
    
    @objc func saveCompleted(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        print("Save finished!")
        print("error: \(error?.localizedDescription ?? nil)")
    }
    
    func addDetectedObject(_ object: Object, _ standardizedRect: CGRect) -> DetectedObject {
        if (!object.labels.isEmpty){
            var mainLabel = object.labels[0].text.lowercased()
            var confidence = object.labels[0].confidence
            var labels = [[String: Float]]()
            for label in object.labels{
                /// we want the label with the lowest confidence since this is the most specific one (e.g., Forniture vs Chair)
                if (AVOID_LABELS.contains(mainLabel) ||
                    (label.confidence < confidence &&
                     //label.confidence >= Globals.DETECTION_THRESHHOLD &&
                     !AVOID_LABELS.contains(label.text.lowercased()))){
                    mainLabel = label.text.lowercased()
                    confidence = label.confidence
                }
                labels.append([label.text.lowercased(): label.confidence])
            }
            if (mainLabel.lowercased() != "entity"){
                detectedObjects[object.trackingID!.stringValue] = ["mainLabel": mainLabel, "labels": object.labels, "rectangle": standardizedRect, "simple-labels": labels]
            }
            return DetectedObject(label: mainLabel, confidence: confidence, index: Int(truncating: object.trackingID ?? 0))
        }
        return DetectedObject(label: "unknown", confidence: 0, index: Int(truncating: object.trackingID ?? 0))
    }        
}
