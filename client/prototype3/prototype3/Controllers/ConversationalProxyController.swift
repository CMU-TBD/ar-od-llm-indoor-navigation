//
//  Conversational.swift
//  prototype3
//
//  Created by Oscar Romero on 3/10/23.
//

import Foundation
import NaturalLanguage



/// super class that models a conversational system.
/// Inherit it to provide different implementations.
public class ConversationalProxyController {
    
    var taskController: TaskController!
    var wayfindingController: WayfindingViewController!
    var userIntent: Globals.UserIntent = .unknown
    var systemIntent: Globals.SystemIntent = .unknown
    var userUtterance = ""
    var entity = ""
    var altEntity = ""
    var sysUtterance = ""
    var state: Globals.DMStep = .waiting
    var prioState: Globals.DMStep = .waiting
    var slots: [String: Any] = [:]
    var logger = LoggerConv.getInstance()
    let ordinals = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eigth", "nineth", "tenth"]
    var didAskMultiPath = false
    var parameters = [String]()
    let tooClose = "To improve detection, step back 1 or 2 feet and repeat the command."
    
    
    init(speech speechController: SpeechController,
         object objDetController: ObjDetectionMLKitController,
         wayfinding wayfindingControler: WayfindingViewController){
        self.wayfindingController = wayfindingControler
        self.taskController = TaskController(object: objDetController,
                                                         speech: speechController,
                                                         wayfinding: wayfindingControler)
        self.wayfindingController.taskController = self.taskController
    }
    
    func postInit() {
        self.taskController.conversation = self
    }
    
