//
//  Constants.swift
//  prototype3
//
//  Created by Oscar Romero on 2/23/23.
//

import Foundation



// It contains a set of global variables and constants used
// and accessed across the project.

public struct DistUnit {
    var value: Float
    var unit: Globals.DistUnitEnum
}

public struct ObjectPosition {
    var pos: simd_float4x4
    var isRayCasted: Bool   // true if raycast worked, else if position is in front of the camera
}

public class Globals {
    
    // modify when generating a new build
    static let version = "3.7"
    static let isDebuggingOn = true
    
    
    // General
    static let conv = "conv"
    static let woz = "woz"
    static var prefUnit: DistUnitEnum = .feet   // this is the user's preferred unit for navigation
    static var shouldPauseDetection = false     // this is helpful for taking snapshots
    static var useWoZ = false
    static var shouldRenderNavPath = true
    static var shouldRunDiagnostics = true
    static var shouldShowErrorAlerts = false
    static var shouldEnableTransit = true
    static var experimentalCondition = ExpCondition.OD_SA.rawValue
    static var setAllAnchorsToRef = false
    
    // UI Constants
    static let rectangleViewAlpha: CGFloat = 0.2
    static let rectangleViewCornerRadius: CGFloat = 5.0

    
    // Dropping anchors Constants
    static let newSession = "New Session"
    static let waypointTag = "Waypoint"
    static let poiTag = "Point of Interest"
    static let maxNumAnchors = 35  // 5 this is the max number of anchors in ASAAnchorLocateCriteria.identifiers
    static var numAnchorsToDiscover = 3 // 35
    static var altitudeThreshold = DistUnit(value: 1.8, unit: .meters)
    
    // Conversation
    static var convModel = ConversationalModel.local
    static var thresholdWordSimilarity: Float = 1.0
    static var thresholdSentenceSimilarity: Float = 1.2  // empirically determined
    
    // Speech
    static let speechRateFast: Float = 0.5 // 0.6
    static let speechRateNormal: Float = 0.5 // 0.5
    static let enqueueUtterances = false
    static let utteranceSeparator: String = "@@@"
    static let timeSilenceEndRecognition = -2.0
    static let delayDetectStopRecognition: DispatchTimeInterval = .seconds(1)
    static var shouldUseSilenceToStopRecognition = true
    
    // Object Detection
    static let DETECTION_THRESHHOLD: Float = 0.5
    static let OBJ_DET_UPD_FREQ = -3.0      //seconds
    static let INTERVAL_FOR_DETECTION = -10.0 //seconds
    static let INTERVAL_FOR_ECHOLOCATION = -15.0 //seconds
    static let INTERVAL_ECHOLOCATION_PROCESSING = -1.0
    static var enableObjectDetection = true
    static var conditionODonSAoff = false
    static var conditionODoffSAon = false
    static var conditionODonSAon = true
    
    static var minDistForObjDetection = DistUnit(value: 0.7, unit: .meters)
    
