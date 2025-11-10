//
//  TaskController.swift
//  prototype3
//
//  Created by Oscar Romero on 3/10/23.
//

import Foundation
import MLKit
import AnyCodable


class TaskController: SpeechListener {
    
    
    var speechController: SpeechController!
    var objDetController: ObjDetectionMLKitController!
    var wayfindingController: WayfindingViewController!
    var conversation: ConversationalProxyController!
    var anchorController = AnchorController.getInstance()
    var seenObjectsAround = [String]()
    var lastUpdateObjDetect: NSDate? = nil
    var lastUpdateObjSearch: NSDate? = nil
    var lastUpdateAccuPos: NSDate? = nil
    var lastAccuPosUttered: NSDate? = nil
    var targetAnchor: AnchorData? = nil
    var lastObjDetUpdate = NSDate()
    var countLoops = 1
    var prevRadius = -1
    let MAX_NUM_LOOPS = 3
    var systemStoppedSpeaking = true
    var isCheckingRoomEmpty = false
    var isSearchingObjAround = false
    var isDetectingObjAround = false
    var isTooCloseForDetection = false
    var isEcholocating = false
    var didUtterStartMessage = false
    var firsTimeDescAnchorInfo = true
    let messages = ["let me check", "I need to double check that", "OK, let me see", "processing your question"]
    var session: SessionController!
    
    // creates the instance and guarantees that it's unique
    private static var instance: TaskController?
    
    
    //private
    init (object objDetController: ObjDetectionMLKitController,
          speech speechController: SpeechController,
          wayfinding wayfindingController: WayfindingViewController) {
        self.objDetController = objDetController
        self.speechController = speechController
        self.speechController.addListener(self)
        self.wayfindingController = wayfindingController
        self.session = SessionController.getInstance()
    }
    
//    public class func getInstance(object objDetController: ObjDetectionMLKitController,
//                                  speech speechController: SpeechController,
//                                  wayfinding wayfindingController: WayfindingViewController) -> TaskController{
//        if (instance == nil) {
//            instance = try TaskController(object: objDetController,
//                                          speech: speechController,
//                                          wayfinding: wayfindingController)
//        }
//        return instance!
//    }
//    
//    public class func reset(){
//        instance = nil
//    }
    
    // MARK: - Observer
    func listenServer(text: String) { }
    
    func recognitionEnds(text: String) { }
    
    func triggerStopSpeaking() {
        systemStoppedSpeaking = true
        lastObjDetUpdate = NSDate()
    }
    
    // MARK: - Detection
    
    func resetLoops() {
        countLoops = 1
    }
    
    func detectOrSearchObjInFront() -> Bool {
        if (!objDetController.detectedObjects.values.isEmpty && countLoops >= MAX_NUM_LOOPS){
            wayfindingController.enableObjDetection = false
            print(">> inside detectOrSearchObjInFront")
            isTooCloseForDetection = false
            if (conversation.state == .detectingObjInFront) {
                seenObjectsAround.removeAll()
                listDetectedObjectsOrAnchors(typeObj: .all)
                conversation.systemIntent = .utterDetectedObjects
            }
            else if (conversation.state == .searchingObjInFront ||
                     conversation.state == .checkingRoomEmpty) {
                let typeObj: Globals.TypeDetectedObject = Globals.conditionODonSAoff ? .object :
                                Globals.conditionODoffSAon ? .anchor : .all
                listSearchedObjectsOrAnchors(typeObj: typeObj)
            }
            areObjectsTooClose()
            countLoops = 1
        }else{
            countLoops += 1
        }
        return countLoops == 1
    }
    
    func detectOrSearchAnchorInFront() {
        print(">> detectOrSearchAnchorInFront")
        if (conversation.state == .detectingAnchorInFront) {
            listDetectedObjectsOrAnchors(typeObj: .anchor )
            conversation.systemIntent = .utterDetectedAnchors
        }
        else if (conversation.state == .searchingAnchorInFront) {
            listSearchedObjectsOrAnchors(typeObj: .anchor )
        }
    }
    