    func setObjDetector(_ objDet: ObjDetectionMLKitController) {
        taskController.objDetController = objDet
    }
    
    
    func doNLU(_ utterance: String) {
        userIntent = .unknown
        print(">>> doNLU. interactionMode: \(taskController.session.interactionMode.rawValue)")
        if (taskController.session.interactionMode == .anchorExploration) {
            userIntent = .reqAnchorInfo
        } else if (taskController.session.interactionMode == .sceneUnderstanding) {
            userIntent = .reqSceneUnderstanding
        }
    }
    
    
    func processUserIntent() {
        print("userIntent: \(userIntent.rawValue)")
        
        switch userIntent {        
            
        case .reqDetectInFront:
            wayfindingController.enableObjDetection = true
            state = .detectingObjInFront
            taskController.resetLoops()
            break
            
        case .reqDetectAround:
            wayfindingController.enableObjDetection = true
            state = .detectingObjAround
            break
            
        case .reqDetectAnchorsInFront:
            state = .detectingAnchorInFront
            break
            
        case .reqDetectAnchorsAround:
            state = .detectingAnchorAround
            break
            
        case .reqSearchInFront:
            wayfindingController.enableObjDetection = true
            state = .searchingObjInFront
            taskController.resetLoops()
            break
            
        case .reqSearchAround:
            wayfindingController.enableObjDetection = true
            state = .searchingObjAround
            break
            
        case .reqDistanceToObj:
            wayfindingController.enableObjDetection = true
            state = .computeDistance
            break
            
        case .reqCheckDoorOpen:
            state = .checkingDoorOpen
            break
            
        case .reqCheckRoomEmpty:
            wayfindingController.enableObjDetection = true
            state = .checkingRoomEmpty
            break
            
        case .reqObjPosition:
            state = .computeObjPosition
            break
            
        case .infDestination:
            if (wayfindingController.hasArrived) {
                // if the user has already arrived at the destination
                // then the system provides guidance on the location
                // of the requested object.
                state = .computeObjPosition
            } else {
                if (taskController.checkDestination()) {
                    state = .waiting
                    //systemIntent = .utterLookingForAnchors
                    wayfindingController.destination = entity
                    wayfindingController.addPathPlanStep()
                } else{
                    state = .waiting
                    systemIntent = .utterWrongDestination
                    print("wrong destination")
                }
            }
            break
            
        case .reqFindAnotherPath:
            state = .pickPath
            break
            
        case .reqRecognizeSpecificText:
            state = .recognizingSpecificText
            break
            
        case .reqRecognizeAllText:
            state = .recognizingAllText
            break
            
        case .infPath:
            state = .pickPath
            break
            
        case .reqRepeatInstruction:
            state = .repeatInstruction
            break
            
        case .reqLost:
            state = .gettingLost
            break
            
        case .reqRelocate:
            state = .relocate
            break
            
        case .reqEcholocation:
            state = .echoLocateObject
            
        case .reqCheckChairEmpty:
            state = .checkingChairEmpty
            break
        
        case .reqAnchorInfo:
            state = .describeAnchorInfo
            break
            
        case .reqSceneUnderstanding:
            state = .understandScene
            break
            
        case .reqDescribeSurroundings:
            state = .describeSurroundings
            break
            
        case .reqStopDescription:
            state = .stopDescription
            break
            
        case .reqFindPointsOfInterest:
            state = .findPointsOfInterest
            
        case .unknown:
            state = .fallback
            break
            
        default:
            state = .fallback
            break
        }
    }
    
    
    func doDM(){
        /*
         This is a simple workflow controller that keeps track of
         the dialogue states and then either transitions to other states
         or triggers actions.
         */
        
        if (state != .waiting) {
            prioState = state
        }
        switch state {
        case .waiting:
            wayfindingController.enableObjDetection = false
            return
            
        case .processNewIntent:
            processUserIntent()
            /// do not break here!
            // break
            
        case .detecting:
            taskController.listObjectsContinually()
            break
            
        case .detectingObjInFront, .searchingObjInFront :
            if (taskController.detectOrSearchObjInFront()) { state = .waiting }
            break
            
        case .detectingAnchorInFront, .searchingAnchorInFront :
            taskController.detectOrSearchAnchorInFront()
            state = .waiting
            break
            
        case .detectingObjAround:
            if (taskController.detectObjAround()) { state = .waiting }
            break
            
        case .searchingObjAround:
            if (taskController.searchObjAround()) { state = .waiting }
            break
            
        case .detectingAnchorAround:
            if (taskController.detectAnchorsAround()) { state = .waiting }
            break
            
        case .computeDistance:
            if (taskController.computeDistance()) { state = .waiting }
            break
            
        case .stopDetecting:
            state = .waiting
            break
            
        case .checkingRoomEmpty:
            if (taskController.checkRoomEmpty()) { state = .waiting }
            break
            
        case .computeObjPosition:
            taskController.computeObjectPosition()
            state = .waiting
            break
            
        case .checkingDoorOpen:
            taskController.checkDoorOpen()
            state = .waiting
            break
            
        case .provideMultiPath:
            taskController.provideMultiPath()
            state = .waiting
            break
            
        case .pickPath:
            if (taskController.pickPath()) {
                state = .waiting
            } else {
                state = .provideMultiPath
            }
            break
            
        case .recognizingAllText:
            if (taskController.recognizeText()) { state = .waiting }
            break
            
        case .recognizingSpecificText:
            if (taskController.recognizeText(entity)) { state = .waiting }
            break
            
        case .repeatInstruction:
            taskController.repeatInstruction()
            state = .waiting
            break
            
        case .gettingLost:
            taskController.gettingLost()
            state = .waiting
            break
            
        case .echoLocateObject:
            if (taskController.echoLocate()) { state = .waiting }
            break
            
        case .checkingChairEmpty:
            taskController.checkChairEmpty()
            state = .waiting
            break
            
        case .describeAnchorInfo:
            taskController.describeAnchorInfo(utterance: userUtterance, entity: entity)
            state = .waiting
            
        case .understandScene:
            taskController.understandScene(utterance: userUtterance)
            state = .waiting
            
        case .describeSurroundings:
            taskController.describeSurroundings(utterance: userUtterance)
            state = .waiting
            
        case .stopDescription:
            /// this function stops multi-turn question-and-answering about anchor's features and
            /// the current scene.            
            taskController.stopDescription()
            state = .waiting
            
        case .findPointsOfInterest:
            taskController.findPointsOfInterest()
            state = .waiting
            
        case .warnUser:
            taskController.warnUser()
            state = .waiting
            
        case .relocate:
            taskController.relocate()
            state = .waiting
            break
            
        case .stopSpeech:
            taskController.stopSpeech()
            state = .waiting
            break
            
        case .fallback:
            state = .waiting
            systemIntent = .utterFallback
            break
        }
    }
    