    // Text Recognition
    static let iterationsToStableText = 10
    static let noTextIsRecognized = "noTextIsRecognized"
    static let textRecognitionThreshold: Float = 0.6
    static let percTextSimilarity = Float(20.0)
    
    
    // Wayfinding Constants
    static var walkingDistance = DistUnit(value: 0.5, unit: .meters) // min distance traveled in 1 sec to be considered as "walking"
    static var destinationDistance = DistUnit(value: 1.0, unit: .meters)
    static var waypointDistance = DistUnit(value: 2.0, unit: .meters)
    static var firstWaypointDistance = DistUnit(value: 1.0, unit: .meters)
    static var approachingDistance = DistUnit(value: 3.0, unit: .meters)
    static var gettingLostDistance = DistUnit(value: 1.0, unit: .meters)
    static var movingAwayDistance = DistUnit(value: 1.0, unit: .meters) //0.2
    static var announcingPoIDistance = DistUnit(value: 0.0, unit: .meters)
    static var minDistToConsiderDisplacement = DistUnit(value: 0.3, unit: .meters)
    static var minDistToBeRepetitive = DistUnit(value: 0.5, unit: .meters)
    static var distIntervalInstruction = DistUnit(value: 6.0, unit: .meters)
    static var discoveryRadius = DistUnit(value: 3.0, unit: .meters)
    static var distAnchorInFront = DistUnit(value: 6.0, unit: .meters)    
    static var lowerBoundAngle = Float(30)
    static var midBoundAngle = Float(80) // we used to use 90, but angles such as 89 leads to "slightly turn" rather than "turn"
    static let upperBoundAngle = Float(165)
    static let shouldRestartSession = true
    static var shouldUseSlightRotation = true
    static var shouldUseAudioFeedbackNav = false
    static var makeSpeakButtonInvisible = true
    static var searchMode: SearchMode = .discovery // .batch
    static let timeSearching = -15.0 // 15 seconds
    static let timeBetweenInstructions = -5.0 //5 seconds
    static let intervalWorldModels = -0.5           //-1.0
    static let timeIntervalInstruction = -1.0       // secs
    static let timeToRepeatInstruction = -15.0      // how often a "duplicated" instruction must be repeated (secs)
    static let timeIntervalSeenObject = -60.0       // secs
    static let timeIntervalWalking = -1.0
    static let delayWayfindingLoop: DispatchTimeInterval = .milliseconds(200)
    
    // Anchors
    static let delaySearchAnchors: DispatchTimeInterval = .milliseconds(500)
    
    
    // ML Constants
    static let localModelFile = (name: "lite-model_object_detection_mobile_object_labeler_v1_1", type: "tflite")
    static let labelConfidenceThreshold = 0.75
    static let smallDotRadius: CGFloat = 4.0
    static let lineWidth: CGFloat = 3.0
    static let padding: CGFloat = 10.0
    static let resultsLabelHeight: CGFloat = 200.0
    static let resultsLabelLines = 5
    static let imageLabelResultFrameX = 0.4
    static let imageLabelResultFrameY = 0.1
    static let imageLabelResultFrameWidth = 0.5
    static let imageLabelResultFrameHeight = 0.8
    static let segmentationMaskAlpha: CGFloat = 0.5
            
    
    // colors
    
    // Colors for the local anchors to indicate status
    static let readyColor = UIColor.blue.withAlphaComponent(0.6)           // light blue for a local anchor
    static let savedColor = UIColor.green.withAlphaComponent(0.6)          // green when the cloud anchor was saved successfully
    static let foundColor = UIColor.red.withAlphaComponent(0.8)            // red when we successfully located a cloud anchor
    static let deletedColor = UIColor.black.withAlphaComponent(0.6)        // grey for a deleted cloud anchor
    static let discardColor = UIColor.black.withAlphaComponent(0)          // grey for a deleted cloud anchor
    static let failedColor = UIColor.red.withAlphaComponent(0.6)           // red when there was an error
    static let otherColor = UIColor.blue.withAlphaComponent(0.8)           // blue for all the anchors except the next waypoint
    static let selectedColor = UIColor.blue.withAlphaComponent(0.6)        // light blue for a local anchor
    static let invisibleColor = UIColor.white.withAlphaComponent(0.0)      // invisible
    static let waypointColor = UIColor.red.withAlphaComponent(0.8)
    static let poiColor = UIColor.blue.withAlphaComponent(0.8)
    
    
    
    // MARK: - Enums

    public enum InstructionCode: String {
        case turnRight              = "turnRight"
        case turnSlightlyRight      = "turnSlightlyRight"
        case turnLeft               = "turnLeft"
        case turnSlightlyLeft       = "turnSlightlyLeft"
        case turnAround             = "turnAround"
        case walkStraight           = "walkStraight"
        case turning                = "turning"
        case approachingWaypoint    = "approachingWaypoint"
        case movingAwayWaypoint     = "movingAwayWaypoint"
        case nothing                = "nothing"
        case stop                   = "stop"
    }