    func detectObjAround() -> Bool {
        if (!isDetectingObjAround) {
            isDetectingObjAround = true
            isTooCloseForDetection = false
            conversation.systemIntent = .utterPanOver
            conversation.doNLG(priority: .medium)
            seenObjectsAround.removeAll()
        }
        if (lastUpdateObjDetect == nil) { lastUpdateObjDetect = NSDate() }
        // make sure the camera detects something before saying there's nothing
        if (lastUpdateObjDetect!.timeIntervalSinceNow <= Globals.INTERVAL_FOR_DETECTION/5 ||
            !objDetController.detectedObjects.isEmpty){
            listObjectsContinually(frequency: -1.0)
            
            if (!conversation.slots.isEmpty) {
                conversation.systemIntent = .utterDetectedObjects
                conversation.doNLG(priority: .low)
            }
            
//            // when the max time for scanning has passed, utter the detected elements
//            if (lastUpdateObjDetect!.timeIntervalSinceNow <= Globals.INTERVAL_FOR_DETECTION) {
//                conversation.systemIntent = .utterDetectedObjects
//                conversation.doNLG(priority: .low)
//            }
        }
        if (lastUpdateObjDetect!.timeIntervalSinceNow <= Globals.INTERVAL_FOR_DETECTION) {
            lastUpdateObjDetect = nil
            isDetectingObjAround = false
            areObjectsTooClose(setIntent: true)
        }
        return lastUpdateObjDetect == nil
    }
    
    
    func findPointsOfInterest() {
        /// this function list the anchors around that are similar to "entity"
        
        /// look for the closest anchor
        guard var (closestToCamera, closestByRadius) = wayfindingController.searchAnchorsWithinRadius(radius: Float(10.0)) else {
            return
        }
        closestToCamera.append(contentsOf: closestByRadius)
        print("closestToCamera: \(closestToCamera)")
        closestToCamera = closestToCamera.filter({ $0.type == Globals.poiTag })
        let candidates: [String]? = Array(Set(closestToCamera.map({ $0.anchor })))
        print("candidates: \(candidates)")
        
        /// if entity is generic (places) or empty then do not filter the candidates
        if (!conversation.entity.isEmpty && !conversation.entity.contains("places")) {
            var filteredCandidates = [String]()
            for candidate in candidates! {
                if (conversation.computeSimEntity(candidate)) {
                    filteredCandidates.append(candidate)
                }
            }
            if (!filteredCandidates.isEmpty) {
                conversation.slots["pois"] = filteredCandidates
            } else {
                conversation.slots["pois"] = candidates
            }
        } else {
            conversation.slots["pois"] = candidates
        }
        conversation.systemIntent = .utterFindPointsOfInterest
    }
    
    
    func detectAnchorsAround() -> Bool {
        /// this function lists all the anchors that are visible (at a certain max distance)
        /// when panning the camera around.
        wayfindingController.isWayfindingPaused = true
        if (lastUpdateObjDetect == nil) { lastUpdateObjDetect = NSDate() }
        listAnchorsContinually(frequency: -1.0)
        //if (lastUpdateObjDetect!.timeIntervalSinceNow <= Globals.INTERVAL_FOR_DETECTION) {
            lastUpdateObjDetect = nil
            wayfindingController.isWayfindingPaused = false
        //}
        return lastUpdateObjDetect == nil
    }

    
    func searchObjAround() -> Bool {
        if (!isSearchingObjAround) {
            isSearchingObjAround = true
            isTooCloseForDetection = false
            conversation.systemIntent = .utterPanOverAndSearch
            wayfindingController.isWayfindingPaused = true
        }
        if (lastUpdateObjSearch == nil) { lastUpdateObjSearch = NSDate() }
        let typeObj: Globals.TypeDetectedObject = Globals.conditionODonSAoff ? .object :
                        Globals.conditionODoffSAon ? .anchor : .all
        if (listSearchedObjectsOrAnchors(typeObj: typeObj) ||  
            lastUpdateObjSearch!.timeIntervalSinceNow <= Globals.INTERVAL_FOR_DETECTION) {
            conversation.systemIntent = .utterSearchedObjects
            lastUpdateObjSearch = nil
            isSearchingObjAround = false
            wayfindingController.isWayfindingPaused = false
            areObjectsTooClose(setIntent: true)
        }
        return lastUpdateObjSearch == nil
    }
    
    
    func areObjectsTooClose(setIntent: Bool=false) {
        var listObjects = [String]()
        for obj in objDetController.detectedObjects.values {
            for label in obj["labels"] as! [ObjectLabel]{
                listObjects.append(label.text.lowercased())
            }
        }
        
        let dist = wayfindingController.objectPositions.filter({
            listObjects.contains($0.key)
            && Utils.getDistance(location: $0.value.pos, sceneView: wayfindingController.sceneView, dimensions: 2) < Globals.minDistForObjDetection.value
            //&& $0.value.isRayCasted // only consider actual raycasted positions
        })
        
        if (dist.filter({ $0.value.isRayCasted }).isEmpty) {
            isTooCloseForDetection = true
        }
        
//        if (!dist.isEmpty) {
//            isTooCloseForDetection = true
//            if (setIntent) {
//                conversation.systemIntent = .utterTooCloseForDetection
//            }
//        }
    }
        
