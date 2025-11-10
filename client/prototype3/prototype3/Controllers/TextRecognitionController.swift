//
//  TextDetectionController.swift
//  prototype3
//
//  Created by Oscar Romero on 2/27/23.
//

import AVFoundation
import CoreVideo
import MLImage
import MLKit
import VisionKit
import Vision



public class TextRecognitionController {
    
    // MARK: - Apple Vision Framework
    // source: https://developer.apple.com/videos/play/wwdc2019/234
    // ========================================================================================
    
    var textRecognitionRequest = VNRecognizeTextRequest()
    var observationsTracker = TextObservationTracker()
    var visualizer: LabelVisualizer!
    var width: CGFloat = 0.0
    var height: CGFloat = 0.0
    var orientation: UIImage.Orientation!
    let lexicon = ["AMTRAK"]
    let offset: CGFloat = 20
    var textToBeRecognized = ""        
    
    init(visualizer: LabelVisualizer) {
        self.visualizer = visualizer
        textRecognitionRequest = VNRecognizeTextRequest(completionHandler: { (request, error) in
            self.observationsTracker.incrementFrame()
            if let results = request.results, !results.isEmpty {
                if let requestResults = request.results as? [VNRecognizedTextObservation] {
                    self.addRecognizedText(recognizedText: requestResults)
                }
            }
        })
        // This doesn't require OCR on a live camera feed, select accurate for more accurate results.
        textRecognitionRequest.recognitionLevel = .accurate
        textRecognitionRequest.usesLanguageCorrection = true
        //textRecognitionRequest.customWords = lexicon
        //textRecognitionRequest.minimumTextHeight = 0.01 /// ignore text smaller than 10% of the image
        //textRecognitionRequest.usesCPUOnly = true /// it is slower but doesn't hit performance of ARKit
        textRecognitionRequest.revision = VNRecognizeTextRequestRevision1
        print("revision: \(textRecognitionRequest.revision)")
    }
        
    
    func recognizeText(params: (CGFloat, CGFloat, UIImage)) {
        let (viewWidth, viewHeight, image) = params
        
        guard let cgImage = image.cgImage else {
            print("Failed to get cgimage from input image")
            return
        }
        
        height = viewHeight
        width = viewWidth
        orientation = image.imageOrientation
        
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([textRecognitionRequest])
        } catch {
            print(error)
        }
    }
    
    
    func addRecognizedText(recognizedText: [VNRecognizedTextObservation]) {
        // Create a full transcript to run analysis on.
        let maximumCandidates = 1
        var observations = [Candidate]()
        var labels = [BoundingBox]()
        for observation in recognizedText {
            guard let candidate = observation.topCandidates(maximumCandidates).first else {
                continue
            }

            print("@<< A. [\(candidate.confidence)] text: \(candidate.string)")
            observations.append((candidate.string, Float(candidate.confidence)))
            
            // bounding boxes and labels
            let stringRange = candidate.string.startIndex..<candidate.string.endIndex
            let boxObservation = try? candidate.boundingBox(for: stringRange)                        
            // Get the normalized CGRect value.
            let boundingBox = boxObservation?.boundingBox ?? .zero
            // Convert the rectangle from normalized coordinates to image coordinates.
            let standardizedRect = CGRect(
                x: boundingBox.minX * width,
                y: height - (boundingBox.minY * height) - offset,
                width: (boundingBox.maxX - boundingBox.minX) * width,
                height: (boundingBox.maxY - boundingBox.minY) * height
            )
            labels.append(BoundingBox(
                rect: standardizedRect,
                object: DetectedObject(label: candidate.string,
                                       confidence: candidate.confidence,
                                       index: 0),
                orientation: orientation))
        }
        print("!^^ stableText: \(observations.map{ $0.text }.joined(separator: " "))")
        observationsTracker.logFrame(candidates: observations)
        visualizer.addLabels(labels: labels, color: .purple)
    }
    
    func textToRecognize(_ text: String){
        textToBeRecognized = text
        observationsTracker.useStableRecognition = !textToBeRecognized.isEmpty
    }
    
    func getStableText() -> [String] {
        let (didGetStable, stableText) = observationsTracker.getStableText(textToBeRecognized)        
        if (didGetStable){
            if (stableText.isEmpty) {
                return [Globals.noTextIsRecognized]
            }
            if(!textToBeRecognized.isEmpty) {
                var matchedStableText = [String]()
                for st in stableText {
                    if (st.lowercased().contains(textToBeRecognized.lowercased())) {
                        matchedStableText.append(st)
                    }
                }
                if (matchedStableText.isEmpty) {
                    return [Globals.noTextIsRecognized]
                }
            }
        }        
        return stableText
    }
    
    func parseTextContents(text: String) {
        do {
            /// source: https://nshipster.com/nsdatadetector/
            
            // Any line could contain the name on the business card.
            var potentialNames = text.components(separatedBy: .newlines)
            
            // Create an NSDataDetector to parse the text, searching for various fields of interest.
            let detector = try NSDataDetector(types: NSTextCheckingAllTypes)
            let matches = detector.matches(in: text, options: .init(), range: NSRange(location: 0, length: text.count))
            for match in matches {
                let matchStartIdx = text.index(text.startIndex, offsetBy: match.range.location)
                let matchEndIdx = text.index(text.startIndex, offsetBy: match.range.location + match.range.length)
                let matchedString = String(text[matchStartIdx..<matchEndIdx])
                
                // This line has been matched so it doesn't contain the name on the business card.
                while !potentialNames.isEmpty && (matchedString.contains(potentialNames[0]) || potentialNames[0].contains(matchedString)) {
                    potentialNames.remove(at: 0)
                }
                
                //NSTextCheckingResult.CheckingType.transitInformation
                    
                switch match.resultType {
                case .address:
                    print("<< address: \(matchedString)")
                case .phoneNumber:
                    print("<< phone number: \(matchedString)")
                case .link:
                    if (match.url?.absoluteString.contains("mailto"))! {
                        print("<< email: \(matchedString)")
                    } else {
                        print("<< website: \(matchedString)")
                    }
                case .transitInformation:
                    print("<< transit: \(matchedString)")
                default:
                    print("<< \(matchedString) type:\(match.resultType)")
                }
            }
            if !potentialNames.isEmpty {
                // Take the top-most unmatched line to be the person/business name.
                print("<< potential names: \(potentialNames.first)")
            }
        } catch {
            print(error)
        }
    }
    

    func stop() {
        observationsTracker.reset()
    }

    
    // MARK: - Google MLKit
    // ========================================================================================

    var textRecognizer : TextRecognizer = TextRecognizer.textRecognizer(options: TextRecognizerOptions.init())
    
    public func recognizeTextMLKit(params: (CGFloat, CGFloat, UIImage)) {
            
        let (viewWidth, viewHeight, image) = params
        let visionImage = VisionImage.init(image: image)
        var labels = [(CGRect, String, UIImage.Orientation)]()
        var recognizedText: Text
        
        visionImage.orientation = image.imageOrientation
        do {
            recognizedText = try textRecognizer.results(in: visionImage)
        } catch let error {
            print("Failed to recognize text with error: \(error.localizedDescription).")
            return
        }
            
        // Blocks.
        for block in recognizedText.blocks {
            // Lines.
            print("@<< G. text: \(block.text). coordinates: \(block.cornerPoints[0].cgPointValue)")
            
            for line in block.lines {
                var lines = [String]()
                // Elements.
                //print("<< line: \(line.text)")
                for element in line.elements {
                    lines.append(element.text)
                    //print("<< element: \(element.text)")
                }
            }
        }
    }
}