    public enum UserIntent: String, CaseIterable {
        case reqDetectInFront           = "reqDetectInFront"       // list objects in front
        case reqDetectAround            = "reqDetectAround"        // continuously list objects around (every 10 secs)
        case reqSearchInFront           = "reqSearchInFront"       // search for a specific object in front
        case reqSearchAround            = "reqSearchAround"        // search for a specific object around
        case reqDistanceToObj           = "reqDistanceToObj"       // raycast to all objects of the same category (e.g., chairs)
        case reqObjPosition             = "reqObjPosition"
        case reqCheckRoomEmpty          = "reqCheckRoomEmpty"
        case infDestination             = "infDestination"
        case reqDetectAnchorsInFront    = "reqDetectAnchorsInFront"
        case reqDetectAnchorsAround     = "reqDetectAnchorsAround"
        case reqRecognizeAllText        = "reqRecognizeAllText"             // reads anything in front
        case reqRecognizeSpecificText   = "reqRecognizeSpecificText"        // searches and reads something specific
        case reqRepeatInstruction       = "reqRepeatInstruction"
        case reqLost                    = "reqLost"
        case reqRelocate                = "reqRelocate"
        case reqEcholocation            = "reqEcholocation"
        case reqCheckChairEmpty         = "reqCheckChairEmpty"
        case reqAnchorInfo              = "reqAnchorInfo"
        case reqSceneUnderstanding      = "reqSceneUnderstanding"
        case reqDescribeSurroundings    = "reqDescribeSurroundings"
        case reqStopDescription         = "reqStopDescription"
        case reqFindPointsOfInterest    = "reqFindPointsOfInterest"
        case unknown                    = "unknown"
        
        // TODO: do not use these intents (for now)
        case infPath                    = "infPath"
        case reqCheckDoorOpen           = "reqCheckDoorOpen"       // raycast to determine if detected door is open        
        case reqFindAnotherPath         = "reqFindAnotherPath"
        case infConfirmRoute            = "infConfirmRoute"
    }


    public enum SystemIntent : String {
        case utterDetectedObjects       = "utterDetectedObjects"
        case utterSearchedObjects       = "utterSearchedObjects"
        case utterDetectedAnchors       = "utterDetectedAnchors"
        case utterDistance              = "utterDistance"
        case utterDoorOpen              = "utterDoorOpen"
        case utterRoomEmpty             = "utterRoomEmpty"
        case utterObjectPosition        = "utterObjectPosition"
        case utterLookingForAnchors     = "utterLookingForAnchors"
        case utterWrongDestination      = "utterWrongDestination"
        case utterFallback              = "utterFallback"
        case utterRecognizeSpecText     = "utterRecognizeSpecText"
        case utterRecognizeAllText      = "utterRecognizeAllText"
        case utterProcessing            = "utterProcessing"
        case utterMultiPath             = "utterMultiPath"
        case utterLastInstruction       = "utterLastInstruction"
        case utterPanOver               = "utterPanOver"
        case utterPanOverAndSearch      = "utterPanOverAndSearch"
        case utterTooCloseForDetection  = "utterTooCloseForDetection"
        case utterWarningSurroundings   = "utterWarningSurroundings"
        case utterEcholocation          = "utterEcholocation"
        case utterChairEmpty            = "utterChairEmpty"
        case utterTest                  = "utterTest"
        case utterAnchorInfo            = "utterAnchorInfo"
        case utterSceneUnderstanding    = "utterSceneUnderstanding"
        case utterFindPointsOfInterest  = "utterFindPointsOfInterest"
        case unknown                    = "unknown"
        case provideNavInstruction      = "provideNavInstruction"
    }