    func doNLG(priority: Globals.Priority){
        if (systemIntent != .utterTest){
            sysUtterance = ""
        }
        print("<<>> systemIntent: \(systemIntent) (doNLG)")
        switch systemIntent {
        case .utterDetectedObjects:
            sysUtterance = slots.isEmpty ?
                "I can't recognize any object" :
                "I see \(slots.values.map { $0 as! String }.joined(separator: ", "))"
            if (taskController.isTooCloseForDetection) {
                sysUtterance += Globals.utteranceSeparator + tooClose
            }
            break
            
        case .utterDetectedAnchors:
            sysUtterance = slots.isEmpty ?
            "I can't see any point of interest" :
            "I see \(slots.values.count) points of interest...  A \(slots.values.map { $0 as! String }.joined(separator: ", a "))"
            break
            
        case .utterSearchedObjects:
            
            var orientations = slots["orientations", default: [String]()] as! [String]
            orientations = orientations.filter({ !$0.isEmpty })
            let oriText = (orientations.count > 1 ? "one is " + orientations.joined(separator: ", another one is ")
                           : orientations.count == 1 ? "It is " + orientations[0]
                           : "")
            sysUtterance = !altEntity.isEmpty ?
            "I don't see any \(entity), however, I do see \(slots[altEntity]!). \(oriText)" :
            slots.isEmpty ?
            "No, I don't see any \(entity)" :
            "Yes, I see \(slots[entity]!). \(oriText)"
            if (taskController.isTooCloseForDetection) {
                sysUtterance += Globals.utteranceSeparator + tooClose
            }
            break
        
        case .utterTooCloseForDetection:
            sysUtterance = tooClose
            break
            
        case .utterDistance:
            sysUtterance = (slots["distances"] as! [Int]).isEmpty ?
                "I don't see any \(entity)" :
                (slots["distances"] as! [Int]).count == 1
                ? "The \(entity) is \((slots["distances"]! as! [Int])[0]) \(Globals.prefUnit.rawValue) away"
                : (slots["distances"]! as! [Int]).enumerated().map { (index, dist) in "\(ordinals[index]) \(entity) is \(dist) \(Globals.prefUnit.rawValue) away"}.joined(separator: ", ")
            break
            
        case .utterDoorOpen:
            sysUtterance = (slots["doors"]! as! [Bool]).isEmpty ?
                "I don't see any door" :
                (slots["doors"]! as! [Bool]).enumerated().map { (index, open) in "\(ordinals[index]) \(entity) is \(open ? "open" : "closed")"}.joined(separator: ", ")
            break
        
        case .utterObjectPosition:
            let objects = slots.isEmpty || !slots.keys.contains("objects") ? [String]() : slots["objects"]! as! [String]
            if (objects.isEmpty) {
                //sysUtterance = "I don't recall I saw \(entity.determineArticle()) \(entity) previously"
                state = .searchingObjAround
            } else {
                sysUtterance = "There is \(entity.determineArticle()) \(entity) \(objects.joined(separator: ", another one "))"
            }
            break
            
        case .utterRoomEmpty:
            sysUtterance = slots.isEmpty ?
                "The room is empty. I don't see anyone in there" :
                "The room is occupied. I see \(slots[entity]!)"
            break
        
        case .utterLookingForAnchors:
            sysUtterance = "Move your phone around"
            break
            
        case .utterRecognizeAllText:
            sysUtterance = slots.isEmpty ?
                "I don't recognize any written text" :
                "\(slots["text"]!)"
            break
            
        case .utterRecognizeSpecText:
            sysUtterance = slots.isEmpty ?
                "I don't recognize any text containing \(entity)" :
                "I found this: \(slots["text"]!)"
            break
            
        case .utterProcessing:
            sysUtterance = "processing..."
            break
                    
        case .utterEcholocation:
            if (slots.isEmpty || !slots.keys.contains("objects") ||  (slots["objects"] as! String).isEmpty) {
                sysUtterance = "I don't see any \(entity)."
                if (taskController.isTooCloseForDetection) {
                    sysUtterance += Globals.utteranceSeparator + tooClose
                }
            } else {
                sysUtterance = "The \(entity) is \(slots["objects"] as! String)"
            }
            break
            
        case .utterMultiPath:
            sysUtterance = (didAskMultiPath ? "Sorry, I didn't get that. " : "")
                            + "Do you want to take the "
                            + parameters.joined(separator: "? Or the ")
                            + "?"
            didAskMultiPath = true
            break
        
        case .utterFallback:
            sysUtterance = "I didn't catch that"
            break
            
        case .utterWrongDestination:
            sysUtterance = "I don't recognize that destination. Try again"
            break
            
        case .utterLastInstruction:
            sysUtterance = slots["lastUtteredInstruction"] as! String
            break
            
        case .utterPanOver:
            sysUtterance = "Pan the camera around"
            break
        
        case .utterPanOverAndSearch:
            sysUtterance = "Pan the camera around. Searching \(entity)"
            break
            
        case .utterWarningSurroundings:
            var results = [String]()
            if (slots.keys.contains("distance_person" )) {
                results.append("A person is about \(slots["distance_person"] as! String) in front of you")
            }
            if (slots.keys.contains("distance_bus" )) {
                results.append("a bus is about \(slots["distance_bus"] as! String) ahead")
            }
            sysUtterance = results.joined(separator: " and ")
            break
            
        case .utterChairEmpty:
            let emptyChairs = slots["emptyChairs"] as! [String]
            let people = slots["people"] as! [String]
            let chairs = slots["chairs"] as! [String]
            if (!emptyChairs.isEmpty) {
                sysUtterance = "I think I see \(emptyChairs.count) unoccupied  \(emptyChairs.count == 1 ? "chair. It is \(emptyChairs[0])" : "chairs. One is \(emptyChairs.joined(separator: ". One is "))")"
            } else if (!chairs.isEmpty) {
                sysUtterance = "I'm not sure if there are unoccupied seats nearby. However, I see \(chairs.count) unoccupied  \(chairs.count == 1 ? "chair. It is \(chairs[0])" : "chairs. One is \(chairs.joined(separator: ". One is "))")"
            } else if (!people.isEmpty) {
                sysUtterance = "I'm not sure if there are unoccupied seats nearby. However, I see \(people.count)  \(people.count == 1 ? "person. It is \(people[0])" : "people. One is \(people.joined(separator: ". One is "))")"                
            } else {
                sysUtterance = "I don't see any seats nearby"
            }
            break
            
        case .utterAnchorInfo, .utterSceneUnderstanding:
            sysUtterance = slots["description"] as! String
            break
        
        case .utterTest:
            // no nothing. sysUtterance has to be set outside this function
            break
            
        case .utterFindPointsOfInterest:
            let pois = slots["pois"] as! [String]
            if (pois.isEmpty){
                sysUtterance = "I don't see any object around. Try again"
            } else {
                sysUtterance = "There " + (pois.count > 1 ? "are " : "is ") + "\(pois.count) " + (pois.count > 1 ? "places" : "place") + " nearby. " + pois.joined(separator: ", ")
            }
            break
            
        default:
            break
        }
        if (!sysUtterance.isEmpty) {            
            wayfindingController.outputMessage(message: sysUtterance, priority: priority)
        }
        systemIntent = .unknown
        print("<<>> systemIntent = .unknown (ConversationalProxy)")
    }
    
    
    func computeClosestEntity(entity: String, candidates: [String], force: Bool=false) -> String? {
        if let embedding = NLEmbedding.sentenceEmbedding(for: .english) {
            var minDistance = Float(Int.max)
            var closestEntity = ""
            
            for candidate in candidates {
                let dist = Float(embedding.distance(between: entity, and: candidate.lowercased()))
                print("candidate: \(candidate.lowercased()). Distance: \(dist)")
                if (dist < minDistance) {
                    minDistance = dist
                    closestEntity = candidate
                }
            }
            
            if (minDistance <= Globals.thresholdWordSimilarity || force) {
                return closestEntity
            }
            
            /// list the closest x words
            //embedding.enumerateNeighbors(for: word, maximumCount: 5) { neighbor, distance in
            //    print("\(neighbor): \(distance.description)")
            //    return true
            //}
        }
        return nil
    }
    
    
    func computeSimEntity(_ candidate: String) -> Bool {
        if let embedding = NLEmbedding.sentenceEmbedding(for: .english) {
            let dist = Float(embedding.distance(between: entity, and: candidate.lowercased()))
            print("candidate: \(candidate). Distance: \(dist)")
            if (dist <= Globals.thresholdWordSimilarity) {
                return true
            }
        }
        return false
    }
    
}