    func listDetectedObjectsOrAnchors(typeObj: Globals.TypeDetectedObject){
        /*
         It iterates over the set of detected objects and utters
         their descriptions.
         */
        
        conversation.slots = [:]
        var listAnchors = [String]()
        var listObjects = [String]()
        var list = [String]()
        
        if (typeObj == .anchor || typeObj == .all) {
            let anchors = Dictionary(uniqueKeysWithValues: wayfindingController.getAnchorsInFront().map{ ($0.anchorId!, $0) })
            let listTemp = anchors.keys.filter ({ !seenObjectsAround.contains($0) })
            listAnchors = listTemp.map({ anchors[$0]!.anchor.lowercased() })
            seenObjectsAround.append(contentsOf: listTemp.map({ $0 }))
            if (typeObj == .anchor) {
                list = listAnchors
            }
        }
        
        if (typeObj == .object || typeObj == .all) {
            for (_, v) in objDetController.detectedObjects {
                for l in v["labels"] as! [ObjectLabel] {
                    if (l.text.lowercased() == v["mainLabel"] as! String && !seenObjectsAround.contains(String(l.index))) {
                        let dobj = DetectedObject(label: l.text.lowercased(), confidence: l.confidence, index: l.index)
                        seenObjectsAround.append(String(l.index))
                        listObjects.append(dobj.label)
                    }
                }
            }
            listAnchors = listAnchors.filter({ !listObjects.contains($0) })
            list = listObjects + listAnchors
        }
        
        for obj in list {
            if let count = conversation.slots[obj]{
                conversation.slots[obj] = (count as! Int) + 1
            }else{
                conversation.slots[obj] = 1
            }
        }
        for (label, count) in conversation.slots {
            let postfix = (count as! Int) > 1 ? "s" : ""
            let prefix = (count as! Int)  == 1 ? label.determineArticle() : count
            conversation.slots[label] = "\(prefix) \(label)\(postfix)"
        }
        
        print(">> listDetectedObjectsOrAnchors. conversation.slots: \(list)")
    }
    
    
    func listSearchedObjectsOrAnchors(typeObj: Globals.TypeDetectedObject,
                                      originalEntity: String = "",
                                      processSynonyms: Bool = false) -> Bool{
        /*
         Iterates over the set of detected objects/anchors and look for a particular
         category (e.g., furniture) or entity (e.g., chair). If found any object
         then the system will utter a confirmation
         */
        
        var count = 0
        var found = false
        var candidates = [String]()
        var isAnchorCounted = false
        let split = conversation.entity.split(separator: " ")
        var orientations = [String]()
                
        conversation.slots = [:]
        conversation.altEntity = ""
        if (typeObj == .anchor || typeObj == .all) {
            for anchor in wayfindingController.getAnchorsInFront() {
                candidates.append(anchor.anchor.lowercased())
                if (anchor.anchor.lowercased().contains(conversation.entity) ||
                    conversation.entity.contains(anchor.anchor.lowercased())){
                    count += 1
                    isAnchorCounted = true
                    if let pos = anchorController.anchor_positions[anchor.anchorId] {
                        let ori = Utils.getSpatialOrientationText(sceneView: wayfindingController.sceneView,
                                                                  anchorCoord: pos)
                        orientations.append(ori)
                    }
                }
            }
        }
        if (typeObj == .object || typeObj == .all) {
            for obj in objDetController.detectedObjects.values {
                for label in obj["labels"] as! [ObjectLabel]{
                    candidates.append(label.text.lowercased())
                    if (label.text.lowercased().contains(conversation.entity) ||
                        conversation.entity.contains(label.text.lowercased())) {
                        /// making sure that we do not count twice the same anchor/object
                        if (!isAnchorCounted) {
                            count += 1
                            if let pos = wayfindingController.allPositions[label.text.lowercased()] {
                                let ori = Utils.getSpatialOrientationText(sceneView: wayfindingController.sceneView,
                                                                          anchorCoord: pos.worldPoint)
                                orientations.append(ori)
                            } else {
                                //TODO: replace this with a logic to detect the position of the object
                                orientations.append("in front of you")
                            }
                        } else {
                            isAnchorCounted = false
                        }
                    }
                }
            }
        }
        
        if (count > 0) {
            let postfix = count > 1 ? "s" : ""
            let prefix = count == 1 ? conversation.entity.determineArticle() : String(count)
            if (conversation.entity == "coffee") {
                conversation.entity = "coffee maker"
            }
            conversation.slots[conversation.entity] = "\(prefix) \(originalEntity != "" ? originalEntity : conversation.entity)\(postfix)"
            conversation.slots["orientations"] = orientations
            found = true
        }
        else {
            if (!processSynonyms) {
                if let syn = conversation.computeClosestEntity(entity: conversation.entity,
                                                           candidates: candidates) {
                    let originalEntity = conversation.entity
                    conversation.entity = syn
                    found = listSearchedObjectsOrAnchors(typeObj: typeObj,
                                                         originalEntity: syn,
                                                         processSynonyms: true)
                    conversation.entity = originalEntity
                    if (found) {
                        conversation.altEntity = syn
                    }
                }
            } else {
                var idx = 0
                let oe = conversation.entity
                while (conversation.slots.isEmpty && split.count > 1 && idx < split.count && !found){
                    conversation.entity = String(split[idx])
                    found = listSearchedObjectsOrAnchors(typeObj: typeObj,
                                                         originalEntity: oe)
                    idx += 1
                }
            }
        }
        
        return found
    }
    
    
    func listObjectsContinually(frequency: Double = 0.0){
        if (systemStoppedSpeaking && lastObjDetUpdate.timeIntervalSinceNow <
            (frequency == 0.0 ? Globals.OBJ_DET_UPD_FREQ : frequency)) {
            listDetectedObjectsOrAnchors(typeObj: .all)
        }
    }
    