    public enum DMStep {
        case waiting
        case processNewIntent
        case detectingObjInFront
        case detectingAnchorInFront
        case detectingObjAround
        case detectingAnchorAround
        case searchingObjInFront
        case searchingAnchorInFront
        case searchingObjAround
        case detecting
        case computeDistance
        case checkingDoorOpen
        case checkingRoomEmpty
        case stopDetecting
        case computeObjPosition
        case pickPath
        case provideMultiPath
        case fallback
        case recognizingSpecificText
        case recognizingAllText
        case repeatInstruction
        case stopSpeech
        case gettingLost
        case echoLocateObject
        case relocate
        case warnUser
        case checkingChairEmpty
        case describeAnchorInfo
        case understandScene
        case describeSurroundings
        case stopDescription
        case findPointsOfInterest
    }

    public enum InstructionStep {
        case walking
        case approaching
        case arrived
    }

    public enum Priority: Int {
        case lowest = 1     //
        case low = 2        // listing objects from Object Detection
        case medium = 3     // navigational instruction (turn right and walk ...)
        case high = 4       // answers from server (WoZ), arrive at waypoint
        case highest = 5    // move the phone to reorient, arrive at destination, conversation
    }
        
    public enum SearchStatus {
        case reference      // it searches for isRef and associated links -> only once, it doesn't require any "found" anchor
        case batches        // it searches batches according to numAnchors (first 35, then the next 35 and so on) -> it can be called multiple times, it doesn't requires "found" anchors
        case discovery      // it searches for nearby anchors (gradually discovering waypoints) -> it can be called multiple times, it does require "found"
        case relocate
        case waiting
    }

    public enum TypeDetectedObject {
        case anchor
        case object
        case all
    }
    
    public enum InstrumentationStep: uint {
        case prepare                 // prepare to start
        case createCloudAnchor       // the session will create a cloud anchor
        case lookForAnchor           // the session will look for an anchor
        case lookForNearbyAnchors    // the session will look for nearby anchors
        case stopWatcher             // the watcher will stop looking for anchors
        case deleteFoundAnchors      // the session will delete found anchors
        case stopSession             // the session will stop and be cleaned up
        case startWayfinding
        case lookForNextAnchor
    }

    public enum WayfindingStep: uint {
        case doNothing
        case prepare
        case startConversation
        case getPathPlan
        case startSession
        case lookForBatchAnchors
        case doNavigation
        case batchAnchorsFound
    }
    
    public enum Altitude: String {
        case sameAltitude   = "sameAltitude"
        case above          = "above"
        case below          = "below"
    }
    
    public enum DistUnitEnum: String, CaseIterable {
        case meters = "meters"
        case feet = "feet"
        case steps = "steps"
    }
    
    public enum AnchorProperties: String {
        case description    = "description"
        case movingCloser   = "moving closer"
        case movingAway     = "moving away"
        case firstTimeSeen  = "first time seen"
    }
    
    public enum WaypointCategory: String, CaseIterable {
        case standard       = "standard"
        case elevator       = "elevator"
        case stair          = "stair"
        case door           = "door"
    }
    
    public enum PoICategory: String, CaseIterable {
        case room               = "room"
        case restroom           = "restroom"
        case drinkingFountain   = "drinking fountain"
        case other              = "other"
    }
    
    public enum OperationState {
        case none
        case creatingAnchor
    }
    
    public enum SearchMode: String, CaseIterable {
        case discovery          = "discovery"
        case nearby             = "nearby"
        case batch              = "batch"
    }
    
    public enum ExpCondition: String, CaseIterable {
        case OD                 = "OD"          // OD: object detection
        case SA                 = "SA"          // SA: patial anchors
        case OD_SA              = "OD+SA"       // OD+SA: both
    }
    
    public enum RelativePosition {
        case behind
        case inFront
    }
    
    public enum StateSpeechRecognition {
        case started
        case stopped
    }
    
    public enum ConversationalModel: String, CaseIterable {
        case local      = "Local"
        case gpt2       = "GPT-2"
        case llama2     = "Llama-2"
    }
    
    public enum InteractionMode: String {
        case none                   = "none"
        case sceneUnderstanding     = "sceneUnderstanding"
        case anchorExploration      = "anchorExploration"
        case standardInteraction    = "standardInteraction"
    }
    
}





