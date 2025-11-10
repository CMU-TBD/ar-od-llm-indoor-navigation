//
//  NavigationViewController.swift
//  prototype2
//
//  Created by Oscar Romero on 4/13/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import Foundation
import Speech
import AVFoundation
import MLKit
import MLImage
import OrderedCollections


struct VisitedWaypoint {
    let anchorId:               String
    let position:               SCNVector3
    var didUtterMoveCloser:     Bool
    var didUtterMoveAway:       Bool
    var didUtterFirstTimeSeen:  Bool
    var werePoIsAnnounced:      Bool
    var didRelocate:            Bool
    var didUtterElevatorStair:  Bool
    var moveCloserInstruction:  String
    var moveAwayInstruction:    String
    var firstTimeSeenInstruction:    String
    var currentAnchor:          AnchorData
    var nextAnchor:             AnchorData?
    var lastDistUttered:        Float
}


class WayfindingViewController: BaseAnchorsViewController, SFSpeechRecognizerDelegate, SpeechListener, LabelVisualizer {
    
            
    // controllers
    var speechController: SpeechController!
    var audioController: AudioController!
    var workflowController: WayfindingWorkflowController!
    var convControllerGPT2: GPT2ConversationalController!
    var convControllerPipe: LocalConversationalController!
    var convControllerLlama2: Llama2ConversationalController!
    var convController: ConversationalProxyController!
    var objDetController: ObjDetectionMLKitController!
    var textRecognitionController: TextRecognitionController!
    var taskController: TaskController!
    
    // UI
    var speakButton: CustomButton!
    var asrLabel: UILabel!
    var protectedUIElements = [UIView]()
    var lastFrame: CMSampleBuffer?
    let releasedBackground = Globals.makeSpeakButtonInvisible ? UIColor.clear : UIColor(red: 93/255, green: 168/255, blue: 1, alpha: 0.6)
    let pressedBackground = Globals.makeSpeakButtonInvisible ? UIColor.clear : UIColor.lightGray.withAlphaComponent(0.6)
    lazy var annotationOverlayView: OverlayView = {
        precondition(isViewLoaded)
        let annotationOverlayView = OverlayView(frame: .zero)
        annotationOverlayView.translatesAutoresizingMaskIntoConstraints = false
        return annotationOverlayView
    }()
    
    // data structures
    var lastWorldModel: WorldModel = [:]    
    var batches: [String: [String]] = [:]
    var batchLoaded: [String: Bool] = [:]
    var idsToSearch: [String] = []
    var anchorsDescribed: [String] = []
    var objectPositions : [String: ObjectPosition] = [:]
    var instructionsQueue: [String] = []
    var visitedWaypoints: [VisitedWaypoint] = []
    var allPositions: [String: PositionData] = [:]
    var boundingBoxesAndLabels = [BoundingBox]()
    var objectApproachingDistance = [String: DistUnit]()
    let warnLabels = ["person"] // bus
    
    // timers
    var lastInstructionTime : NSDate!
    var lastWMTime : NSDate?
    var lastTimeSawObject = [String: NSDate]()
    
    // flags
    var isFirstResponse : Bool!
    var isSpeaking : Bool!
    var isFirstInstruction: Bool!
    var removeLabels: Bool = false
    var startInstruction = false
    var isNewWaypoint = false
    var isInvisible = false
    var displayBoundingBox = true
    var shouldStartLoop = true
    var enableObjDetection = true   // OD can be enabled/disabled depending on conversational workflow. This is different from useObjectDetection
    var wasOutputGenerated = false
    var shouldDoTextRecognition = false
    var freezeDetection = false
    var newConversation = true
    var isWayfindingPaused = false
    var didNavigationStart = false
    var hasArrived = false
    
    // misc
    var navigationalInstruction = ""
    var prevAngle : Float = 0.0
    var curAngle : Float = 0.0
    var lastDistanceFloat : Float = 10000.0
    var lastDistUttered : Float = 10000.0
    var curDistanceFloat : Float = 0.0
    var lastInstructionCodes: [Globals.InstructionCode] = [.nothing]
    var anchorToSearch = "root"
    var currentBatch = "1"
    var destination = ""
    var startAnchorId = ""
    var stopAnchorId = ""
    var output = ""
    var lastTurnWaypoint = ""    // waypoint id referred in the last turn
    var priorWaypoint = ""       // previous visited waypoint
    var curInstructionCode = ""
    var lastUtteredInstruction = ""
    var distanceObject = [String: String]()
    var reorientInstruction = ""
    private let TAG = String(describing: WayfindingViewController.self)
    var interactionModePrev = Globals.InteractionMode.none    
    
    
    
    /* *********************************************************
     ********************* UI MANAGEMENT ***********************
     **********************************************************/
    
    
    // MARK: - View Management
    