    func listAnchorsContinually(frequency: Double = 0.0){
        if (systemStoppedSpeaking && lastObjDetUpdate.timeIntervalSinceNow <
            (frequency == 0.0 ? Globals.OBJ_DET_UPD_FREQ : frequency)) {
            systemStoppedSpeaking = false
            print(">> listAnchorsContinually")
            listDetectedObjectsOrAnchors(typeObj: .anchor)
            conversation.systemIntent = .utterDetectedAnchors
            conversation.doNLG(priority: .low)
        }
    }
    
    func computeDistance() -> Bool{
        if (searchObjAround()){
            conversation.slots = [:]
            conversation.systemIntent = .utterDistance
            var centers: [Float: Int] = [:] /// centers of the bounding boxes
            for obj in objDetController.detectedObjects.values {
                for label in obj["labels"] as! [ObjectLabel]{
                    if (label.text.lowercased() == conversation.entity){
                        let rect = obj["rectangle"] as! CGRect
                        let center = CGPoint(x: rect.midX, y: rect.midY)
                        centers[Float(rect.midX)] = getDistance(center)
                    }
                }
            }
            let sorted = centers.sorted { $0.key < $1.key }
            let distances = sorted.isEmpty ? [Int]() : Array(sorted.map({ $0.value }))
            conversation.slots["distances"] = distances
            return true
        }
        return false
    }
    
    
    func getDistance(_ center: CGPoint) -> Int {
        if let objWorldPosition = wayfindingController.doRayCast(point: center){
            let dist = Utils.getDistance(location: SCNVector3Make(objWorldPosition.pos.columns.3.x,
                                                                  objWorldPosition.pos.columns.3.y,
                                                                  objWorldPosition.pos.columns.3.z),
                                         sceneView: wayfindingController.sceneView)
            return Utils.convertDistUnits(DistUnit(value: dist, unit: .meters))
        } else {
            return getDistance(center)
        }
    }
    
    
    func getObjectUsingPartialName() -> simd_float4x4? {
        if let obj = wayfindingController.objectPositions[conversation.entity] {
            return obj.pos
        }
        for label in wayfindingController.objectPositions.keys {
            if (label.contains(conversation.entity)) {
                return wayfindingController.objectPositions[label]!.pos
            }
        }
        return nil
    }
    
    func getEcholocatedPosition() -> [PositionData] {
        var positions = [PositionData]()
        /// exact match
        for (label, pos) in wayfindingController.allPositions {
            if (label.lowercased() == conversation.entity) {
                positions.append(pos)
            }
        }
        /// partial match
        if (positions.isEmpty) {
            for (label, pos) in wayfindingController.allPositions {
                if (label.lowercased().contains(conversation.entity)) {
                    positions.append(pos)
                }
            }
        }
        /// semantic similarity
        if (positions.isEmpty) {
//            if let syn = conversation.computeClosestEntity(entity: conversation.entity,
//                                                           candidates: Array(wayfindingController.allPositions.keys)) {
//            }
            for line in Synonyms.syn {
                if (line.contains(conversation.entity.lowercased())) {
                    for syn in line {
                        if (wayfindingController.allPositions.keys.contains(syn)) {
                            positions.append(wayfindingController.allPositions[syn]!)
                        }
                    }
                }
            }
        }
        return positions
    }
    
    
    func computeObjectPosition() {
        conversation.slots = [:]
        conversation.systemIntent = .utterObjectPosition
        var objects = [String]()
        let entity = conversation.entity.lowercased()
        
        /// adding anchors
        var objs: [Any] = Array(anchorController.anchorsSession.values.map({ $0 }))
        /// adding objects
        if let obj = getObjectUsingPartialName() {
            objs.append(obj)
        }
        
        /// using distances between screen points (i.e., center of the bounding box for object detection,
        /// and screen positions for anchors) we can avoid listing duplicated objects that are detected by
        /// both systems.
        var foundObjects = [CGPoint]()
        for obj in objs {
            var results: (Float, Float, Float)?
            if (obj is AnchorData) {
                let anchorData = (obj as! AnchorData)
                if (anchorData.anchor.lowercased().contains(entity)) {
                    
                    if let position = wayfindingController.located[anchorData.anchorId] {
                        results = Utils.getDistOrientation(sceneView: wayfindingController.sceneView,
                                                           anchorCoord: position)
                        // if the anchor is shown on the screen
                        var anchorScreen: [PositionData] = wayfindingController.getVisibleAnchorsByName(conversation.entity).filter({ $0.id == anchorData.anchor })
                        
                        if (!anchorScreen.isEmpty) {
                            var doesOverlap = false
                            let p1 = anchorScreen.last!.screenPoint!
                            for p2 in foundObjects {
                                let distance = Utils.getDistance(p1, p2)
                                if (distance < 30) {
                                    doesOverlap = true
                                    break
                                }
                            }
                            if (doesOverlap) {
                                continue
                            } else {
                                foundObjects.append(p1)
                            }
                        }
                        
                    }
                }
            } else if (obj is simd_float4x4) {
                let bb = wayfindingController.boundingBoxesAndLabels.filter({ $0.object.label == entity })
                if (!bb.isEmpty) {
                    var doesOverlap = false
                    let p1 = CGPoint(x: bb.last!.rect.midX, y: bb.last!.rect.midY)
                    for p2 in foundObjects {
                        let distance = Utils.getDistance(p1, p2)
                        /// we need a large distance between screen points
                        /// given that anchors may be mislocated
                        if (distance < 250) {
                            doesOverlap = true
                            break
                        }
                    }
                    if (doesOverlap) {
                        continue
                    } else {
                        foundObjects.append(p1)
                    }
                }
                results = Utils.getDistOrientation(sceneView: wayfindingController.sceneView,
                                                   currentAnchorLoc: obj as! simd_float4x4)
            }
            
            if let (altitude, distance, angle) = results {
                objects.append("\(Utils.convertDistUnits(DistUnit(value: distance, unit: .meters))) " +
                               "\(Globals.prefUnit.rawValue) away " +
                               "\(Utils.convertOrientation(Utils.getOrientation(angle: Int(angle))))")
            }
        }
        conversation.slots["objects"] = objects
        print("!@# slots['objects'] (2): \(conversation.slots["objects"])")
    }
    
    
    func computeEcholocatedPosition() {
        var distance, angle: Float?
        
        /// adding anchors
        var objs: [PositionData] = wayfindingController.getVisibleAnchorsByName(conversation.entity)
        /// adding objects
        objs.append(contentsOf: getEcholocatedPosition())
        
        if (!objs.isEmpty) {
            objs.forEach({ $0.distance = Utils.getDistanceToCenter($0.screenPoint, scene: wayfindingController.sceneView) })
            let closest = objs.sorted { pos1, pos2 in
                return pos1.distance < pos1.distance
            }
            let dist = closest[0].distance!
            let radius = min(Int(dist/45), 4)
            (_, distance, angle) = Utils.getDistOrientation(sceneView: wayfindingController.sceneView,
                                                                   anchorCoord: closest[0].worldPoint!)
            
            let desc = ("\(Utils.convertDistUnits(DistUnit(value: distance!, unit: .meters))) " +
                           "\(Globals.prefUnit.rawValue) away " +
                           "\(Utils.convertOrientation(Utils.getOrientation(angle: Int(angle!))))")
            conversation.slots["objects"] = desc
            print("^! distance: " + String(repeating: "+", count: radius) + "\t\t\(dist)\t\t\(wayfindingController.sceneView.center)")
            print("!@# slots['objects'] (1): \(conversation.slots["objects"])")
            
            if (lastAccuPosUttered!.timeIntervalSinceNow <= Globals.INTERVAL_ECHOLOCATION_PROCESSING || radius != prevRadius) {
                if (radius <= 1) { wayfindingController.audioController.play(wayfindingController.audioController.dist1SoundEffect!) }
                if (radius == 2) { wayfindingController.audioController.play(wayfindingController.audioController.dist2SoundEffect!) }
                if (radius == 3) { wayfindingController.audioController.play(wayfindingController.audioController.dist3SoundEffect!) }
                if (radius == 4) { wayfindingController.audioController.play(wayfindingController.audioController.dist4SoundEffect!) }
                lastAccuPosUttered = NSDate()
                prevRadius = radius
            }
        }
        
        /// we need to reset the object detection memory otherwise
        /// it willl tell us it sees an object even if it is not in front
        wayfindingController.objectPositions = [:]
        wayfindingController.allPositions = [:]
    }
    
    
    func echoLocate() -> Bool {
        if (!isEcholocating) {
            isEcholocating = true
            isTooCloseForDetection = false
            conversation.systemIntent = .utterPanOverAndSearch
            wayfindingController.isWayfindingPaused = true
            conversation.slots = [:]
        }
        if (lastUpdateAccuPos == nil) {
            lastUpdateAccuPos = NSDate()
            lastAccuPosUttered = NSDate()
        }
        computeEcholocatedPosition()
        if (lastUpdateAccuPos!.timeIntervalSinceNow <= Globals.INTERVAL_FOR_ECHOLOCATION) {
            conversation.systemIntent = .utterEcholocation
            lastUpdateAccuPos = nil
            isEcholocating = false
            wayfindingController.isWayfindingPaused = false
            areObjectsTooClose(setIntent: true)
        }
        return lastUpdateAccuPos == nil
    }
    
    
    func checkRoomEmpty() -> Bool {
        if (!isCheckingRoomEmpty) {
            conversation.systemIntent = .utterProcessing
            isCheckingRoomEmpty = true
            wayfindingController.isWayfindingPaused = true
        }
        conversation.entity = "person"
        if (searchObjAround()){
            conversation.systemIntent = .utterRoomEmpty
            isCheckingRoomEmpty = false
            wayfindingController.isWayfindingPaused = false
            return true
        }
        return false
    }
    