    override func viewDidLoad() {
        setSceneView()
        setUpAnnotationOverlayView()
        filterAnchors()
        LoggerConv.getInstance().setConvId(anchorController.sessionId)
        
        func addButton() -> UIButton {
            let result = UIButton(type: .system)
            result.setTitleColor(.black, for: .normal)
            result.setTitleShadowColor(.white, for: .normal)
            result.backgroundColor = UIColor.lightGray.withAlphaComponent(0.6)
            if (topView != nil){
                topView.addSubview(result)
            }
            return result
        }
        
        
        speakButton = CustomButton(type: .system)
        speakButton.setTitleByState(Globals.makeSpeakButtonInvisible ? "" : "Speak", for: .normal)
        speakButton.setTitleByState(Globals.makeSpeakButtonInvisible ? "" : "Speaking", for: .disabled)
        speakButton.setBackgroundColor(pressedBackground, for: .disabled)
        speakButton.setBackgroundColor(releasedBackground, for: .normal)
        
        let longPressedGesture = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        longPressedGesture.minimumPressDuration = 2
        let doubleTapGesture = UITapGestureRecognizer(target: self, action: #selector(didDoubleTap(_:)))
        doubleTapGesture.numberOfTapsRequired = 2
        doubleTapGesture.delaysTouchesBegan = true
        let singleTapGesture = UITapGestureRecognizer(target: self, action: #selector(didTap(_:)))
        singleTapGesture.numberOfTapsRequired = 1
        singleTapGesture.require(toFail: doubleTapGesture)
        singleTapGesture.delaysTouchesBegan = true
        
        // we need to disable swaping so the user won't accidentally
        // freeze object detection
        speakButton.translatesAutoresizingMaskIntoConstraints = false
        let swipeGestureUp = UISwipeGestureRecognizer(target: self, action: #selector(didSwipe(_:)))
        swipeGestureUp.direction = .up
        swipeGestureUp.allowedPressTypes = []
        speakButton.addGestureRecognizer(swipeGestureUp)
        let swipeGestureDown = UISwipeGestureRecognizer(target: self, action: #selector(didSwipe(_:)))
        swipeGestureDown.direction = .down
        swipeGestureDown.allowedPressTypes = []
        speakButton.addGestureRecognizer(swipeGestureDown)
        let swipeGestureLeft = UISwipeGestureRecognizer(target: self, action: #selector(didSwipe(_:)))
        swipeGestureLeft.direction = .left
        swipeGestureLeft.allowedPressTypes = []
        speakButton.addGestureRecognizer(swipeGestureLeft)
        let swipeGestureRight = UISwipeGestureRecognizer(target: self, action: #selector(didSwipe(_:)))
        swipeGestureRight.direction = .right
        swipeGestureRight.allowedPressTypes = []
        speakButton.addGestureRecognizer(swipeGestureRight)
        let panGestureRecognizer = UIPanGestureRecognizer(target: self, action: #selector(didPan(_:)))
        panGestureRecognizer.allowedPressTypes = []
        speakButton.addGestureRecognizer(panGestureRecognizer)
        
        speakButton.addGestureRecognizer(doubleTapGesture)
        speakButton.addGestureRecognizer(singleTapGesture)
        speakButton.addGestureRecognizer(longPressedGesture)
        view.addSubview(speakButton)
        
        // Disable the speak button until authorization has been granted.
        speakButton.isEnabled = false
        asrLabel = addLabel()
        protectedUIElements.append(asrLabel)
        
        super.viewDidLoad()
        mainButton.isHidden = true
        feedbackControl.isHidden = true
        
        do {
            try self.speechController = SpeechController.getInstance()
            self.speechController.addListener(self)
            self.audioController = self.speechController.audioController                    
            
            objDetController = ObjDetectionMLKitController()
            textRecognitionController = TextRecognitionController(visualizer: self)
            convControllerGPT2 = GPT2ConversationalController(speech: speechController,
                                                         object: objDetController,
                                                         wayfinding: self)
            convControllerLlama2 = Llama2ConversationalController(speech: speechController,
                                                         object: objDetController,
                                                         wayfinding: self)
            
            convControllerPipe = LocalConversationalController(speech: speechController,
                                                                 object: objDetController,
                                                                 wayfinding: self)
            SessionController.getInstance().reset()
        } catch let error {
            addErrorLog(TAG + ".error (viewDidLoad): Mic is not working. \(error.localizedDescription)")
        }                        
        
        let conv = LocalConversationalController(speech: speechController, object: objDetController, wayfinding: self)
    }
    
    func filterAnchors() {
        /// experimental conditions (MobiSys paper)
        if (Globals.setAllAnchorsToRef) {
            var anchorSession = OrderedDictionary<String, AnchorData>()
            var anchorsToHide = [String]()
            for anchor in anchorController.anchorsSession.values {
                anchor.isRef = true
                if (!Globals.conditionODonSAoff
                    //|| anchor.properties["isDestination", default: "false"] == "true"
                    || anchor.type == Globals.waypointTag) {
                    anchorSession[anchor.anchorId] = anchor
                } else {
                    anchorsToHide.append(anchor.anchor)
                }
            }
            for anchor in anchorSession.values {
                for name in anchorsToHide {
                    if (anchor.links.keys.contains(name)) {
                        anchor.links.removeValue(forKey: name)
                    }
                }
            }
            anchorController.anchorsSession = anchorSession
        }
    }
    
    override func releaseResources() {
        super.releaseResources()
        speechController.stop()
        audioController.stop()
        objDetController.stop()
        textRecognitionController.stop()
        //TaskController.reset()
    }
    
    
    @objc
    func takeScreenshot(_ gesture: UITapGestureRecognizer) {
        let screenshot = sceneView.snapshot()
        UIGraphicsEndImageContext()
        // Save the screenshot to the Photos library
        UIImageWriteToSavedPhotosAlbum(screenshot, nil, nil, nil)
    }
    
    
    func setUpAnnotationOverlayView() {
        sceneView.addSubview(annotationOverlayView)
        topView = annotationOverlayView
        NSLayoutConstraint.activate([
            annotationOverlayView.topAnchor.constraint(equalTo: sceneView.topAnchor),
            annotationOverlayView.leadingAnchor.constraint(equalTo: sceneView.leadingAnchor),
            annotationOverlayView.trailingAnchor.constraint(equalTo: sceneView.trailingAnchor),
            annotationOverlayView.bottomAnchor.constraint(equalTo: sceneView.bottomAnchor),
        ])
        annotationOverlayView.clearsContextBeforeDrawing = true
        annotationOverlayView.backgroundColor = UIColor(white: 1, alpha: 0.0) // transparent
    }
    
    override public func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        // Configure the SFSpeechRecognizer object already
        // stored in a local member variable.
        speechController.getSpeechRecognizer().delegate = self
        
        // Asynchronously make the authorization request.
        SFSpeechRecognizer.requestAuthorization { authStatus in
            
            // Divert to the app's main thread so that the UI
            // can be updated.
            OperationQueue.main.addOperation {
                switch authStatus {
                case .authorized:
                    self.speechController.startBackgroundTask()
                case .denied:
                    self.speakButton.setTitle("User denied access to speech recognition", for: .normal)
                    self.speechController.isAuthorized = false
                case .restricted:
                    self.speakButton.setTitle("Speech recognition restricted on this device", for: .normal)
                    self.speechController.isAuthorized = false
                case .notDetermined:
                    self.speakButton.setTitle("Speech recognition not yet authorized", for: .normal)
                    self.speechController.isAuthorized = false
                default:
                    self.speechController.isAuthorized = false
                }
            }
        }
        
        self.workflowController = WayfindingWorkflowController(self)
        /// schedule postDidAppear to be triggered in 2 seconds
        perform(#selector(postDidAppear), with: nil, afterDelay: 2)
    }
    
    
    @objc func postDidAppear() {
        start()
    }
    
    override func layoutButtons() -> CGFloat{
        let width = super.layoutButtons()
        
        // Large button:
        if (Globals.makeSpeakButtonInvisible) {
            layoutControl(speakButton, top: Double(sceneView.bounds.size.height - 670), lines: Double(16.0), wideSizeNew: 370)
        }
        // Normal button:
        else {
            layoutControl(speakButton, top: Double(sceneView.bounds.size.height - 100), lines: Double(2.0), wideSizeNew: 370)
        }
        
        // TODO: Uncomment this block if showing ASR output on the screen is desired
        //layoutControl(speakButton, top: Double(sceneView.bounds.size.height - 130), lines: Double(1.0), wideSizeNew: 370)
        //layoutControl(asrLabel, top: Double(sceneView.bounds.size.height - 80), lines: Double(1.0), wideSizeNew: 370)
        return width
    }
    
    @objc
    func didTap(_ gesture: UITapGestureRecognizer) {
        if (Globals.shouldPauseDetection) {
            freezeDetection = !freezeDetection
        }
    }
    
    @objc
    func didSwipe(_ gesture: UISwipeGestureRecognizer) {
        // do nothing. We need to disable this behavior so
        // blind users do not swipe away the screen accidentally
    }
    
    @objc private func didPan(_ sender: UIPanGestureRecognizer) {
        // do nothing. We need to disable this behavior so
        // blind users do not swipe away the screen accidentally
    }
        
    @objc
    func longPressed(_ gestureRecognizer: UILongPressGestureRecognizer) {
        // TODO
    }
    
    
    @objc func didDoubleTap(_ gesture: UITapGestureRecognizer) {
        /// Depending on the location the user taps on the screen, the system will
        /// enable scene understanding, anchor exploration, or standard interaction
        /// (i.e., object detection, echolocation, etc,)
        
        speechController.shouldProcessSpeechRecognition()
        
        let location = gesture.location(in: gesture.view)
        if (location.y > 400){
            if (location.x < 240) {
                /// lower left corner of the screen
                /// multi-turn conversation with scene understanding  (Llava)
                taskController.setInteractionMode(.sceneUnderstanding)
            } else {
                /// lower right corner of the screen
                /// multi-turn conversation with anchor exploration, etc. (Mistral)
                taskController.setInteractionMode(.anchorExploration)
            }
        } else {
            /// center of the screen
            /// conversation with object detection, echolocation, etc.
            taskController.setInteractionMode(.standardInteraction)
        }
    }
    
    
    @objc override func mainButtonTap(sender: UIButton) {
        // main button is not needed
    }
    
    @objc override func backButtonTap(sender: UIButton) {
        speechController.stopTTS()
        speechController.audioController.stopSounds()
        SpeechController.reset()
        super.backButtonTap(sender: sender)
    }
    
    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        ///Methods your app can implement to participate in SceneKit’s animation loop or perform additional rendering.
        ///https://developer.apple.com/documentation/scenekit/scnscenerendererdelegate
    }
    
    override func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
        let node = super.renderer(renderer, nodeFor: anchor)
        if (didRenderNodes && newConversation && speechController.isAuthorized) {
            uiQueue.async {
                self.speakButton.isEnabled = true
                self.newConversation = false
                self.workflowController.appendStep(.startConversation)
            }
        }
        return node
    }
    
    override func renderCube(_ visual: AnchorVisual) -> SCNBox {
        let cube = super.renderCube(visual)
        var color: UIColor!
        if (isInvisible) {
            color = Globals.invisibleColor
        } else {
            if (anchorController.anchorsSession[visual.identifier]!.type == Globals.waypointTag) {
                color = Globals.waypointColor
            } else {
                color = Globals.poiColor
            }
        }
        cube.firstMaterial?.diffuse.contents = color
        if (Globals.shouldRenderNavPath) {
            renderNavPath()
        }
        return cube
    }
    
    
    public func initAttributes(){
        lastTimeSawObject = [String: NSDate]()
        objectApproachingDistance = [String: DistUnit]()
        objectApproachingDistance["person"] = DistUnit(value: 6.0, unit: .meters)
        objectApproachingDistance["bus"] = DistUnit(value: 10, unit: .meters)
        warnLabels.forEach({ lastTimeSawObject[$0] = NSDate() })
        lastInstructionTime = NSDate()
        lastWMTime = NSDate()
        isFirstResponse = true
        isSpeaking = false
        startInstruction = false
        isFirstInstruction = true
    }
    
    func getParams() -> (CGFloat, CGFloat, UIImage){
        //let pixbuff : CVPixelBuffer? = (sceneView.session.currentFrame?.capturedImage)
        uiQueue.sync {
            //let tempViews = sceneView.subviews
            //sceneView.subviews.forEach({ $0.removeFromSuperview() })
            let snapshot = self.sceneView.snapshot()
            //tempViews.forEach({ sceneView.addSubview($0) })
            return (annotationOverlayView.frame.size.width, annotationOverlayView.frame.size.height, snapshot)
        }
    }

    
    func addLabels(labels boundingBoxesAndLabels: [BoundingBox], color: UIColor){
        uiQueue.async {
            if (self.displayBoundingBox){
                var objectOverlays: [ObjectOverlay] = self.annotationOverlayView.objectOverlays
                if (self.removeLabels) {
                    self.annotationOverlayView.objectOverlays = []
                    self.annotationOverlayView.setNeedsDisplay()
                    objectOverlays = []
                }
                                
                for boundingBox in boundingBoxesAndLabels {
                    let objectOverlay = ObjectOverlay(
                        name: boundingBox.object.label,
                        borderRect: boundingBox.rect,
                        confidence: boundingBox.object.confidence,
                        displayFont: UIFont.systemFont(ofSize: 14.0, weight: .medium),
                        index: boundingBox.object.index)

                    objectOverlays.append(objectOverlay)
                }
            
                print("&!& =========================")
                var jsonStr = ""
                do {
                    for oo in objectOverlays {
                        var d = [String: Any]()
                        d["object"] = oo.name
                        d["upper-left"] = oo.upperLeft
                        d["lower-right"] = oo.lowerRight
                        jsonStr += try Utils.toJsonAnyEncodable(d as AnyObject)
                    }
                    print("&!& \(jsonStr)")
                }catch{
                    print("error")
                }
                        
                // Hands off drawing to the OverlayView
                self.draw(objectOverlays: objectOverlays)
                self.bringViewsToFront()
            }
        }
    }
    
    /** Calls methods to update overlay view with detected bounding boxes and class names.
     */
    func draw(objectOverlays: [ObjectOverlay]) {
        self.annotationOverlayView.objectOverlays = objectOverlays
        self.annotationOverlayView.setNeedsDisplay()
    }
    
    
    func bringViewsToFront(){
        topView.bringSubviewToFront(asrLabel)
        topView.bringSubviewToFront(speakButton)
        topView.bringSubviewToFront(backButton)
        topView.bringSubviewToFront(relocateButton)
        topView.bringSubviewToFront(settingsButton)
    }

    
    func getWayfindingId() -> String {
        return self.anchorVisuals.keys.contains(self.pathIds[currentWaypointIdx]) ? self.pathIds[currentWaypointIdx] : self.priorWaypoint
    }
    
    func drawLineBetweenAnchors() -> SCNNode{
        orientationLineNode = super.drawLineBetweenAnchors(anchorStart: nil, anchorEnd: nil, line: orientationLineNode)
        return orientationLineNode
    }
    
    
    /* *********************************************************
     ********************* SPATIAL ANCHORS *********************
     **********************************************************/
    
    
    // MARK: - Spatial Anchors
    
    override func processAnchorLocated(_ anchor: ASACloudSpatialAnchor){
        super.processAnchorLocated(anchor)
        print("processAnchorLocated. Cloud Anchor found! Identifier: \(anchor.identifier ?? "nil")") //Location: \(BaseAnchorsViewController.matrixToString(value: anchor.localAnchor.transform))
        if (Globals.shouldRenderNavPath) {
            addLinksToReadyToDraw(anchor)
        }
    }
    
    override func onLocateAnchorsCompleted() {
        super.onLocateAnchorsCompleted()
        workflowController!.onLocateAnchorsCompleted()
    }
    
    
    func processNextWaypoint() -> Bool {
        /// it returns true if the current waypoint is the final destination
        
        print("!!! currentWaypointIdx: \(currentWaypointIdx)")
        print("!!! instance.path: \(anchorController.path!)")
        if (self.currentWaypointIdx == anchorController.path.count - 1) {
            // this is the destination
            return true
        }else{
            let tempPriorWaypoint = priorWaypoint
            currentWaypointIdx += 1
            priorWaypoint = expectedIdentifier
            expectedIdentifier = anchorController.path[currentWaypointIdx].anchorId!
            print("??? processing anchor: \(anchorController.getNameById(expectedIdentifier))")
            if let position = located[expectedIdentifier] {
                anchorController.setCurAnchorId(anchorId: expectedIdentifier)
                isNewWaypoint = true
                lastInstructionCodes = [.nothing]
                let nextAnchor = anchorController.path.count > currentWaypointIdx + 1 ?
                                anchorController.path[currentWaypointIdx+1] : nil
                let vw = VisitedWaypoint(anchorId: expectedIdentifier,
                                         position: position,
                                         didUtterMoveCloser: false,
                                         didUtterMoveAway: false,
                                         didUtterFirstTimeSeen: false,
                                         werePoIsAnnounced: false,
                                         didRelocate: false,
                                         didUtterElevatorStair: false,
                                         moveCloserInstruction: getMovingInstruction(instruction: Globals.AnchorProperties.movingCloser, anchorId: expectedIdentifier),
                                         moveAwayInstruction: getMovingInstruction(instruction: Globals.AnchorProperties.movingAway, anchorId: expectedIdentifier),
                                         firstTimeSeenInstruction: getMovingInstruction(instruction: Globals.AnchorProperties.firstTimeSeen, anchorId: expectedIdentifier),
                                         currentAnchor: anchorController.anchorsSession[expectedIdentifier]!,
                                         nextAnchor: nextAnchor,
                                         lastDistUttered: -1)
                visitedWaypoints.append(vw)
                
                if (self.anchorLocations.keys.contains(expectedIdentifier)) {
                    startNavigation(expectedIdentifier)
                }else{
                    relocate()
                    print("processNextWaypoint. expectedIdentifier [\(expectedIdentifier)] is not in \(self.anchorLocations.keys)")
                }
            }
            // reversing the operations
            else {
                print("@@@@@ expectedIdentifier \(expectedIdentifier) is not in located: \(located.keys)")
                expectedIdentifier = priorWaypoint
                priorWaypoint = tempPriorWaypoint
                currentWaypointIdx -= 1
                self.workflowController.workflowSteps.append(.lookForBatchAnchors)
            }
        }
        return false
    }
    
    override internal func sessionUpdated(_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASASessionUpdatedEventArgs!) {
        // do nothing to prevent showing the feedback message
    }
    
    
    // MARK: - Observers
    
    func listenServer(text: String) {
        // TODO
    }
    
    func triggerStopSpeaking() {
        instructionsQueue = instructionsQueue.filter({ $0 != "approaching" })
        if (!instructionsQueue.isEmpty) {
            outputMessage(message: instructionsQueue.removeFirst(),
                          preDelay: true,
                          priority: .medium)
        }
    }
    
    func addPathPlanStep() {
        isFirstResponse = false
        workflowController!.appendStep(Globals.WayfindingStep.getPathPlan)
    }
    
    func recognitionEnds(text: String) {
        convController.doNLU(text)
        convController.doDM()
        asrLabel.text = " \(text) "
    }
    
    // MARK: - Main Loop Management
    
    public func runObjDetectionAndConversationLoop(){
        // This is the main loop for detection and dialogue processing.
        if (isReset) {
            return
        }
        coreWorkflowQueue.asyncAfter(deadline: .now() + Globals.delayWayfindingLoop, execute: {
            if (AppDelegate.appState == "running"){
                self.doDetection()
                self.doConversation()
                self.doNavigation()
            }        
            /// Continuously run ML Kit whenever it's ready. (Preventing 'hiccups' in Frame Rate)
            self.runObjDetectionAndConversationLoop()
        })
    }
    
    
    func doDetection(){
        /// It performs object detection and text recognition.
        
        if (!freezeDetection && !Globals.conditionODoffSAon) {                        
            
            let params = getParams()
            
            // recognize objects
            removeLabels = true
            boundingBoxesAndLabels = objDetController.detectObjects(params: params)
            if(!shouldDoTextRecognition) {
                addLabels(labels: boundingBoxesAndLabels, color: .green)
            }
            
            // recognize text
            if(shouldDoTextRecognition) {
                textRecognitionController.recognizeText(params: params)
            }
                        
            computePosition()
            warnUserAboutSurroundings(boundingBoxesAndLabels)
        }
    }
    
    
    func doConversation(){
        convController = Globals.convModel == Globals.ConversationalModel.local ? convControllerPipe : Globals.convModel == Globals.ConversationalModel.gpt2 ? convControllerGPT2 : convControllerLlama2
        convController.doDM()
        convController.doNLG(priority: .highest)        
    }
    
    func doNavigation() {
        workflowController!.execWorkflow()
    }
    
    func startDetectionAndConversationLoop(){
        if (shouldStartLoop){
            shouldStartLoop = false
            runObjDetectionAndConversationLoop()
        }
    }
    
    func start() {
        if (!sessionStarted) {
            startSession()
            runAnchorSearchLoop()
            startDetectionAndConversationLoop()
            outputMessage(message: "Move the phone around", priority: .highest)
        }
    }
    
    
    // MARK: - Wayfinding
    
    func startNavigation(_ anchorId: String){
        workflowController!.appendStep(Globals.WayfindingStep.doNavigation)
        self.startInstruction = true
        self.isNewWaypoint = true
        self.anchorLoc = anchorLocations[anchorId]!.localAnchor.transform
        print("startNavigation. Setting anchorLoc to id: \(anchorId)")
    }
    
    func getPathPlan(){
        networkQueue.async { [self] in
            let results = Utils.makeRequest(host: Globals.conv,
                                            path: "gen-plan-prop",
                                            postString: ["session": anchorController.sessionId,
                                                         "start": startAnchorId,
                                                         "stop": stopAnchorId],
                                            doSync: true)
            print("@@@ results getPathPlan: \(results)")
            
            if (results == "") {
                GUIHelper.showAlert(message: "Not path plan found. Check whether anchors are properly linked in root_anchors.json", controller: self)
            } else {
                if let pathData = PathData.map(Utils.fromJsonToDict(text: results)!) {
                    var pathData = pathData
                    
                    /// experimental conditions (MobiSys paper)
//                    if (Globals.setAllAnchorsToRef) {
//                        var pathTemp = PathData()
//                        pathTemp.anchors = [:]
//                        pathTemp.path = ["plain route": [], "elevators": [], "stairs": []]
//                        for anchor in pathData.anchors.values {
//                            if (anchorController.anchorsSession.keys.contains(anchor.anchorId)) {
//                                pathTemp.anchors[anchor.anchorId] = anchor
//                                pathTemp.path["plain route"]!.append(anchor)
//                            }
//                        }
//                        pathData = pathTemp
//                    }
                    
                    for anchor in pathData.anchors.values{
                        if (!batches.keys.contains(anchor.batch!)) {
                            batches[anchor.batch!] = []
                        }
                        batches[anchor.batch!]!.append(anchor.anchorId!)
                        batchLoaded[anchor.batch!] = false
                    }
                    
                    idsToSearch = batches[currentBatch]!
                    anchorController.mutiPaths = pathData.path
                    
                    /// if there are more than one path, ask the user to pick one
                    var non_empty_paths = [String]()
                    anchorController.mutiPaths.forEach({ if (!$0.value.isEmpty) { non_empty_paths.append($0.key) } })
                    print("multipaths: \(anchorController.mutiPaths!)")
                    if (non_empty_paths.count > 1) {
                        convController.state = .provideMultiPath
                        convController.parameters = non_empty_paths.map({ $0.replacingOccurrences(of: "elevators", with: "elevator") })
                    } else {
                        let keyPath = non_empty_paths.first!
                        pickPath(keyPath: keyPath)
                    }
                }
            }
        }
    }
    
    func pickPath(keyPath: String) -> Bool {
        if (!anchorController.mutiPaths.keys.contains(keyPath)) {
            return false
        }
        print("!!! pickPath: \(keyPath)")
        self.pathIds.removeAll()
        anchorController.path = anchorController.mutiPaths[keyPath]!
        print("multipaths: \(anchorController.mutiPaths!)")
        print("keypath: \(anchorController.mutiPaths[keyPath]!)")
        for p in anchorController.path {
            self.pathIds.append(p.anchorId)
        }
        currentWaypointIdx = -1
        processNextWaypoint()
        return true
    }
    
    
    func jumpNextWaypoint(_ currentStep: Globals.InstructionStep) -> Globals.InstructionStep {
        /// it determines whether the wayfinding algorithm needs
        /// to jump to a different waypoint (closer to the destination)
        
//        if (currentWaypointIdx < anchorController.path.count) {
//            if let curAnchorCoord = located[anchorController.path[currentWaypointIdx].anchorId!] {
//                let curDist = Utils.getDistance(location: curAnchorCoord,
//                                                sceneView: sceneView,
//                                                dimensions: 2)
//                for idx in currentWaypointIdx+1..<anchorController.path.count {
//                    if let anchorCoord = located[anchorController.path[idx].anchorId!] {
//                        let distanceFloat = Utils.getDistance(location: anchorCoord,
//                                                              sceneView: sceneView,
//                                                              dimensions: 2)
//                        if (distanceFloat <= Globals.destinationDistance.value
//                            && distanceFloat < curDist) {
//                            currentWaypointIdx = idx
//                            expectedIdentifier = anchorController.path[idx].anchorId!
//                            outputMessage(message: "Recalculating route... Let's take a shortcut")
//                            return .approaching
//                        }
//                    }
//                }
//            }
//        }
        return currentStep
    }
    
    
    func generateNavigationalInstruction(preInstruction: String="") -> Globals.InstructionStep {
        var newStep: Globals.InstructionStep = .walking    
        
        if (!anchorVisuals.keys.contains(expectedIdentifier) || isWayfindingPaused) {
            return newStep
        }
                
        if let anchorCoord = located[expectedIdentifier] {
            let (altitude, distanceFloat, angle) = Utils.getDistOrientation(sceneView: sceneView,
                                                                            anchorCoord: anchorCoord)
            debugDistAngleAltitude(distanceFloat, angle, altitude)
            
            /// do not generate instruction if user is inside an elevator
            if (isInsideElevator(distance: distanceFloat, altitude: altitude)) {
                return .walking
            }
            
            if (!angle.isNaN) {
                audioController.playAudioFeedback(angle)
                wasOutputGenerated = false
                                
                if (startInstruction
                    && (lastInstructionTime!.timeIntervalSinceNow <= Globals.timeIntervalInstruction
                        || distanceFloat <= Globals.approachingDistance.value)) {
                    
                    /// the person arrived at their destination
                    if (distanceFloat <= Globals.destinationDistance.value
                        && didNavigationStart
                        && currentWaypointIdx == anchorController.path.count - 1) {
                        print("??? arrived destination 1. distance: \(distanceFloat)")
                        arrivedAtDestination()
                        print("??? arrived destination 2.")
                        newStep = .arrived
                    }
                    /// the person is approaching the next waypoint
                    else if (distanceFloat <= (workflowController.isFirstWaypoint ? Globals.firstWaypointDistance.value : Globals.waypointDistance.value)
                             && didNavigationStart
                             && currentWaypointIdx != anchorController.path.count - 1) {
                        
                        
                        arrivingAtNextWaypoint()
                        newStep = .approaching
                        print("??? approaching waypoint. distance: \(distanceFloat)")
                    }
                    else {
                        let (instructionCode, instruction) = computeNextInstruction(angle: angle, distFloat: distanceFloat)
                        if (!instruction.isEmpty){
                            /// step-by-step instructions to walk from one waypoint to the next one
                            walkTowardsNextWaypoint(code: instructionCode, instruction: instruction, preInstruction: preInstruction)
                        } else {
                            print(">>> far from waypoint. instruction: \(instruction)")
                        }
                        if (wasOutputGenerated){
                            print(">>> instruction: \(instruction). " +
                                  "angle: \(String(format: "%.1f", curAngle)). distance: \(String(format: "%.1f", curDistanceFloat)). anchor: \(anchorController.getNameById(expectedIdentifier))")
                        }
                    }
                    
                    if (wasOutputGenerated) {
                        didNavigationStart = true
                        lastInstructionTime = NSDate()
                        lastTurnWaypoint = expectedIdentifier
                        lastDistUttered = curDistanceFloat
                        visitedWaypoints[visitedWaypoints.count-1].lastDistUttered = lastDistUttered
                    }
                } else {
                    print(">>> Too soon to generate instruction. startInstruction: \(startInstruction). lastUpdateTime: \(lastInstructionTime!.timeIntervalSinceNow)")
                }
            } else {
                print(">>> angle is NaN")
            }
        }
        return newStep
    }
    
    
    var safetyTriggered = false
    func arrivedAtDestination() {
        let description = anchorController.path[currentWaypointIdx].properties[Globals.AnchorProperties.description.rawValue, default: ""]
        let message = "You have arrived at \(destination)!... \(description)"
        
        //hasArrived = true
        print(">>> message (arrived): \(message)")
        outputMessage(message: message, instructionCode: .nothing, lastInstructionCode: lastInstructionCodes.last!, priority: .highest)
        if let message = getPoIsNearbyInstruction(useLast: true) {
            instructionsQueue.append(message)
        }
        workflowController!.appendStep(Globals.WayfindingStep.doNothing)
        wasOutputGenerated = true
    }
    
    func arrivingAtNextWaypoint() {
        self.startInstruction = false
    }
    
    func computeNextInstruction(angle: Float, distFloat: Float) -> (Globals.InstructionCode, String) {
        prevAngle = curAngle
        lastDistanceFloat = curDistanceFloat
        curAngle = angle  
        curDistanceFloat = distFloat
        let instructionCode = getInstructionCode()
        var instruction = generateTurnInstruction(instructionCode)
        if (instructionCode == .walkStraight) {
            isNewWaypoint = false
        }
        curInstructionCode = instructionCode.rawValue
        return (instructionCode, instruction)
    }
    
    
    func walkTowardsNextWaypoint(code instructionCode: Globals.InstructionCode, instruction: String, preInstruction: String) {
        var messages: [String] = []
        wasOutputGenerated = false
        
        if (!preInstruction.isEmpty) {
            outputMessage(message: preInstruction)
        }
        else {
            /// 1. is the user getting further away from last waypoint?
            if let movingAwayInstruction = getMovingAwayInstruction() {
                print("==> 1. movingAwayInstruction. inside")
                messages.append(movingAwayInstruction)
            }
            
            /// 2. is approaching to the current waypoint?
            if let movingCloserInstructions = getMovingCloserInstruction(instructionCode: instructionCode) {
                print("==> 3. movingCloserInstruction. inside")
                messages += movingCloserInstructions
            }
            
            /// 3 should announce PoIs?
            if let announcingPoIs = getPoIsNearbyInstruction() {
                print("==> 2. announcingPoIs. inside")
                messages.append(announcingPoIs)
            }
        }
        
        var shouldAddInstructionCode = false
        if (messages.isEmpty) {
            let lastInstructionCode = getLastInstructionCode()
            
            /// 4. is the first time the anchor being seen?
            if let isFirstTimeSeen = getFirstTimeSeen() {
                messages.append(isFirstTimeSeen)
            }
            
            /// 5. is this a navigational instruction different from prior one?
            else if (!preInstruction.isEmpty ||
                (lastInstructionCode != instructionCode
                 && !areRepetitiveInstructions(instructionCode: instructionCode, lastInstructionCode: lastInstructionCode))){
                print("lastDistUttered: \(lastDistUttered - curDistanceFloat)")
                if (instructionCode != .walkStraight
                    || (lastDistUttered - curDistanceFloat > Globals.distIntervalInstruction.value
                        && instructionCode == .walkStraight)) {
                    let instruction = replaceWithVerticalTransport(instruction)
                    messages.append(instruction)
                    shouldAddInstructionCode = true
                    print("==> 4. different instruction code. inside")
                }
            }
            
            /// 6. the user is not moving and has passed some time, so repeat the last instruction.
            /// Repeat the instruction if has pased at least <timeToRepeatInstruction> seconds
            else {
                print("lastUpdateTime: \(lastInstructionTime!.timeIntervalSinceNow). lastDistUttered: \(lastDistUttered - curDistanceFloat). lastTurnWaypoint: \(lastTurnWaypoint). expectedIdentifier: \(expectedIdentifier)")
                if (lastInstructionTime!.timeIntervalSinceNow <= Globals.timeToRepeatInstruction
                    || (lastDistUttered - curDistanceFloat > Globals.distIntervalInstruction.value
                        && instructionCode == .walkStraight)
                    || lastTurnWaypoint != expectedIdentifier) {
                                    
                    print("==> 5. repeat. inside")
                    let instruction = replaceWithVerticalTransport(instruction)
                    messages.append(instruction)
                    shouldAddInstructionCode = true
                }
            }
        }
        print("!@# messages: \(messages)")
                        
        if (!messages.isEmpty) {
            wasOutputGenerated = true
            outputMessage(message: messages.removeFirst(),
                          instructionCode: instructionCode,
                          lastInstructionCode: lastInstructionCodes.last!,
                          priority: .medium,
                          rate: Globals.speechRateFast)
            instructionsQueue += messages
        }
        if (shouldAddInstructionCode) {
            lastInstructionCodes.append(instructionCode)
        }
        isFirstInstruction = false
    }
    
    
    func areRepetitiveInstructions(instructionCode: Globals.InstructionCode,
                                   lastInstructionCode: Globals.InstructionCode) -> Bool {
        
        let turning: [Globals.InstructionCode] = [.turnRight, .turnLeft, .turnSlightlyLeft, .turnSlightlyRight, .turnAround]
        
        /// checks if it has passed too little time between turning instructions
        print("areRepetitiveInstructions. time: \(Int(abs(lastInstructionTime!.timeIntervalSinceNow).rounded()))")
        if (turning.contains(instructionCode)
            && turning.contains(lastInstructionCode)
            && (lastInstructionTime!.timeIntervalSinceNow > Globals.timeBetweenInstructions )) {
                //|| abs(curDistanceFloat - lastDistUttered) <= Globals.minDistToBeRepetitive.value )) {
            return true
        }
        return false
    }
    
    
    func getLastInstructionCode() -> Globals.InstructionCode {
        for ic in lastInstructionCodes.reversed() {
            if (ic != .approachingWaypoint) {
                return ic
            }
        }
        return lastInstructionCodes.last!
    }
    
    
    
    func getMovingCloserInstruction(instructionCode: Globals.InstructionCode) -> [String]? {
        var messages: [String] = []
                
        print("====> getMovingCloserInstruction. instructionCode: \(instructionCode)")
        if (instructionCode == .approachingWaypoint) {
            if let currentWaypoint = visitedWaypoints.last {
            
                print("====> getMovingCloserInstruction. currentWaypoint: \(currentWaypoint)")
                print("====> getMovingCloserInstruction. didUtterMoveCloser: \(currentWaypoint.didUtterMoveCloser)")
                /// making sure that we utter the approaching instruction only once
                if (!currentWaypoint.didUtterMoveCloser) {
                    visitedWaypoints[visitedWaypoints.count - 1].didUtterMoveCloser = true
                    
                    /// we need to relocate when reaching a new floor (not a landing stair)
                    if let nextAnchor = takingStairs(), Globals.searchMode == .discovery {
                        //print("====> getMovingCloserInstruction. inside takingStairs")
                        if (nextAnchor.floor == Float(Int(nextAnchor.floor))){
                            //print("====> getMovingCloserInstruction. relocating")
                            relocate(useVoice: false)
                        }
                    }
                    
                    /// There are four cases:
                    /// 1) the waypoint has no turn but has a movingCloserInstruction: "movingCloserInstruction"
                    /// 2) the waypoint has a turn and a movingCloserInstruction: "e.g., approaching turn right. movingCloserInstruction"
                    /// 3) the waypoint has no turn no movingCloserInstruction: say nothing
                    /// 4) the waypoint has a turn and no movingCloserInstruction: "e.g., approaching turn right"
                    
                    /// if turnInstruction is empty means that no turn in the next waypoint is needed
                    let turnInstruction = calcOrientationNextWaypoint()
                    var floorInstruction = getVerticalTransportInstruction(turnInstruction: turnInstruction)
                    print("====> getMovingCloserInstruction. turnInstruction: \(turnInstruction)")
                    print("====> getMovingCloserInstruction. floorInstruction: \(floorInstruction)")
                    print("====> getMovingCloserInstruction. moveCloserInstruction: \(currentWaypoint.moveCloserInstruction)")
                    
                    messages.append(getApproachingInstruction(waypoint: currentWaypoint))
                    if (!currentWaypoint.moveCloserInstruction.isEmpty) {
                        print("====> movingCloserInstruction. 1")
                        /// case 1 (no turnInstruction but movingCloserInstruction)
                        if (turnInstruction.isEmpty) {
                            messages.append(floorInstruction)
                            messages.append(currentWaypoint.moveCloserInstruction)
                            print("====> movingCloserInstruction. 1.1: \(messages)")
                        }
                        /// case 2 (turnInstruction and movingCloserInstruction)
                        else {
                            if (messages.last!.starts(with: "approaching ")) {
                                messages.popLast()
                            }
                            messages.append(turnInstruction)
                            messages.append(currentWaypoint.moveCloserInstruction)
                            print("====> movingCloserInstruction. 1.2: \(messages)")
                        }
                    } else {
                        /// case 3 (no turnInstruction no movingCloserInstruction)
                        if (turnInstruction.isEmpty) {
                            var wp = ""
                            if (currentWaypoint.currentAnchor.type == Globals.waypointTag) {
                                wp = currentWaypoint.currentAnchor.category!.replacingOccurrences(
                                    of: Globals.WaypointCategory.standard.rawValue,
                                    with: Globals.waypointTag)
                            } else {
                                wp = currentWaypoint.currentAnchor.anchor
                            }

                            let dist = getTextUnits(curDistanceFloat)
                            if (wp != Globals.waypointTag) {
                                messages.append("approaching \(wp) in \(dist)")
                            } else {
                                /// if a waypoint has no PoI associated then it should be
                                /// a waypoint for turning in an intersection
                                if (hasPoI(currentWaypoint)) {
                                    messages.append("\(dist)") // walk \(dist)
                                }
                            }
                            messages.append(floorInstruction)
                            print("====> movingCloserInstruction. 1.3: \(messages)")
                        }
                        /// case 4 (turnInstruction but no movingCloserInstruction)
                        else {
                            messages.append(turnInstruction)
                            print("====> movingCloserInstruction. 1.4: \(messages)")
                        }
                    }
                                        
                    return messages.filter({ !$0.isEmpty })
                }
            }
        }
        
        return nil
    }
    
    func getApproachingInstruction(waypoint: VisitedWaypoint) -> String {
        let anchor = waypoint.currentAnchor
        if ([Globals.WaypointCategory.door.rawValue,
             Globals.WaypointCategory.stair.rawValue,
             Globals.WaypointCategory.elevator.rawValue].contains(anchor.category)) {
            return "approaching \(anchor.category!) in \(getTextUnits(curDistanceFloat))"
        }
        return ""
    }
    
    func hasPoI(_ currentWaypoint: VisitedWaypoint) -> Bool {
        for (link, _) in currentWaypoint.currentAnchor.links {
            if let poi = anchorController.anchorsSession[anchorController.getIdByName(link)!] {
                if (poi.type == Globals.poiTag) {
                    return true
                }
            }
        }
        return false
    }
    
    
    func getFirstTimeSeen() -> String? {
        let waypoint = visitedWaypoints[visitedWaypoints.count - 1]
        if (!waypoint.didUtterFirstTimeSeen
            && !waypoint.firstTimeSeenInstruction.isEmpty) {
            visitedWaypoints[visitedWaypoints.count - 1].didUtterFirstTimeSeen = true
            return waypoint.firstTimeSeenInstruction
        }
        return nil
    }
    
    func getMovingAwayInstruction() -> String? {
        if visitedWaypoints.count > 1 {
            let priorWaypoint = visitedWaypoints[visitedWaypoints.count - 2]
            let distance = Utils.getDistance(location: priorWaypoint.position, sceneView: sceneView)
            print("==> getMovingAwayInstruction: distance: \(distance)")
            print("==> getMovingAwayInstruction: instruction: \(priorWaypoint.moveAwayInstruction)")
            
            if (!priorWaypoint.didRelocate
                && priorWaypoint.currentAnchor.shouldRelocate
                && distance >= Globals.movingAwayDistance.value) {
                visitedWaypoints[visitedWaypoints.count - 2].didRelocate = true
                relocate(useVoice: false)
            }
            
            if (!priorWaypoint.didUtterMoveAway
                && !priorWaypoint.moveAwayInstruction.isEmpty
                && distance >= Globals.movingAwayDistance.value) {
                                                                
                visitedWaypoints[visitedWaypoints.count - 2].didUtterMoveAway = true
                var instruction = priorWaypoint.moveAwayInstruction
                print("==> getMovingAwayInstruction: \(instruction)")
                return instruction
            }
        }
        return nil
    }
    
    
    func getPoIsNearbyInstruction(useLast: Bool=false) -> String? {
        var poisNames: [String] = []
        let idx = useLast ? visitedWaypoints.count - 1 : visitedWaypoints.count == 1 ? 0 : visitedWaypoints.count - 2
        
        let waypoint = visitedWaypoints[idx]
        let distance = Utils.getDistance(location: visitedWaypoints[idx].position, sceneView: sceneView)
        //print("==> getPoIsNearbyInstruction. waypoint: \(waypoint.currentAnchor.anchor!)")
        //print("==> getPoIsNearbyInstruction. distance: \(distance)")
        if (!waypoint.werePoIsAnnounced
            && distance >= Float(Globals.announcingPoIDistance.value)) {
                
            visitedWaypoints[idx].werePoIsAnnounced = true
            for (link, _) in visitedWaypoints[idx].currentAnchor.links {
                if let poi = anchorController.anchorsSession[anchorController.getIdByName(link)!] {
                    //print("poi: \(poi)")
                    //print("anchor: \(poi.anchor!)")
                    if (poi.type == Globals.poiTag
                        && anchorController.path.last?.anchorId != poi.anchorId) {
                        visitedWaypoints[idx].werePoIsAnnounced = false
                        if let pos = located[poi.anchorId] {
                            let angle = Utils.getAngle(anchorCoord: pos,
                                                       sceneView: sceneView)
                            let orientation = Utils.getOrientation(angle: Int(angle))
                            poisNames.append("\(poi.properties["description", default: poi.anchor!]) \(Utils.convertOrientation(orientation))")
                            visitedWaypoints[idx].werePoIsAnnounced = true
                        }
                    }
                }
            }
            //print("==> getPoIsNearbyInstruction. pois: \(poisNames)")
        }
        
        if (poisNames.isEmpty) { return nil }
        return "There is a \(poisNames.joined(separator: ", a "))"
    }
    
    
    func addLog(){
        var entry = [String: AnyObject]()
        entry["speaker"] = "SYSTEM" as AnyObject
        entry["utterance"] = navigationalInstruction as AnyObject
        entry["intent"] = Globals.SystemIntent.provideNavInstruction.rawValue as AnyObject
        entry["type"] = "navigation" as AnyObject
        var navigation = [String: AnyObject]()
        navigation["anchorId"] = expectedIdentifier as AnyObject
        navigation["anchorName"] = anchorController.getNameById(expectedIdentifier) as AnyObject
        navigation["angle"] = curAngle as AnyObject
        navigation["distance"] = curDistanceFloat as AnyObject
        navigation["instructionCode"] = curInstructionCode as AnyObject
        entry["navigation"] = navigation as AnyObject
        LoggerConv.getInstance().addSystemTurn(turn: entry as AnyObject, controller: self)
    }
    
    
    override func outputMessage(message: String,
                                preDelay: Bool = false,
                                postDelay: Bool = false,
                                instructionCode: Globals.InstructionCode? = nil,
                                lastInstructionCode: Globals.InstructionCode? = nil,
                                priority: Globals.Priority = .medium,
                                rate: Float = Globals.speechRateNormal){
        
        var message = message
        print("==> message: \(message)")
        
        if (!message.isEmpty && message != "approaching") {
            message = message.replacingOccurrences(of: ". ", with: Globals.utteranceSeparator)
            navigationalInstruction = message.replacingOccurrences(of: Globals.utteranceSeparator, with: ". ")
            var message = message
            var utterances = message.components(separatedBy: Globals.utteranceSeparator)
            print("split utterances: \(utterances)")
            if (utterances.count > 1) {
                message = utterances.removeFirst()
                utterances.forEach({ instructionsQueue.append($0) })
                print("==> message: queue: \(instructionsQueue.joined(separator: ", "))")
            }
            print("<<< message: \(message)")
            self.speechController.textToSpeech(text: message,
                                               postDelay: postDelay,
                                               priority: priority,
                                               rate: rate)
            addLog()
            if (Globals.useWoZ && (instructionCode == nil || instructionCode != lastInstructionCode)) {
                Utils.makeRequest(host: Globals.woz,
                                  path: "update_instruction",
                                  postString: ["instruction": message],
                                  doSync: false)
            }
        }
    }
    
    
    func getClockFaceInstruction() -> String {
        let conversion = Int((curAngle / 30).rounded())
        let clockFace = curAngle > 0 ? conversion : 12 + conversion
        return "The waypoint is \(getTextUnits(curDistanceFloat)) at you \(clockFace) o'clock"
    }
    
    
    func getInstructionCode() -> Globals.InstructionCode {
        var instruction = Globals.InstructionCode.nothing
        print(">>> curAngle: \(curAngle). prevAngle: \(prevAngle). is bigger? \(curAngle > prevAngle)")
        
        // getting away
        if (visitedWaypoints.last!.lastDistUttered != -1
            && curDistanceFloat >= visitedWaypoints.last!.lastDistUttered + Globals.gettingLostDistance.value) {
            instruction = .movingAwayWaypoint
            reorientInstruction = getClockFaceInstruction()
        }
        // walking in the opposite direction
        else if ((curAngle >= Globals.upperBoundAngle || curAngle <= -(Globals.upperBoundAngle)) && curDistanceFloat >= 1.5) {
            instruction = .turnAround
        }
        // turn right
        else if (curAngle >= Globals.midBoundAngle) {
            instruction = .turnRight
        }
        // turn slightly right
        else if (curAngle < Globals.midBoundAngle
                   && curAngle >= Globals.lowerBoundAngle
                   //&& curAngle > prevAngle
                   && Globals.shouldUseSlightRotation) {
            instruction = .turnSlightlyRight
        }
        // turn left
        else if (curAngle <= -(Globals.midBoundAngle)) {
            instruction = .turnLeft
        }
        // turn slightly left
        else if (curAngle > -(Globals.midBoundAngle)
                   && curAngle <= -(Globals.lowerBoundAngle)
                   //&& curAngle < prevAngle
                   && Globals.shouldUseSlightRotation) {
            instruction = .turnSlightlyLeft
        }
        // walk straight ahead
        else if (isNewWaypoint) {
            instruction = .walkStraight
        }
        // approaching
        else if (curDistanceFloat <= Globals.approachingDistance.value) {
            instruction = .approachingWaypoint
            print("### instruction = .approachingWaypoint")
        }
        // keep walking
        else {
            instruction = .walkStraight
        }
        
        /// avoid repeating "approaching.."
        if (lastInstructionCodes.last! == .approachingWaypoint
            && expectedIdentifier == priorWaypoint
            && lastInstructionTime!.timeIntervalSinceNow > Globals.timeToRepeatInstruction) {
            instruction = .nothing
            print("### instruction = .nothing")
        }
        
        /// avoid repeating "turn left/right and walk X distance.... and then: walk X distance "
        if ([.turnLeft, .turnRight, .turnSlightlyLeft, .turnSlightlyRight, .turnAround].contains(lastInstructionCodes.last!)
            && instruction == .walkStraight
            && Int(lastDistanceFloat.rounded(.toNearestOrAwayFromZero)) == Int(curDistanceFloat.rounded(.toNearestOrAwayFromZero))) {
            print(">>> avoid repeating turn. curDistanceFloat: \(Int(curDistanceFloat.rounded(.toNearestOrAwayFromZero)))")
            instruction = .nothing
        }
        
        return instruction
    }
    
    
    func generateTurnInstruction(_ instructionCode: Globals.InstructionCode) -> String {
        let distStr = "walk \(getTextUnits(curDistanceFloat))"
        
        var instruction =
        instructionCode == .turnRight ?  "turn right" : // "make a right turn"
        instructionCode == .turnSlightlyRight ? "turn slightly right" : // "make a 30 degree right turn" : // "make a slight right turn to your 1 o'clock" :
        instructionCode == .turnLeft ?  "turn left" : // "make a left turn" :
        instructionCode == .turnSlightlyLeft ? "turn slightly left" : // "make a 30 degree left turn" : // "make a slight left turn to your 11 o'clock" :
        instructionCode == .turnAround ? "turn to the opposite direction" :
        instructionCode == .approachingWaypoint ? "approaching" :
        instructionCode == .movingAwayWaypoint ? "you are moving away from the waypoint. \(reorientInstruction)" :
        instructionCode == .walkStraight ? distStr : "" // if instructionCode is nothing, then instruction is ""
                
        if ([.turnRight, .turnLeft, .turnSlightlyLeft, .turnSlightlyRight, .turnAround].contains(instructionCode)) {
            instruction += " and \(distStr)"
        }
        
        return instruction
    }
    
    
    func calcOrientationNextWaypoint() -> String {
        /// It calculates the turn when approaching the next waypoint:
        /// e.g., approaching turn right...
        
        var turnInstruction = ""
        let center = anchorController.getPostion(positionInPath: currentWaypointIdx)
        let pointA = Utils.extrapolatePoint(sceneView.pointOfView!.worldPosition, center, 1000)
        let pointB = anchorController.getPostion(positionInPath: currentWaypointIdx+1)
        
        /// if both waypoints are too close to each other, then ignore the angle.
        /// The are probably anchors placed vertically at different altitudes (such as an elevator)
        
        if (center != nil && pointA != nil && pointB != nil) {
            let current = anchorController.path[currentWaypointIdx]
            let next = anchorController.path[currentWaypointIdx+1]
            /// no turn instructions when connecting between elevators
            if (!(current.category == Globals.WaypointCategory.elevator.rawValue
                  && next.category == Globals.WaypointCategory.elevator.rawValue)) {
                let angle = Utils.getAngle(center: center!, pointA: pointA!, pointB: pointB!)
                print(">>> angle: \(angle) between \(anchorController.path[currentWaypointIdx].anchor!) and \(anchorController.path[currentWaypointIdx+1].anchor!)")
                /// this computation is different from getInstructionCode
                let distance = getTextUnits(curDistanceFloat)
                if (angle <= Globals.midBoundAngle && angle >= Globals.lowerBoundAngle) {
                    turnInstruction = "approaching a slight right turn in \(distance)"
                } else if (angle > Globals.midBoundAngle) {
                    turnInstruction = "approaching a right turn in \(distance)"
                } else if (angle <= -(Globals.lowerBoundAngle) && angle >= (Globals.midBoundAngle)) {
                    turnInstruction = "approaching a slight left turn in \(distance)"
                } else if (angle < -(Globals.midBoundAngle)) {
                    turnInstruction = "approaching a left turn in \(distance)"
                }
            }
        }
        return turnInstruction
    }
    
    func getMovingInstruction(instruction: Globals.AnchorProperties, anchorId: String) -> String {
        if let movingInstruction = anchorController.anchorsSession[anchorId]?
            .properties[instruction.rawValue] {
            print("<<< moving instrunction: \(movingInstruction)")
            if (!movingInstruction.isEmpty) {
                return movingInstruction
            }
        }
        return ""
    }
    
    
    func getTextUnits(_ distance: Float) -> String {
        let distance = Utils.convertDistUnits(DistUnit(value: distance, unit: .meters))
        return "\(distance) \(Globals.prefUnit.rawValue)"
    }
    
    
    // MARK: - World Model
    
    func generateWorldModel() {
        if (Globals.useWoZ) {
            if self.lastWMTime!.timeIntervalSinceNow <= Globals.intervalWorldModels {
                let worldInfo = createWorldInfo()
                if !(Utils.equalWorldModel(WM1: worldInfo, WM2: lastWorldModel)) {
                    do {
                        let postString = try Utils.worldInfoToJSONString(worldInfo: worldInfo)
                        Utils.makeRequest(host: Globals.woz,
                                          path: "world_model",
                                          postString: ["world_info": postString,
                                                       "next_anchor": self.expectedIdentifier],
                                          doSync: false)
                        self.lastWorldModel = worldInfo
                    } catch let error {
                        let message = "World model cannot be encoded to json. \(error.localizedDescription)"
                        addErrorLog(TAG + ".error (generateWorldModel): \(message)")
                    }
                }
                self.lastWMTime = NSDate()
            }
        }
    }
    
    func createWorldInfo() -> WorldModel {
        var worldInfo: WorldModel = [:]
        print("createWorldInfo. currentWaypointIdx: \(self.currentWaypointIdx)")
        
        var isThere = false
        var cloudIds:[String] = []
        for anchorID in batches[currentBatch]! {
            guard let anchor = cloud_anchors[anchorID]
            else { return [:] }
            /// we only add to the world model anchors that are ahead in the path,
            /// so prior anchors are discarded for readability on the wozer interface
            cloudIds.append(anchorID)
            if anchorID == self.expectedIdentifier { isThere = true }
            let currentAnchorLoc = anchor.localAnchor.transform
            let (altitude, distance, angle) = Utils.getDistOrientation(sceneView: sceneView, currentAnchorLoc: currentAnchorLoc)
            if angle.isNaN { continue }
            let augmented_anchor = anchorController.anchorsSession[anchorID] //anchorController.augmented_anchors[anchorID]
            let description = augmented_anchor?.properties[Globals.AnchorProperties.description.rawValue] ?? Globals.waypointTag.lowercased()
            let floor = augmented_anchor?.properties["floor"] ?? ""
            let building = augmented_anchor?.properties["hulop_building"] ?? ""
            let orientation = Utils.getOrientation(angle: Int(angle))
            let alias = augmented_anchor?.properties["alias"] ?? ""
            worldInfo[anchorID] = ["orientation": orientation,
                                   "distance": String(Int(distance.rounded(.toNearestOrAwayFromZero))),
                                   "altitude": String(Int(altitude.rounded(.toNearestOrAwayFromZero))),
                                   "description": description,
                                   "floor": floor,
                                   "building": building,
                                   "angle": String(Int(angle)),
                                   "type": "",
                                   "alias": alias]
        }
        if cloud_anchors.count > 0 && !isThere {
            print("createWorldInfo. expectedIdentifier is not in cloud_anchors: \(cloudIds)")
        }
        utterDescription(worldInfo)
        return worldInfo
    }
    
    
    func utterDescription(_ worldModel: WorldModel){
        for (anchorId, props) in worldModel{
            if (!anchorsDescribed.contains(anchorId) && Int(props["distance"]!)! <= 1
                && props[Globals.AnchorProperties.description.rawValue]! != Globals.waypointTag.lowercased()
                && props[Globals.AnchorProperties.description.rawValue]! != ""){
                
                anchorsDescribed.append(anchorId)
                let description = props["alias"]!.starts(with: "NAV_") ? "There's a \(props[Globals.AnchorProperties.description.rawValue]!) \(translateOrientation(props["orientation"]!))" : props[Globals.AnchorProperties.description.rawValue]!
                print("## message (description): \(description)")
                //line below is commented out because it stops the first instruction (e.g., move forward 1 step...)
                //outputMessage(message: description, postDelay: true, rate: Constants.speechRateFast)
            }
        }
    }
    
    
    func translateOrientation(_ orientation: String) -> String{
        if (orientation.contains("right")) {return "on your right"}
        if (orientation.contains("left")) {return "on your left"}
        if (orientation.contains("front")) {return "in front of you"}
        if (orientation.contains("back")) {return "behind you"}
        return ""
    }
    
    func computePosition(){
        for obj in objDetController.detectedObjects.values {
            let rect = obj["rectangle"]! as! CGRect
            let center = CGPoint(x: rect.midX, y: rect.midY)
            guard let objWorldPosition = doRayCast(point: center) else { continue }
            let label = obj["mainLabel"] as! String
            objectPositions[label] = objWorldPosition
            allPositions[label] = PositionData(id: label,
                                               screenPoint: center,
                                               worldPoint: SCNVector3Make(objWorldPosition.pos.columns.3.x, objWorldPosition.pos.columns.3.y, objWorldPosition.pos.columns.3.z),
                                               distance: 0)            
        }
    }
    
    func warnUserAboutSurroundings(_ boundingBoxes: [BoundingBox]) {
        if (startInstruction) {
            for label in warnLabels {
                isObjectApproaching(boundingBoxes: boundingBoxes, label: label)
            }
        }
    }
    
    func isObjectApproaching(boundingBoxes: [BoundingBox], label: String) {
        let categories = boundingBoxes.filter{ $0.object.label == label }
        let time = lastTimeSawObject[label]!        
        if (time.timeIntervalSinceNow <= Globals.timeIntervalSeenObject
            && objectPositions.keys.contains(label)
            && !categories.isEmpty) {
            let (_, distance, angle) = Utils.getDistOrientation(sceneView: sceneView,
                                                                currentAnchorLoc: objectPositions[label]!.pos)
            if (distance <= objectApproachingDistance[label]!.value
                && angle <= Globals.lowerBoundAngle
                && angle >= -(Globals.lowerBoundAngle)) {
                convController.state = .warnUser
                distanceObject[label] = getTextUnits(distance)
                lastTimeSawObject[label] = NSDate()
            }
        }
    }
    
    
    func getOrientationBoundingBox(_ boundingBoxes: [BoundingBox]) -> [String] {
        var orientations = [String]()
        for box in boundingBoxes {
            // we repeat the raycast up to 3 times if doesn't succeed
            for _  in 1...3 {
                if let position = doRayCast(point: CGPoint(x: box.rect.minX, y: box.rect.midY)){
                    let (_, distance, angle) = Utils.getDistOrientation(sceneView: sceneView,
                                                                        currentAnchorLoc: position.pos)
                    let dist = getTextUnits(distance)
                    let desc = ("\(Utils.convertDistUnits(DistUnit(value: distance, unit: .meters))) " +
                                   "\(Globals.prefUnit.rawValue) away " +
                                   "\(Utils.convertOrientation(Utils.getOrientation(angle: Int(angle))))")
                    orientations.append(desc)
                    break
                }
            }
        }
        return orientations
    }
    
    
    func isChairOccupied() {
        let labelPerson = ["person", "shirt", "t-shirt", "clothing", "clothes"]
        let labelChair = ["chair", "sofa", "couch", "seat", "loveseat", "seat"]
        let bbPeople = boundingBoxesAndLabels.filter{ labelPerson.contains($0.object.label) }
        let bbChairs = boundingBoxesAndLabels.filter{ labelChair.contains($0.object.label) }
                
        var chairsEmpty = [BoundingBox]()
        for chair in bbChairs {
            var isOccupied = false
            for person in bbPeople {
                let overlap = Utils.getBoundingBoxesOverlap(bb1: chair.rect, bb2: person.rect)
                if (overlap > 0.2) {
                    isOccupied = true
                    break
                }
            }
            if (!isOccupied) {
                chairsEmpty.append(chair)
            }
        }
        
        convController.slots["emptyChairs"] = getOrientationBoundingBox(chairsEmpty)
        convController.slots["people"] = getOrientationBoundingBox(bbPeople)
        convController.slots["chairs"] = getOrientationBoundingBox(bbChairs)
    }
    
    
    func startRecognizingText(_ text: String="") -> Bool {
        let flagIsFirstTime = shouldDoTextRecognition == false
        shouldDoTextRecognition = true
        textRecognitionController.textToRecognize(text)
        return flagIsFirstTime
    }
    
    func getStableText() -> [String] {
        let stableText = textRecognitionController.getStableText()
        if (!stableText.isEmpty){
            shouldDoTextRecognition = false
        }
        print("+@@ stableText: \(stableText)")
        return stableText
    }
    
    func debugDistAngleAltitude(_ distanceFloat: Float,_ angle: Float, _ altitude: Float) {
        /// debugging angle
        //if (angle >= 0) { print(">>> \(String(repeating: "R", count: Int(angle)))") }
        //else { print(">>> \(String(repeating: "L", count: Int(angle * -1)))") }
        print("==> angle: \(angle) (between camera and \(anchorController.getNameById(expectedIdentifier))")
        print("==> distance: \(distanceFloat)")
        print("==> altitude: \(altitude)")
    }
    
    
    func isInsideElevator(distance: Float, altitude: Float) -> Bool {
        /// distance needs to be computed only in x and z axis.
        /// altitude is computed on y-axis.
        /// The above means that when the user is inside the elevator
        /// their x, z coordinates do not change too much, only the altitude
        
        let altitudeLing = Utils.getAltitude(altitude)
        if (visitedWaypoints.count > 1
            && visitedWaypoints[visitedWaypoints.count - 1].currentAnchor.category == Globals.WaypointCategory.elevator.rawValue
            && visitedWaypoints[visitedWaypoints.count - 2].currentAnchor.category == Globals.WaypointCategory.elevator.rawValue
            && distance <= Globals.approachingDistance.value) {
            if ([.above, .below].contains(altitudeLing)) {
                return true
            }
            /// when reaching the same altitude of the exit elevator
            /// then relocate the anchors
            gettingOutElevator()
        }
        return false
    }
    
    
    func getVerticalTransportInstruction(turnInstruction: String) -> String {
        var floorInstruction = ""
        if let currentWaypoint = visitedWaypoints.last {
            /// instructions to the take the elevator/stairs must be utterated only
            /// when the user is walking straight, not when it is approaching to a turn.
            if (!turnInstruction.starts(with: "approaching") && !currentWaypoint.didUtterElevatorStair) {
                if let nextElevator = enteringElevator() {
                    floorInstruction = "Take the elevator \(nextElevator.properties["direction"]!) to the \(String(nextElevator.floor).ordinal()) floor"
                    print("==> movingCloserInstruction. elevator: \(floorInstruction)")
                }
                if let nextStairs = takingStairs() {
                    floorInstruction = "Go \(nextStairs.properties["direction"]!) the stairs to the \(String(format: "%.1f", nextStairs.floor).ordinal()) "
                    floorInstruction += floorInstruction.contains("landing") ? "" : "floor"
                    print("==> movingCloserInstruction. stairs: \(floorInstruction)")
                }
                if (!floorInstruction.isEmpty) {
                    visitedWaypoints[visitedWaypoints.count-1].didUtterElevatorStair = true
                }
            }
        }
        return floorInstruction
    }
    
    
    func replaceWithVerticalTransport(_ instruction: String) -> String {
        var newInstruction = instruction
        let verticalTranspIns = getVerticalTransportInstruction(turnInstruction: instruction)
        if (!verticalTranspIns.isEmpty) {
            if (instruction.contains(" and ")) {
                let connector = " and "                
                newInstruction = instruction.replaceSubstring(where: connector, replacement: verticalTranspIns)
            } else {
                newInstruction = verticalTranspIns
            }
        }
        return newInstruction
    }
    
    
    func enteringElevator() -> AnchorData? {
        if (visitedWaypoints.count > 1) {
            let current = visitedWaypoints[visitedWaypoints.count - 1]
            let prior = visitedWaypoints[visitedWaypoints.count - 2]
            
            /// making sure that we are entering an elevator and not getting out
            if (current.currentAnchor.category == Globals.WaypointCategory.elevator.rawValue
                && prior.currentAnchor.category != Globals.WaypointCategory.elevator.rawValue) {
                
                /// making sure that the next anchor is an elevator door
                if let next = current.nextAnchor {
                    if (next.category == Globals.WaypointCategory.elevator.rawValue) {
                        next.properties["direction"] = current.currentAnchor.floor < next.floor ? "up" : "down"
                        return next
                    }
                }
            }
        }
        return nil
    }
    
    func takingStairs() -> AnchorData? {
        if (visitedWaypoints.count > 1) {
            let current = visitedWaypoints[visitedWaypoints.count - 1]
            let prior = visitedWaypoints[visitedWaypoints.count - 2]
            
            /// making sure we are finishing walking the stairs
            if (prior.currentAnchor.category == Globals.WaypointCategory.stair.rawValue &&
                current.currentAnchor.category != Globals.WaypointCategory.stair.rawValue) {
                if let next = prior.nextAnchor {
                    next.properties["direction"] = prior.currentAnchor.floor < next.floor ? "up" : "down"
                    return next
                }
            }
        }
        return nil
    }
    
    func gettingOutElevator() -> AnchorData? {
        if (visitedWaypoints.count > 1) {
            let current = visitedWaypoints[visitedWaypoints.count - 1]
            let prior = visitedWaypoints[visitedWaypoints.count - 2]
            
            if (!current.didRelocate) {
                print("*** gettingOutElevator. current.category: \(current.currentAnchor.category)")
                print("*** gettingOutElevator. prior.category: \(prior.currentAnchor.category)")
                /// making sure that we are getting out an elevator
                if (current.currentAnchor.category == Globals.WaypointCategory.elevator.rawValue
                    && prior.currentAnchor.category == Globals.WaypointCategory.elevator.rawValue) {
                    
                    /// making sure that the next anchor is anything but an elevator
                    if let next = current.nextAnchor {
                        print("*** gettingOutElevator. next.category: \(next.category)")
                        if (next.category != Globals.WaypointCategory.elevator.rawValue) {
                            if (Globals.searchMode == .discovery) {
                                visitedWaypoints[visitedWaypoints.count - 1].didRelocate = true
                                print("*** gettingOutElevator. relocating")
                            }
                            relocate(useVoice: true)
                            return next
                        }
                    }
                }
            }
        }
        return nil
    }
    
    func getVisibleAnchorsByName(_ entity: String) -> [PositionData] {
        let anchors = Array(anchorController.anchorsSession.values.map({ $0 }))
        var positions = [PositionData]()
        for anc in anchors {
            guard let pos = located[anc.anchorId] else {continue}
            guard let node = anchorVisuals[anc.anchorId]?.node else {continue}
            
            if let pointOfView = sceneView.pointOfView {
                let isVisible = sceneView.isNode(node, insideFrustumOf: pointOfView)
                if (isVisible && anc.anchor.lowercased().contains(entity)) {
                    let anchorPositionOnScreen = sceneView.projectPoint(pos)
                    let x = CGFloat(anchorPositionOnScreen.x)
                    let y = CGFloat(anchorPositionOnScreen.y)
                    print("^! anchor: \(anc.anchor). x: \(x). y: \(y)")
                    positions.append(PositionData(id: anc.anchor,
                                                  screenPoint: CGPointMake(x, y),
                                                  worldPoint: located[anc.anchorId]!,
                                                  distance: 0))
                }
            }
        }
        return positions
    }

}