    func checkChairEmpty() {
        wayfindingController.isChairOccupied()
        conversation.systemIntent = .utterChairEmpty
    }
    
    
    // TODO: for running the exploration study purposes. Remove!
    // we need this function because entity extraction is prone to errors
//    func getObjectOrPlace(_ utterance: String) -> String? {
//        if (utterance.contains("restaurant")) {
//            return "luca restaurant"
//        }
//        if (utterance.contains("indian")) {
//            return "indian groceries"
//        }
//        if (utterance.contains("door")) {
//            return "door"
//        }
//        if (utterance.contains("first cabinet")) {
//            return "first cabinet"
//        }
//        if (utterance.contains("second cabinet")) {
//            return "second cabinet"
//        }
//        if (utterance.contains("conference table")) {
//            return "conference table"
//        }
//        if (utterance.contains("living room")) {
//            return "living room"
//        }
//        if (utterance.contains("lab") || utterance.contains("love") || utterance.contains("office")) {
//            return "office"
//        }
//        return nil
//    }
    
    
    
    func describeAnchorInfo(utterance: String, entity: String) {
        /// This function allows a multi-turn conversation and Q&A with a certain anchor.
        
        var utterance = utterance
        var entity = entity
        var sysUtterance = ""
        var firstTimeQuery = false
        
//        if let ent = getObjectOrPlace(utterance) {
//            targetAnchor = nil
//            firsTimeDescAnchorInfo = true
//            entity = ent
//        }
        
        if (entity == nil || entity.isEmpty){
            targetAnchor = nil
            firsTimeDescAnchorInfo = true
        }
        
        if (targetAnchor == nil) {
            if (firsTimeDescAnchorInfo) {
                firsTimeDescAnchorInfo = false
                if (entity.isEmpty){
                    coreWorkflowQueue.async{
                        self.wayfindingController.outputMessage(message: "Which object or place do you want to interact with?", priority: .high, rate: Globals.speechRateNormal)
                    }
                    return
                }
            }
            
            utterance = "provide general information about the object " //\(entity)"
            firstTimeQuery = true
                                
            /// look for the closest anchor
            guard var (closestToCamera, closestByRadius) = wayfindingController.searchAnchorsWithinRadius(radius: Float(20.0)) else {
                return
            }
            closestToCamera.append(contentsOf: closestByRadius)
            print("closestToCamera: \(closestToCamera)")
            closestToCamera = closestToCamera.filter({ $0.type == Globals.poiTag })
            let candidates: [String]? = Array(Set(closestToCamera.map({ $0.anchor })))
            print("candidates: \(candidates!)")
            
            if let syn = conversation.computeClosestEntity(entity: entity, candidates: candidates!, force: true) {
                print("syn: \(syn)")
                targetAnchor = anchorController.getAnchorsByIds(anchorIds: [anchorController.getIdByName(syn)!])[0]
                sysUtterance = "OK, let me retrieve the information assotiated with the \(entity)" // . It may take a few seconds
            }
                                
            if (targetAnchor == nil) {
                coreWorkflowQueue.async{
                    self.wayfindingController.outputMessage(message: "No object named \(entity) was found. Try again", priority: .high, rate: Globals.speechRateNormal)
                }
                return
            }
        } else {
            sysUtterance = messages.randomElement()!
        }
                                        
        /// ask the server the question
        networkQueue.async {
            do {
                var properties =  Dictionary(uniqueKeysWithValues: self.targetAnchor!.properties.map { ($0.key, $0.value) })
                properties.removeValue(forKey: "distance")
                var anchor = try Utils.toJsonAnyEncodable(properties as AnyObject)
                let result = Utils.makeRequest(host: Globals.conv,
                                                path: "describe-anchor",
                                                postString: ["question": utterance,
                                                             "anchor": anchor,
                                                             "first_time": String(firstTimeQuery)],
                                                doSync: true)
                self.conversation.slots = ["description": result]
                self.conversation.systemIntent = .utterAnchorInfo
                print("<<>> systemIntent (TaskController): \(self.conversation.systemIntent). Conversation: \(self.conversation)")
            } catch {}
        }
        
        coreWorkflowQueue.async{
            self.wayfindingController.outputMessage(message: sysUtterance, priority: .high, rate: Globals.speechRateNormal)
        }
    }
    
    func takePicture() -> UIImage {
        var image: UIImage?
        uiQueue.sync {
            self.wayfindingController.makeNodesInvisible(true)
            image = self.wayfindingController.sceneView.snapshot()
            self.wayfindingController.makeNodesInvisible(false)
            // Save the screenshot to the Photos library
            //UIGraphicsEndImageContext()
            //UIImageWriteToSavedPhotosAlbum(image!, nil, nil, nil)
        }
        return image!
    }
    
    
    func describeSurroundings(utterance: String) {
        coreWorkflowQueue.async {
            self.wayfindingController.outputMessage(message: "Pan the camera around", priority: .high, rate: Globals.speechRateNormal)
        }
        networkQueue.asyncAfter(deadline: .now() + 2, execute: { [self] in
            var times = 0
            for pic in 1...3 {
                speechController.audioController.play(speechController.audioController.cameraShootSoundEffect!)
                let image = takePicture()
                var request = Utils.createRequestImage(image: image, path: "describe-surroundings")
                let task = URLSession.shared.dataTask(with: request!) { (data, response, error) in
                    if let error = error {
                        print("Error: \(error.localizedDescription)")
                        return
                    }
                    
                    times += 1
                    if (times >= 3) {
                        if let data = data {
                            let responseString = String(data: data, encoding: .utf8)
                            self.conversation.slots = ["description": responseString as Any]
                            self.conversation.systemIntent = .utterSceneUnderstanding
                        }
                    }
                }
                task.resume()
                if (pic == 3) {
                    coreWorkflowQueue.async {
                        self.wayfindingController.outputMessage(message: "Processing...", priority: .high, rate: Globals.speechRateNormal)
                    }
                } else {
                    Thread.sleep(forTimeInterval: 2)
                }
            }
        })
    }
    
    
    func understandScene(utterance: String) {
        /// This function performs scene understanding by taking a snapshot of the scene
        /// and asking questions to Mistral LLM (server)
                
        /// take a picture of the scene
        let image = takePicture()
                
        networkQueue.async{
            var request: URLRequest?
            if (!self.didUtterStartMessage) {
                /// get a generic scene description (no questions/answers)
                request = Utils.createRequestImage(image: image, path: "describe-scene", question: "describe what you see")
                self.didUtterStartMessage = true
            } else {
                /// ask the server the question about the scene
                request = Utils.createRequestImage(image: image, path: "describe-scene", question: utterance)
            }
            let task = URLSession.shared.dataTask(with: request!) { (data, response, error) in
                if let error = error {
                    print("Error: \(error.localizedDescription)")
                    return
                }

                if let data = data {
                    let responseString = String(data: data, encoding: .utf8)
                    self.conversation.slots = ["description": responseString as Any]
                    self.conversation.systemIntent = .utterSceneUnderstanding
                }
            }
            task.resume()
        }
                
        if (!didUtterStartMessage) {
            coreWorkflowQueue.async{
                self.wayfindingController.outputMessage(message: "Hold the phone on a steady position. Processing the scene may take a few seconds", priority: .high, rate: Globals.speechRateNormal)
            }
        } else {
            coreWorkflowQueue.async{
                self.wayfindingController.outputMessage(message: self.messages.randomElement()!, priority: .high, rate: Globals.speechRateNormal)
            }
        }
    }
    
    func stopDescription() {
        /// This function stops either scene recognition or exploration of anchor information
        targetAnchor = nil
        firsTimeDescAnchorInfo = true
        didUtterStartMessage = false
        //coreWorkflowQueue.async{
            //self.wayfindingController.outputMessage(message: "Exiting \(self.explorationMode)", priority: .high, rate: Globals.speechRateNormal)
        //}
    }
    
    
    func checkDoorOpen(){
        conversation.systemIntent = .utterDoorOpen
        conversation.slots = [:]
        conversation.entity = "door"
        var doors: [Float: Bool] = [:]
        for obj in objDetController.detectedObjects.values {
            for label in obj["labels"]! as! [ObjectLabel]{
                if (label.text.lowercased() == conversation.entity){
                    let door = obj["rectangle"]! as! CGRect
                    let center = CGPoint(x: door.midX, y: door.midY)
                    let left = CGPoint(x: door.minX - 10, y: door.midY)
                    let right = CGPoint(x: door.maxX + 10, y: door.midY)
                    let distCenter = getDistance(center)
                    doors[Float(door.midX)] = distCenter > getDistance(left) && distCenter > getDistance(right) ? true : false
                }
            }
        }
        let sorted = doors.sorted { $0.key < $1.key }
        let doorsSorted = sorted.isEmpty ? [Bool]() : Array(sorted.map({ $0.value }))
        conversation.slots["doors"] = doorsSorted
    }
    
    func checkDestination() -> Bool {
        var found = false
        var similarEntity: AnchorData?                
        
        for anchor in anchorController.anchorsSession!.values {
            let anchorName = (anchor.anchor).lowercased().trimmingCharacters(in: CharacterSet.whitespaces)
            if (anchorName == conversation.entity || anchorName.filter { !$0.isWhitespace } == conversation.entity){
                found = true
                wayfindingController.stopAnchorId = anchor.anchorId
            }
            let anchorDesc = anchor.properties[Globals.AnchorProperties.description.rawValue]!.lowercased().trimmingCharacters(in: CharacterSet.whitespaces)
            if (!found && anchorDesc == conversation.entity){
                found = true
                wayfindingController.stopAnchorId = anchor.anchorId
            }
            if (found) {
                break
            }
            if (anchorName.contains(conversation.entity)) {
                similarEntity = anchor
            }
        }
        if (!found && similarEntity != nil) {
            found = true
            wayfindingController.stopAnchorId = similarEntity!.anchorId
        }
        if (found) {
            let closestAnchors = wayfindingController.searchClosestWaypointsFromCameraPos(_anchorVisuals: nil, doIncludePoIs: true)
            if (closestAnchors.isEmpty) { return false }
            let closestAnchor = closestAnchors[0]
            print("$$!! closestAnchor: \(closestAnchor.anchorId!). \(closestAnchor.anchor!)")
            wayfindingController.startAnchorId = closestAnchor.anchorId!
            return true
        }
        
        return false
    }
    
    func recognizeText(_ text: String="") -> Bool {
        /// It returns true when it has finished reading and there is a
        /// stable text, otherwise returns false
        
        // TODO: undo this part. For the human performance study
        // we only read all stuff, not search for entities
        let text = ""
        
        let firstTime = wayfindingController.startRecognizingText(text)
        let stableText = wayfindingController.getStableText()
        
        if (firstTime) {
            conversation.systemIntent = .utterProcessing
            wayfindingController.isWayfindingPaused = true
        } else if (!stableText.isEmpty) {
            if (stableText.contains(Globals.noTextIsRecognized)) {
                conversation.slots = [:]
            } else {
                conversation.slots = ["text": stableText.joined(separator: ". ")]
            }
            conversation.systemIntent = text.isEmpty ? .utterRecognizeAllText : .utterRecognizeSpecText
            wayfindingController.isWayfindingPaused = false
            return true
        }
        return false
    }
    
    func stopSpeech() {
        speechController.stopTTS(stopSounds: false)
    }
    
    
    func provideMultiPath(){
        conversation.systemIntent = .utterMultiPath
    }
    
    func pickPath() -> Bool {
        let keyPath = "elevators".contains(conversation.entity) ? "elevators"
                    : "stairs".contains(conversation.entity) ? "stairs"
                    : "plain route".contains(conversation.entity) ? "plain route"
                    : ""
        if (!keyPath.isEmpty) {
            if (!wayfindingController.pickPath(keyPath: keyPath)) {
                return false
            }
            conversation.didAskMultiPath = false
            return true
        }
        return false
    }
    
    func repeatInstruction() {
        conversation.slots["lastUtteredInstruction"] = speechController.lastUtteredInstruction
        conversation.systemIntent = .utterLastInstruction
    }
    
    func gettingLost() {
        wayfindingController.generateNavigationalInstruction(preInstruction: "I can help with that.")
    }
    
    func relocate() {
        wayfindingController.relocate(useVoice: false)
    }
    
    func warnUser() {
        for (label, distance) in wayfindingController.distanceObject {
            conversation.slots["distance_\(label)"] = distance
        }
        conversation.systemIntent = .utterWarningSurroundings
    }
    
    func setInteractionMode(_ intMode: Globals.InteractionMode) {
        session.interactionMode = intMode
        /// when entering standard interaction, stop whichever multi-turn interaction is executing
        /// i.e., scene understanding, anchor exploration, etc.
        if (session.interactionMode == .standardInteraction) {
            stopDescription()
        }
    }
}


extension Data {
   mutating func append(_ string: String) {
      if let data = string.data(using: .utf8) {
         append(data)
      }
   }
}
