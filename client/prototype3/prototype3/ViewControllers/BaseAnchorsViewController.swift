//
//  BaseAnchorsViewController.swifttt
//  prototype2
//
//  Created by Oscar Romero on 3/29/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import ARKit
import Foundation
import SceneKit
import UIKit
import OrderedCollections
import os
import SwiftTryCatch


let unsavedAnchorId = "placeholder-id" // Special dictionary key used to track an unsaved anchor


class BaseAnchorsViewController: UIViewController, ARSCNViewDelegate,  ASACloudSpatialAnchorSessionDelegate, UITextFieldDelegate {
    
    
    // Set this string to the account ID provided for the Azure Spatial Anchors account resource.
    let spatialAnchorsAccountId = Bundle.main.infoDictionary?["SpatialAnchorsAccountId"] as? String
    
    // Set this string to the account key provided for the Azure Spatial Anchors account resource.
    let spatialAnchorsAccountKey = Bundle.main.infoDictionary?["SpatialAnchorsAccountKey"] as? String
    
    // Set this string to the account domain provided for the Azure Spatial Anchors account resource.
    let spatialAnchorsAccountDomain = Bundle.main.infoDictionary?["SpatialAnchorsAccountDomain"] as? String
    
    var anchorLoc = simd_float4x4()
    var expectedIdentifier : String = ""
    private let TAG = String(describing: BaseAnchorsViewController.self)
    
    
    @IBOutlet var sceneView: ARSCNView!
    
    var mainButton: UIButton!
    var backButton: UIButton!
    var relocateButton: UIButton!
    var settingsButton: UIButton!
    var feedbackControl: UIButton!
    var errorControl: UIButton!
    var topView: UIView! = nil
    var mainVC: MainMenuViewController!
    
    var anchorVisuals = [String : AnchorVisual]()
    var cloudSession: ASACloudSpatialAnchorSession? = nil
    var cloudAnchor: ASACloudSpatialAnchor? = nil
    var sourceAnchor: ASACloudSpatialAnchor? = nil
    var localAnchor: ARAnchor? = nil
    var localAnchorCube: SCNBox? = nil
    var anchorLocations: [String: ASACloudSpatialAnchor] = [:]
    var watcher: ASACloudSpatialAnchorWatcher? = nil
    var anchorController = AnchorController.getInstance()
    var readyToDraw = [String: [String: (start: SCNVector3, end: SCNVector3)]]()
    var orientationLineNode: SCNNode!
    var located = [String: SCNVector3]()
    var anchorsFound = [String: Bool]()
    var currentAnchorId = ""
    var anchorAnnotations = [String: UIView]()
    var cloud_anchors = [String: ASACloudSpatialAnchor]()             // cloud anchors for the current session
    var pathIds: [String] = []
    
    var enoughDataForSaving = false     // whether we have enough data to save an anchor
    var currentlyPlacingAnchor = false  // whether we are currently placing an anchor
    var ignoreMainButtonTaps = false    // whether we should ignore taps to wait for current demo step finishing
    var saveCount = 0                   // the number of anchors we have saved to the cloud
    var step = Globals.InstrumentationStep.prepare         // the next step to perform
    var isFirstAnchor = true
    var sessionStarted = false
    var didRenderNodes = false
    var currentWaypointIdx = -1
    var counterAnchors = 0
    var newAnchorPosX: Float = 0
    var newAnchorPosY: Float = 0
    var newAnchorPosZ: Float = 0    
    let cubeDistance: CGFloat = 0.20 // 20 cm --> 0.05
        
    var elapsedTimeSearch: NSDate? = nil
    var searchStatus: Globals.SearchStatus = .reference
    var prioSearchStatus: Globals.SearchStatus = .waiting
    var startIdxBatch = 0
    var priorIds = [String]()
    var isReset = false
    var shouldRelocate = false
    var logger: CustomLogger?
    var opState: Globals.OperationState = .none
    var priorIdsToSearch = Set<String>()

    
    // MARK: - Template Functions
    func onCloudAnchorCreated() { }
        
    func outputMessage(message: String,
                       preDelay: Bool = false,
                       postDelay: Bool = false,
                       instructionCode: Globals.InstructionCode? = nil,
                       lastInstructionCode: Globals.InstructionCode? = nil,
                       priority: Globals.Priority,
                       rate: Float = Globals.speechRateNormal){
        uiQueue.async {
            self.feedbackControl.setTitle(message, for: .normal)
        }
    }

        
    
    // MARK: - View Management
    
    public func setMainVC(mainVC: MainMenuViewController) {
        self.mainVC = mainVC        
    }
    
    @objc func mainButtonTap(sender: UIButton) { assertionFailure("Must be implemented in subclass") }
    
    
    @objc func backButtonTap(sender: UIButton) {
        AppDelegate.appState = "stopped"        
        releaseResources()
        moveToMainMenu()
    }
    
    @objc func relocateButtonTap(sender: UIButton) {
        relocate()
    }
    
    @objc func settingsButtonTap(sender: UIButton) {
        let expViewController = GlobalSettingsViewController()
        self.present(expViewController, animated: true, completion: nil)
    }
    
    func releaseResources() {
        stopSession()
        anchorController.reset()
        isReset = true
    }
    
    func moveToMainMenu() {
        self.dismiss(animated: false, completion: {
            self.mainVC.prepareToPresent()
        })
    }
    
    override var prefersStatusBarHidden: Bool {
        return true
    }
    
    func setSceneView(){
        sceneView.delegate = self              // Set the view's delegate
        sceneView.showsStatistics = false      // Show statistics such as fps and timing information
        sceneView.scene = SCNScene()           // Create a new scene and set it on the view
        topView = topView == nil ? sceneView : topView
    }
    
    override func viewDidLoad() {
        logger = CustomLogger.getInstance(self)
        anchorController.controller = self
        AppDelegate.appState = "running"
        super.viewDidLoad()
        setSceneView()
        
        // Main button
        mainButton = addButton()
        mainButton.addTarget(self, action:#selector(mainButtonTap), for: .touchDown)
        
        // Control to go back to the menu screen
        backButton = addButton()
        backButton.addTarget(self, action:#selector(backButtonTap), for: .touchDown)
        backButton.setTitle("Back", for: .normal)
        
        // relocate misplaced anchors
        relocateButton = addButton()
        relocateButton.addTarget(self, action:#selector(relocateButtonTap), for: .touchDown)
        relocateButton.setTitle("Relocate", for: .normal)
        
        // relocate misplaced anchors
        settingsButton = addButton()
        settingsButton.addTarget(self, action:#selector(settingsButtonTap), for: .touchDown)
        settingsButton.setTitle("Settings", for: .normal)
        
        // Control to indicate when we can create an anchor
        feedbackControl = addButton()
        feedbackControl.backgroundColor = .clear
        feedbackControl.setTitleColor(.yellow, for: .normal)
        feedbackControl.contentHorizontalAlignment = .left
        feedbackControl.isHidden = true
        
        // Control to show errors and verbose text
        errorControl = addButton()
        errorControl.isHidden = true
        layoutButtons()
        
        if (spatialAnchorsAccountId == "Set me" || spatialAnchorsAccountKey == "Set me" || spatialAnchorsAccountDomain == "Set me") {
            mainButton.isHidden = true
            let message = "Set spatialAnchorsAccountId, spatialAnchorsAccountKey and spatialAnchorsAccountDomain in BaseViewController.swift"
            addErrorLog(message)
        }
        else {
            mainButtonTap(sender: mainButton)
        }
        
        for id in self.anchorController.getAnchorIds() {
            self.anchorsFound[id] = false
        }
        
        do {
            try WiFiConnection.getInstance(controller: self)
        } catch let error {
            addErrorLog(TAG + ".error (viewDidLoad): Mic is not working. \(error.localizedDescription)")
        }                
    }
        
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutButtons()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        // Create a session configuration
        let configuration = ARWorldTrackingConfiguration()

        
        //configuration.worldAlignment = ARConfiguration.WorldAlignment.gravityAndHeading
        /// enable above for debugging purposes
        //sceneView.debugOptions = [ARSCNDebugOptions.showFeaturePoints, ARSCNDebugOptions.showWorldOrigin]
        // sceneView.showsStatistics = true
        //sceneView.debugOptions = [ARSCNDebugOptions.showFeaturePoints]
        //sceneView.debugOptions = .showFeaturePoints
        // Run the view's session
                
        sceneView.session.run(configuration)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // Pause the view's session
        /// from ARWorldTrackingConfiguration: Tracking can no longer be resumed once the session is paused.
        sceneView.session.pause()
    }
    
    
    // MARK: - ARKit Delegates
    
    
    func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
        /// this function is called by either the system (automatically)
        /// or explicitly by processAnchorLocated
        
        let idString = anchor.identifier.uuidString
        guard let _ = node.geometry else {
            if let node = createNode(anchor: anchor, node: node) {
                //print("DEBUG renderer. create node (didUpdate) for: \(anchor.identifier)")
            }
            return
        }
    }
    
    
    // Override to create and configure nodes for anchors added to the view's session.
    func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
        /// this function is called automatically by the system when a new anchor is created
        /// or located.
        let node = SCNNode()
        if let node = createNode(anchor: anchor, node: node) {
            return node
        }
        return node
    }
    
    
    func createNode(anchor: ARAnchor, node: SCNNode) -> SCNNode? {
        for visual in anchorVisuals.values {
            if (visual.localAnchor == anchor) {
                let cube = renderCube(visual)
                node.geometry = cube
                visual.node = node //SCNNode(geometry: cube)
                //print("TRACE renderer. anchor: \(visual.identifier). coordinate: \(visual.node!.worldPosition)")
                //print("TRACE found: \(visual.identifier)")
                didRenderNodes = true
                return visual.node
            }
        }
        return nil
    }
    
    func renderCube(_ visual: AnchorVisual) -> SCNBox {
        let cube = SCNBox(width: cubeDistance, height: cubeDistance, length: cubeDistance, chamferRadius: 0.05)
        cube.firstMaterial?.diffuse.contents = (visual.identifier != unsavedAnchorId) ? Globals.foundColor : Globals.readyColor
        localAnchorCube = cube
        return cube
    }
    
    
    func renderNavPath(){
        var toRemove = [(start: String, end: String)]()
        for anchorStart in readyToDraw.keys {
            for (anchorEnd, (start, end)) in readyToDraw[anchorStart]! {
                let node = drawLineBetweenAnchors(anchorStart: start, anchorEnd: end, line: nil)
                anchorController.addLineNode(anchorIdFrom: anchorStart, anchorIdTo: anchorEnd, node: node)
                toRemove.append((start: anchorStart, end: anchorEnd))
                //print("___ \(anchorController.getNameById(anchorStart)) => \(anchorController.getNameById(anchorEnd))")
            }
        }
        for (start, end) in toRemove {
            readyToDraw[start]!.removeValue(forKey: end)
        }
    }
    
    func addToReadyToDraw(startId: String, endId: String) {
        if (!readyToDraw.keys.contains(startId)) {
            readyToDraw[startId] = [String: (start: SCNVector3, end:SCNVector3)]()
        }
        readyToDraw[startId]![endId] = (start: located[startId]!, end: located[endId]!)
    }
    
    func addLinksToReadyToDraw(_ anchor: ASACloudSpatialAnchor){
        for anchorEnd in anchorController.getLinks(anchorId: anchor.identifier!) {
            if (located.keys.contains(anchorEnd)) {
                addToReadyToDraw(startId: anchor.identifier!, endId: anchorEnd)
            }
        }
    }
    
    
    func session(_ session: ARSession, didFailWithError error: Error) {
        // Present an error message to the user
        addErrorLog(TAG + ".error (session): \(error.localizedDescription)")
    }
    
    func sessionWasInterrupted(_ session: ARSession) {
        // Inform the user that the session has been interrupted, for example, by presenting an overlay
    }
    
    func sessionInterruptionEnded(_ session: ARSession) {
        // Reset tracking and/or remove existing anchors if consistent tracking is required
        if let cloudSession = cloudSession {
            cloudSession.reset()
        }
    }
        
    
    // MARK: - SceneKit Delegates
    
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        // per-frame scenekit logic
        // modifications don't go through transaction model
        if let cloudSession = cloudSession {
            cloudSession.processFrame(sceneView.session.currentFrame)
            
            if (currentlyPlacingAnchor && enoughDataForSaving && localAnchor != nil) {
                createCloudAnchor()
            }
        }
        addTextToAnchors(renderer)
    }
    
    
    func removeAnchorAnnotations() {
        for anchorAnnotation in anchorAnnotations.values {
            anchorAnnotation.removeFromSuperview()
        }
        anchorAnnotations.removeAll()
    }
    
    
    func addTextToAnchors(_ renderer: SCNSceneRenderer) {
        uiQueue.async { [self] in
            removeAnchorAnnotations()
            for visual in anchorVisuals.values {
                if (visual.identifier != unsavedAnchorId && visual.node != nil){
                    if let pointOfView = sceneView.pointOfView {
                        if (sceneView.isNode(visual.node!, insideFrustumOf: pointOfView)) {
                            let loc = visual.localAnchor!.transform
                            let anchorWorldPosition : SCNVector3 = SCNVector3Make(loc.columns.3.x, loc.columns.3.y, loc.columns.3.z)
                            let anchorPositionOnScreen = renderer.projectPoint(anchorWorldPosition)
                            let x = anchorPositionOnScreen.x
                            let y = anchorPositionOnScreen.y
                            
                            var translation = matrix_identity_float4x4
                            translation.columns.3.x = Float(cubeDistance/2)
                            let tX = simd_mul(loc, translation)
                            let vX = SCNVector3Make(tX.columns.3.x, tX.columns.3.y, tX.columns.3.z)
                            let distanceToEdge = renderer.projectPoint(vX).x - x
                            let height = Int(distanceToEdge)
                            let width = Int(distanceToEdge*2)
                            
                            let annotation = UILabel(frame: CGRect(x: Int(x-distanceToEdge), y: Int(y-distanceToEdge), width: width, height: height))
                            annotation.text = anchorController.getNameById(visual.identifier)
                            annotation.textColor = .white
                            annotation.textAlignment = .center
                            
                            if (annotation.text!.count > 15) {
                                annotation.numberOfLines = 3
                                annotation.frame = CGRect(x: annotation.frame.minX, y: annotation.frame.minY, width: annotation.frame.width, height: annotation.frame.height*2)
                            } else {
                                annotation.adjustsFontForContentSizeCategory = true
                                annotation.adjustsFontSizeToFitWidth = true
                                annotation.minimumScaleFactor = 0.01
                            }
                                                                                   
                            sceneView.addSubview(annotation)
                            anchorAnnotations[visual.identifier] = annotation
                        }
                    }
                }
            }
        }
    }
    
    
    // MARK: - Spatial Anchors
    
    func startSession() {
        /// It starts the AR sessions with anchors
        if (!sessionStarted) {
            sessionStarted = true
            cloudSession = ASACloudSpatialAnchorSession()
            cloudSession!.session = sceneView.session
            cloudSession!.logLevel = .error //.information
            cloudSession!.delegate = self
            cloudSession!.configuration.accountId = spatialAnchorsAccountId
            cloudSession!.configuration.accountKey = spatialAnchorsAccountKey
            cloudSession!.configuration.accountDomain = spatialAnchorsAccountDomain
            cloudSession!.start()
            feedbackControl.isHidden = false
            errorControl.isHidden = true
            enoughDataForSaving = false
            print("@@@ session started")
            
            if (Globals.shouldRunDiagnostics) {
                cloudSession!.diagnostics.imagesEnabled = false //true
                cloudSession!.diagnostics.logLevel = .warning
                cloudSession!.diagnostics.maxDiskSizeInMB = 100000
                cloudSession!.diagnostics.logDirectory = Utils.createFolder("SpatialAnchors", self, includeTimestamp: true).path
            }
        }
    }
    
    func stopSession() {
        /// It stops the AR session and removes anchors from scene
        
        if let cloudSession = cloudSession {
            cloudSession.stop()
            cloudSession.dispose()
        }
        
        cloudAnchor = nil
        localAnchor = nil
        cloudSession = nil
        
        for visual in anchorVisuals.values {
            if (visual.node != nil) {
                //print("___ [stop session] removing a visual node from \(anchorController.getNameById(visual.identifier))")
                visual.node!.removeFromParentNode()
            }
        }
        
        anchorVisuals.removeAll()
        sessionStarted = false
    }
    
    func resetSession(keepIds: [String]) -> [String] {
        /// This function is called when relocating anchors
        
        if let cloudSession = cloudSession {
            SwiftTryCatch.try({
                cloudSession.stop()
                cloudSession.reset()
             }, catch: { (error) in
                 print("This is the error: \(error!.description)")
             }, finally: {
                 // close resources
            })
        }
        cloudAnchor = nil
        localAnchor = nil
        var tempAV = [AnchorVisual]()
        for visual in anchorVisuals.values {
            if (!keepIds.contains(visual.identifier)){
                visual.node!.removeFromParentNode()
            }else{
                tempAV.append(visual)
            }
        }
        anchorVisuals.removeAll()
        if (!tempAV.isEmpty) {
            tempAV.forEach{ anchorVisuals[$0.identifier] = $0 }
        }
        var tempSA = [ASACloudSpatialAnchor]()
        keepIds.forEach{ if (anchorLocations.keys.contains($0)) { tempSA.append(anchorLocations[$0]!) } }
        anchorLocations.removeAll()
        if (!tempSA.isEmpty ) {
            tempSA.forEach{ anchorLocations[$0.identifier] = $0 }
        }
        let anchorsTokeep = Array(anchorVisuals.map({ $0.key }))
        anchorController.anchorsSession.keys.forEach {
            if (!anchorsTokeep.contains($0)) {
                anchorController.deleteLinkNodes(anchor: self.anchorController.anchorsSession[$0]!)
            }
        }
        anchorsFound.keys.forEach { anchorsFound[$0] = anchorsTokeep.contains($0) }
        readyToDraw = [String: [String: (start: SCNVector3, end: SCNVector3)]]()
        var tempLocated = [String: SCNVector3]()
        anchorsTokeep.forEach{ tempLocated[$0] = located[$0] }
        located = tempLocated
        cloudSession!.start()
        return anchorsTokeep
    }
    
    public func doRayCast(point: CGPoint, placeAnchorInFront: Bool=false, tries: Int=0) -> ObjectPosition? {
        /// This function casts a ray that hits a plane and returns a 3D pose in the real world. This pose
        /// can be further used to place an anchor or to find out the position of an object.
        
        var objPos = ObjectPosition(pos: simd_float4x4(), isRayCasted: false)
        var found = false
        var placeAnchorInFront = placeAnchorInFront
        
        if (!placeAnchorInFront) {
            let raycastQuery: ARRaycastQuery? = sceneView.raycastQuery(
                from: point,
                allowing: .estimatedPlane,
                alignment: .any)
            
            let hitResultsFeaturePoints: [ARRaycastResult] = sceneView.session.raycast(raycastQuery!)
            if let hit = hitResultsFeaturePoints.first {
                // If we have a feature point create the local anchor there
                objPos.pos = hit.worldTransform
                objPos.isRayCasted = true
                found = true
            }
            else {
                if (tries >= 3) {
                    // Otherwise create the local anchor using the camera's current position
                    placeAnchorInFront = true
                } else {
                    return doRayCast(point: point, placeAnchorInFront: placeAnchorInFront, tries: tries+1)
                }
            }
        }
        
        /// since placeAnchorInFront can be set with another value, we need to revalidate it
        if (placeAnchorInFront) {
            if let loc = placeAnchorInFrontOfCamera() {
                objPos.pos = loc
                found = true
            }
        }
        
        self.anchorLoc = objPos.pos
        if found == false{
            GUIHelper.showAlert(message: "Raycast didn't return any result. Try again", controller: self)
        }
        return objPos
    }
    
    func placeAnchorInFrontOfCamera() -> simd_float4x4? {
        /// It place an anchor 20 cm in front of the camera
        if let currentFrame = sceneView.session.currentFrame{
            var translation = matrix_identity_float4x4
            translation.columns.3.z = -0.2
            let transform = simd_mul(currentFrame.camera.transform, translation)
            return transform
        }
        return nil
    }
    
    public func runAnchorSearchLoop(){
        /// This loop continually looks for missing/pending anchors.
    
        if (isReset) {
            return
        }
        let errorMessage = "I cannot properly render the anchors" //. Start the session again!
        
        anchorsQueue.asyncAfter(deadline: .now() + Globals.delaySearchAnchors, execute: { [self] in
            do {
                let isDisconnected = try WiFiConnection.getInstance(controller: self)!.isDisconnected()
                if (AppDelegate.appState == "running"
                    && searchStatus != .waiting
                    && !isDisconnected) {
                    
                    if (!anchorsFound.isEmpty) {
                        let found = anchorsFound.keys.filter { anchorsFound[$0]!}
                        let notFoundYet = anchorsFound.keys.filter { !anchorsFound[$0]!}
                        
                        if (notFoundYet.isEmpty && searchStatus != .relocate) {
                            /// we have found all the necessary anchors
                            if (!didRenderNodes) {
                                outputMessage(message: errorMessage, priority: .high)
                            }
                            print("TRACE all anchors have been found!")
                            searchStatus = .waiting
                        }
                        
                        /// make sure to set the search mode based on
                        /// the strategy you want the system uses to find anchors
                        switch Globals.searchMode {
                        case .discovery:
                            discoveryBasedSearch(found, notFoundYet)
                        case .nearby:
                            nearbyBasedSearch(found, notFoundYet)
                        case .batch:
                            batchBasedSearch(found, notFoundYet)
                        }
                    }                    
                }
                else if (isDisconnected) {
                    print("@@@@ Disconnected")
                    addErrorLog(TAG + ".error (runAnchorSearchLoop): WiFi is disconnected")
                }
            } catch let error {
                addErrorLog(TAG + ".error (runAnchorSearchLoop): \(error.localizedDescription)")
            }
                                    
            runAnchorSearchLoop()
        })
    }
    
    
    func discoveryBasedSearch(_ found: [String], _ notFoundYet: [String]) {
        /// This search strategy works as a minecraft-like environment: as the user
        /// walks the system searches and discovers the closest anchors around.
        /// It uses a maximum distance (radius) to discover those anchors
        
        var idsToSearch = [String]()
        var numAnchors = Globals.maxNumAnchors
        
        switch searchStatus {
        case .reference:
            /// first, it searches for all the anchors that are set as references (isRef == true) and then
            /// all their links (recursively)
            idsToSearch = anchorController.extractReferences(includeLinks: false)
            elapsedTimeSearch = NSDate()
            //print("TRACE .reference. idsToSearch: \(idsToSearch)")
            searchStatus = .batches
            break
            
        case .batches:
            /// if no reference anchors (isRef == true) were found in the prior step (.reference)
            /// then it searches for batches of anchors until it finds a reference anchor
            let references = found.filter({ anchorController.anchorsSession[$0]!.isRef })
            
            /// if no reference anchors, search for the next batch
            if (references.isEmpty) {
                /// if it hasn't passed enough time to find anchor, just keep searching/waiting
                if (elapsedTimeSearch!.timeIntervalSinceNow > Globals.timeSearching) {
                    break
                }
                /// check if there's another batch of reference anchors to search for
                idsToSearch = anchorController.extractReferences(includeLinks: false)
                if (startIdxBatch >= idsToSearch.count) {
                    outputMessage(message: "I cannot find any waypoint. Keep moving the phone around",
                                  priority: .high)
                    startIdxBatch = 0
                }
                let start = startIdxBatch
                let end = min(start + numAnchors, idsToSearch.count)
                startIdxBatch = end
                idsToSearch = Array(idsToSearch[start...end-1])
                elapsedTimeSearch = NSDate()
                //print("TRACE .batches. start: \(start). end: \(end). idsToSearch: \(idsToSearch)")
            }
            else {
                self.searchStatus = .discovery
            }
        break
            
        case .discovery:
            /// it searches for all the nearby anchors up to certain distance
            guard let (closestCamera, closestByRadius) = self.searchAnchorsWithinRadius() else {
                //outputMessage(message: errorMessage, priority: .high)
                break
            }
            
            /// 1. search for all the anchors linked to the closest one and to expectedIdentifier
            var closest = [closestCamera[0]]
            if let expected = anchorController.anchorsSession[expectedIdentifier] {
                if (closest[0].anchorId != expected.anchorId) { closest.append(expected) }
            }
            numAnchors = Globals.numAnchorsToDiscover
            //print("TRACE .discovery. closestCamera: \(closest)")
            for closestAnchor in closest {
                if (notFoundYet.contains(closestAnchor.anchorId)) {
                    idsToSearch.append(closestAnchor.anchorId)
                }
                
                for link in anchorController.extractLinks(anchor: closestAnchor).1 {
                    if (notFoundYet.contains(link) && idsToSearch.count < numAnchors) {
                        idsToSearch.append(link)
                    }
                }
            }
            
            /// 2. search for anchors within a radius
            closestByRadius.forEach {
                if (notFoundYet.contains($0.anchorId) &&
                    !idsToSearch.contains($0.anchorId) &&
                    idsToSearch.count < numAnchors) {
                    //print("TRACE .discovery. closest using radius: \($0.anchor!)")
                    idsToSearch.append($0.anchorId)
                }                
            }
            
            //print("TRACE .discovery. idsToSearch: \(idsToSearch). notFoundYet: \(notFoundYet)")
            break
            
        case .relocate:            
            idsToSearch = doRelocate(found: found, newSearchStatus: .discovery)
            break
            
        case .waiting:
            break
        }
        
        if (!idsToSearch.isEmpty) {
            //print("@@@@. Searching ids: \(idsToSearch)")
            lookForAnchors(ids: idsToSearch, status: searchStatus)
        }
    }
    
    
    func batchBasedSearch(_ found: [String], _ notFoundYet: [String]) {
        /// This search strategy locates a pre-defined set/batch of anchors
        /// linked to the closest waypoint. There is no a minimum distance, so
        /// anchors can be far away from each other.
        var idsToSearch = [String]()
        var flagShouldRelocate = false
        
        switch searchStatus {
        case .reference:
            idsToSearch = anchorController.extractReferences(includeLinks: false)
            prioSearchStatus = searchStatus
            searchStatus = .batches
            break
            
        case .batches:
            if (currentWaypointIdx >= 0 && currentWaypointIdx < pathIds.count - 1) {
                if let currentAnchor = anchorController.anchorsSession[pathIds[currentWaypointIdx]] {
                    /// only search for the next batch when it's close enough to the
                    /// current waypoint (currentAnchorId)
                    if let pos = located[currentAnchor.anchorId] {
                        let distance = Utils.getDistance(location: pos, sceneView: sceneView, dimensions: 2)
                        if (distance <= Globals.approachingDistance.value) {
                            if let nextAnchor = anchorController.anchorsSession[pathIds[currentWaypointIdx + 1]] {
                                let batchNum = nextAnchor.batch
                                let sameBatchSet = Set(anchorController.anchorsSession.values.filter({ $0.batch == batchNum }).map({ $0.anchorId }))
                                let diff = sameBatchSet.subtracting(Set(found))
                                if (!diff.isSubset(of: priorIdsToSearch)) {
                                    priorIdsToSearch = diff as! Set<String>
                                    idsToSearch = Array(diff) as! [String]
                                }
                            } else {
                                print("@@@@@ pathIds[currentWaypointIdx + 1] \(pathIds[currentWaypointIdx + 1]) not in anchorsSession")
                            }
                        } else if (distance <= Globals.destinationDistance.value && currentAnchor.shouldRelocate) {
                            flagShouldRelocate = true
                        }
                    } else{
                        print("@@@@@ currentAnchor.anchorId \(currentAnchor.anchorId) not in located: \(located.keys)")
                    }
                } else {
                    print("@@@@@ pathIds[currentWaypointIdx] \(pathIds[currentWaypointIdx]) not in anchorsSession")
                }
            }
            break
        
        case .relocate:
            idsToSearch = doRelocate(found: found, newSearchStatus: .batches)
            break
            
        default:
            break
        }
        
        if (!idsToSearch.isEmpty) {
            print("@@@@. Searching ids: \(idsToSearch)")
            let isSearchTiggered = lookForAnchors(ids: idsToSearch, status: searchStatus)
            if (isSearchTiggered && flagShouldRelocate) {
                shouldRelocate = true
            }
        }
    }
    
    
    func nearbyBasedSearch(_ found: [String], _ notFoundYet: [String]) {
        /// This search strategy searches an X number of anchors located nearby.
        switch searchStatus {
        case .reference:
            /// first, it searches for all the anchors that are set as references (isRef == true) and then
            /// all their links (recursively)
            let idsToSearch = anchorController.extractReferences(includeLinks: false)
            elapsedTimeSearch = NSDate()
            //print("TRACE .reference. idsToSearch: \(idsToSearch)")
            prioSearchStatus = searchStatus
            searchStatus = .discovery
            lookForAnchors(ids: idsToSearch, status: searchStatus)
            break
            
        case .batches:
            // do nothing
            searchStatus = .discovery
            break
            
        case .discovery:
            if ([.reference, .relocate].contains(prioSearchStatus)
                || elapsedTimeSearch!.timeIntervalSinceNow <= Globals.timeSearching) {
             
                /// we need that at least one anchor has been previously found (found is not empty)
                /// to use it as a reference to find onther anchors nearby. Also, we need some anchors
                /// to look for (notFoundYet is not empty).
                if (!notFoundYet.isEmpty && !found.isEmpty){
                    lookForNearbyAnchors(anchorId: found[0])
                    elapsedTimeSearch = NSDate()
                    prioSearchStatus = searchStatus
                }
            }
            break
        
        case .relocate:
            let idsToSearch = doRelocate(found: found, newSearchStatus: .discovery)
            lookForAnchors(ids: idsToSearch, status: searchStatus)
            elapsedTimeSearch = NSDate()
            break
            
        case .waiting:
            break
        }
    }

    
    func doRelocate(found: [String], newSearchStatus: Globals.SearchStatus) -> [String] {
        /// Call this function when anchors are mislocated (e.g., after entering an elevator, after walking 30 meters, etc.)
        
        var idsToSearch = [String]()
        if (!expectedIdentifier.isEmpty) {
            idsToSearch.append(expectedIdentifier)
        }
        idsToSearch += found
        resetSession(keepIds: [String]())
        prioSearchStatus = searchStatus
        searchStatus = newSearchStatus
        priorIds.removeAll()
        return idsToSearch
    }
    
    
    func createLocalAnchor(anchorLocation: simd_float4x4) {
        if (localAnchor == nil) {
            localAnchor = ARAnchor(transform: anchorLocation)
            sceneView.session.add(anchor: localAnchor!)
            
            // Put the local anchor in the anchorVisuals dictionary with a special key
            let visual = AnchorVisual()
            visual.identifier = unsavedAnchorId
            visual.localAnchor = localAnchor
            anchorVisuals[visual.identifier] = visual
            
            mainButton.setTitle("Create Cloud Anchor (once at 100%)", for: .normal)
        }
    }
    
    
    func createCloudAnchor() {
        /// It creates and stores an anchor in the Azure cloud for 1 year
        let secondsInAYear = 60 * 60 * 24 * 30 * 12
        let oneYearFromNow = Date(timeIntervalSinceNow: TimeInterval(secondsInAYear))
        currentlyPlacingAnchor = false
        cloudAnchor = ASACloudSpatialAnchor()
        cloudAnchor!.localAnchor = localAnchor!
        cloudAnchor!.expiration = oneYearFromNow
        confirmAndLabelAnchor()
    }
    
    
    func confirmAndLabelAnchor(){
        
        /// use an alert controller to ask if the created anchor is desirable
        uiQueue.async{
            let anchorPutAlert = UIAlertController(title: "Confirm this anchor", message: "(the anchor will be stored in the cloud)", preferredStyle: .alert)
            
            /// if anchor creation is confirmed:
            let putConfirmButton = UIAlertAction(title: "Confirm", style: .default, handler: { (action) -> Void in
                self.cloudSession!.createAnchor(self.cloudAnchor, withCompletionHandler: { [self] (error: Error?) in
                    if let error = error {
                        addErrorLog(TAG + ".error (confirmAndLabelAnchor): \(error.localizedDescription)")
                        localAnchorCube?.firstMaterial?.diffuse.contents = Globals.invisibleColor //Globals.failedColor
                    }
                    else {
                        let anchorId = addToAnchorVisuals()
                        var isRootAnchor = false
                        if anchorController.rootAnchor == Globals.newSession {
                            anchorController.rootAnchor = anchorId!
                            isRootAnchor = true
                        }
                        currentAnchorId = anchorId!
                        let anchorInfoPopUp = AnchorInfoViewController(baseController: self, anchorId: anchorId!, anchorData: nil)
                        present(anchorInfoPopUp, animated: true, completion: nil)
                    }
                })
            })
            
            /// if anchor creation is discarded
            let putDiscardButton = UIAlertAction(title: "Cancel", style: .cancel) { (action) -> Void in
                self.discardAddingAnchor()
            }
            anchorPutAlert.addAction(putConfirmButton)
            anchorPutAlert.addAction(putDiscardButton)
            self.present(anchorPutAlert, animated: true, completion: nil)
        }
    }
    
    
    func discardAddingAnchor(anchorId: String = unsavedAnchorId) {
        self.anchorVisuals[anchorId]?.node?.geometry?.firstMaterial?.diffuse.contents = Globals.discardColor
        self.anchorVisuals.removeValue(forKey: anchorId)
        self.localAnchor = nil
        self.onCloudAnchorCreated()
    }
    
    func addToAnchorVisuals() -> String? {
        self.saveCount += 1
        self.localAnchorCube?.firstMaterial?.diffuse.contents = Globals.savedColor
        let anchorId = self.cloudAnchor!.identifier
        let visual = self.anchorVisuals[unsavedAnchorId]
        visual?.cloudAnchor = self.cloudAnchor
        visual?.identifier = self.cloudAnchor!.identifier
        let worldPosition = visual!.node!.worldPosition
        self.anchorVisuals[visual!.identifier] = visual
        self.anchorVisuals.removeValue(forKey: unsavedAnchorId)
        self.anchorController.addAnchorPosition(anchorId: visual!.identifier, vector3: worldPosition)        
        self.cloud_anchors[visual!.identifier] = visual!.cloudAnchor!
        self.newAnchorPosX = worldPosition.x
        self.newAnchorPosY = worldPosition.y
        self.newAnchorPosZ = worldPosition.z
        return anchorId
    }
    
    func onAnchorDataCreated() {        
        self.localAnchor = nil
        self.onCloudAnchorCreated()
    }
        
    
    func lookForAnchors(ids: [String], status: Globals.SearchStatus) -> Bool {
        /// it returns true if the search has been triggered
        if (Set(ids) == Set(priorIds) || ids.isEmpty) {
            return false
        }
        do {
            try stopWatcher()
        } catch let error {
            addErrorLog(TAG + "error (lookForAnchors): Error when stopping watcher. " + error.localizedDescription)
            return false
        }
        priorIds = ids
        let numAnchors = status == .discovery ? Globals.numAnchorsToDiscover : Globals.maxNumAnchors
        let ids = Array(ids[0...min(ids.count-1, numAnchors-1)])
        let criteria = ASAAnchorLocateCriteria()!
        criteria.identifiers = ids
        criteria.strategy = .anyStrategy
        //status == .discovery ? ASALocateStrategy.anyStrategy : ASALocateStrategy.visualInformation
        criteria.bypassCache = true
        watcher = cloudSession!.createWatcher(criteria)
        print("*** lookForAnchors. idsToSearch: \(Array(ids.map({ self.anchorController.getNameById($0)})))")
        return true
    }
    
    
    func lookForNearbyAnchors(anchorId: String) {
        do {
            try stopWatcher()
        } catch let error {
            addErrorLog(TAG + "error (lookForAnchors): Error when stopping watcher. " + error.localizedDescription)
            return
        }
        let criteria = ASAAnchorLocateCriteria()!
        let nearCriteria = ASANearAnchorCriteria()!
        nearCriteria.distanceInMeters = 500
        nearCriteria.maxResultCount = 500
        if let source = anchorVisuals[anchorId] {
            nearCriteria.sourceAnchor = source.cloudAnchor
            criteria.strategy = ASALocateStrategy.anyStrategy
            criteria.nearAnchor = nearCriteria
            criteria.bypassCache = true
            watcher = cloudSession!.createWatcher(criteria)
        }
    }
    
    func stopWatcher() throws {
        if (cloudSession!.getActiveWatchers().count > 0) {
            if let watcher = watcher {
                watcher.stop()
            }
            watcher = nil
        }
    }
        
    
    func deleteFoundAnchors() {
        if (anchorVisuals.count == 0) {
            mainButton.setTitle("Anchor not found yet", for: .normal)
            return
        }
        
        mainButton.setTitle("Deleting found Anchor(s) ...", for: .normal)
        
        for visual in anchorVisuals.values {
            if visual.cloudAnchor != nil {
                deleteAnchor(visual: visual)
            }
        }
    }
    
    func deleteTemporaryAnchor(anchorId: String){
        if (anchorVisuals.keys.contains(anchorId)) {
            deleteAnchor(visual: anchorVisuals[anchorId]!, showAlert: false, delFromSession: false)
        }
    }
    
    func deleteAnchor(visual: AnchorVisual, showAlert: Bool=true, delFromSession: Bool=true) {
        if (showAlert) {
            uiQueue.async{
                let deleteAlert = UIAlertController(title: "Delete Anchor \"\(self.anchorController.getNameById(visual.identifier))\"?",
                                                    message: "Deleting this anchor will also delete its data from the cloud",
                                                    preferredStyle: .alert)
                
                let confirmButton = UIAlertAction(title: "Delete", style: .default, handler: { (action) -> Void in
                    self.deleteAnchorFromCloud(visual, delFromSession: delFromSession)
                })
                
                /// if anchor deletion is discarded
                let discardButton = UIAlertAction(title: "Cancel", style: .cancel) { (action) -> Void in
                    // do nothing
                }
                deleteAlert.addAction(discardButton)
                deleteAlert.addAction(confirmButton)
                self.present(deleteAlert, animated: true, completion: nil)
            }
        } else {
            deleteAnchorFromCloud(visual, delFromSession: delFromSession)
        }
    }
    
    func deleteAnchorFromCloud(_ visual: AnchorVisual, delFromSession: Bool=true) {
        /// It removes the anchor from Azure Cloud and from anchorVisulas
        networkQueue.async { [self] in
            let visualCloudAnchor = visual.cloudAnchor!
            cloudSession?.delete(visualCloudAnchor, withCompletionHandler: { (error: Error?) in
                self.ignoreMainButtonTaps = false
                self.saveCount -= 1
                
                if let error = error {
                    visual.node?.geometry?.firstMaterial?.diffuse.contents = Globals.failedColor
                    addErrorLog(TAG + ".error (deleteAnchorFromCloud): \(error.localizedDescription)")
                }
                else {
                    visual.node?.geometry?.firstMaterial?.diffuse.contents = Globals.invisibleColor
                    self.anchorVisuals.removeValue(forKey: visual.identifier)
                    self.cloud_anchors.removeValue(forKey: visual.identifier)
                    if (delFromSession){
                        self.anchorController.removeAnchorData(visual.identifier, anchorVisuals)
                    }
                }
            })
        }
    }
    
    func editAnchor(visual: AnchorVisual){
        uiQueue.async {
            let anchorInfoPopUp = AnchorInfoViewController(baseController: self, anchorId: visual.identifier, anchorData: self.anchorController.anchorsSession[visual.identifier])
            self.present(anchorInfoPopUp, animated: true, completion: nil)
        }
    }
    
    func getNodeFromAnchors() -> [String: SCNNode] {
        var nodes = [String: SCNNode]()
        for (anchorId, anchor) in anchorVisuals {
            print("@@ anchorId: \(anchorId). position: \(anchor.node!.worldPosition)")
            nodes[anchorId] = anchor.node!
        }
        return nodes
    }
    
    func getAnchorsInFront() -> [AnchorData] {
        let ids = Utils.getAnchorsInFront(anchorVisuals: getNodeFromAnchors(), sceneView: sceneView)
        var anchors = [AnchorData]()
        for id in ids {
            if let anchor = anchorController.anchorsSession[id] {
                if (!anchor.type!.starts(with: Globals.waypointTag)) {
                    anchors.append(anchor)
                }
            }
        }
        return anchors
    }
    
    
    public func getAnchorsByDistance() -> [String] {
        if (!anchorController.anchor_positions.keys.contains(currentAnchorId)){
            addErrorLog(TAG + ".error (getAnchorsByDistance): anchorController.anchor_positions does not contain \(currentAnchorId)")
        }
        let result = anchorController.getAnchorsByDistance(anchorId: currentAnchorId)
        return result
    }
    
    public func relocate(useVoice: Bool = false) {
        searchStatus = .relocate
                
        if (useVoice) {
            outputMessage(message: "Relocating", priority: .low)
        }
    }
    
    public func makeNodesInvisible(_ invisible: Bool) {        
        for anchorVisual in anchorVisuals.values {
            anchorVisual.node?.geometry?.firstMaterial?.diffuse.contents = invisible ? Globals.invisibleColor : Globals.poiColor
        }
        for lines in anchorController.lineNodes.values{
            for line in lines.values {
                line.geometry?.firstMaterial?.diffuse.contents = invisible ? Globals.invisibleColor : UIColor.green
            }
        }
        if (invisible) {
            removeAnchorAnnotations()
        } else {
            addTextToAnchors(self.sceneView)
        }
    }
    
    
    
    
    // MARK: - ASACloudSpatialAnchorSession Delegates
    
    internal func onLogDebug(_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASAOnLogDebugEventArgs!) {
        if let message = args.message {
            logger!.write(TAG + ".onLogDebug: \(message)")
            print(message)
        }
    }
    
    internal func updatedSensorFingerprintRequired(_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASASensorFingerprintEventArgs) {
        if let geoPosition = args.geoPosition {
            logger!.write(TAG + "updatedSensorFingerprintRequired. position: \(geoPosition.description)")
        }
    }
    
    internal func anchorLocated(_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASAAnchorLocatedEventArgs!) {
        let status = args.status
        
        switch (status) {
        case .alreadyTracked:
            // This anchor has already been reported and is being tracked
            print("$$ .alreadyTracked: \(args.anchor!.identifier ?? "nil")")
            
            let anchor = args.anchor!
            let loc = anchor.localAnchor.transform
            let anchorCoord : SCNVector3 = SCNVector3Make(loc.columns.3.x, loc.columns.3.y, loc.columns.3.z)
            print("id: \(anchor.identifier!). pose: \(anchorCoord)")
            
            break
        case .located:
            // Go add your anchor to the scene...
            let strategy = args.strategy
            print("____ strategy: \(strategy == .visualInformation ? "visual" : strategy == .relationship ? "relationship" : strategy == .anyStrategy ? "any" : "unknown" )")
            let anchor = args.anchor!
            processAnchorLocated(anchor)
        case .notLocatedAnchorDoesNotExist:
            // The anchor was deleted or never existed in the first place
            // Drop it, or show UI to ask user to anchor the content anew
            print("$$ .notLocatedAnchorDoesNotExist")
            break
        case .notLocated:
            // The anchor hasn't been found given the location data
            // The user might in the wrong location, or maybe more data will help
            // Show UI to tell user to keep looking around
            print("$$$$ .notLocated")
            break
        default:
            break
        }
    }
    
    
    func onLocateAnchorsCompleted() {
        if (shouldRelocate) {
            shouldRelocate = false
            relocate(useVoice: false)
        }
    }
    
    
    func processAnchorLocated(_ anchor: ASACloudSpatialAnchor){
        let loc = anchor.localAnchor.transform
        let anchorCoord : SCNVector3 = SCNVector3Make(loc.columns.3.x, loc.columns.3.y, loc.columns.3.z)
        anchorLocations[anchor.identifier] = anchor
        
        print("____ .located: \(anchorController.anchorsSession[anchor.identifier]!)")
        anchorController.addAnchorPosition(anchorId: anchor.identifier!, vector3: anchorCoord)
        
        let visual = AnchorVisual()
        visual.cloudAnchor = anchor
        visual.identifier = anchor.identifier
        visual.localAnchor = anchor.localAnchor
        anchorVisuals[visual.identifier] = visual
        sourceAnchor = anchor
        cloud_anchors[anchor.identifier] = anchor
        
        located[anchor.identifier!] = anchorCoord
        anchorsFound[visual.identifier] = true
        sceneView.session.add(anchor: anchor.localAnchor)
        
        if let node = sceneView.node(for: anchor.localAnchor) {
            renderer(sceneView, didUpdate: node, for: anchor.localAnchor)
        }
        //print("TRACE processAnchorLocated. anchor: \(visual.identifier). coordinate: \(anchorCoord)")
    }
    
    internal func locateAnchorsCompleted(_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASALocateAnchorsCompletedEventArgs!) {
        /// this method is invoked when all the anchors to be searched
        /// have been found
        
        if (args.cancelled) {
            //addErrorLog(TAG + ".error (locateAnchorsCompleted): locate operation was cancelled")
        }
        onLocateAnchorsCompleted()        
    }
    
    internal func sessionUpdated(_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASASessionUpdatedEventArgs!) {
        let status = args.status!
        let message = BaseAnchorsViewController.statusToString(status: status, step: step)
        enoughDataForSaving = status.recommendedForCreateProgress >= 1.0
        showLogMessage(text: message, here: feedbackControl)
    }
    
    internal func error (_ cloudSpatialAnchorSession: ASACloudSpatialAnchorSession!, _ args: ASASessionErrorEventArgs!) {
        if let errorMessage = args.errorMessage {
            addErrorLog(TAG + ".error (cloudSpatialAnchorSession): \(errorMessage)")
            if (opState == .creatingAnchor) {
                currentlyPlacingAnchor = true
                discardAddingAnchor()
            }
        }
    }
    
    
    func getClosestWaypoint(_ references: [String]) -> String {
        var minDist = Float(Int.max)
        var selAnchor = ""
        let cameraCoord = sceneView.pointOfView!.worldPosition
        
        for ref in references {
            let refCoord = located[ref]!
            let distance = Utils.getDistance(cameraCoord, refCoord)
            if (distance < minDist) {
                minDist = distance
                selAnchor = ref
            }
        }
        return selAnchor
    }
    
    
    func searchClosestAnchors(center: String) -> [AnchorData] {
        /// It searches the closest anchors using the pre-computed distance matrix
        /// It only considers anchors in the same floor (altitude)
        
        var distAnchor = [Float: AnchorData]()
        let sortedByDistance = anchorController.distancesMatrix[center]!
            .sorted{ $0.value["distance"]! < $1.value["distance"]! }
        /// we only look for anchors at the same altitude to avoid getting misplaced
        /// anchors when anchors within a radius but at different floors
        let filteredByAltitude = sortedByDistance.filter({
            Utils.getAltitude($0.value["altitude"]!) == .sameAltitude })
        
        for (_anchorId, distance) in filteredByAltitude {
            if let anchor = anchorController.anchorsSession[_anchorId] {
                anchor.properties["distance"] = String(distance["distance"]!)
                distAnchor[distance["distance"]!] = anchor
            }
        }
        let sorted = distAnchor.sorted{ $0.key < $1.key }
        //print("__ searchClosestAnchor: \(sorted)")
        return sorted.isEmpty ? [AnchorData]() : Array(sorted.map({ $0.value }))
    }

    
    func searchClosestWaypointsFromCameraPos(_anchorVisuals: [String: AnchorVisual]?, doIncludePoIs: Bool=false) -> [AnchorData] {
        /// It searches for the anchors around the camera and sort them by distance
        let cameraCoord = sceneView.pointOfView!.worldPosition
        let _anchorVisuals = _anchorVisuals == nil
            ? self.anchorVisuals : _anchorVisuals
        var distAnchor = [Float: AnchorData]()
        
        for (anchorId, coord) in located {
            if (anchorController.anchorsSession.keys.contains(anchorId)) {
                let anchor = anchorController.anchorsSession[anchorId]!
                if (doIncludePoIs || anchor.type == Globals.waypointTag) {
                    let distance = Utils.getDistance(cameraCoord, coord)
                    anchor.properties["distance"] = String(distance)
                    distAnchor[distance] = anchor
                }
            }
        }
        let sorted = distAnchor.sorted{ $0.key < $1.key }
        //print("__ searchClosestWaypointsFromCameraPos: \(sorted)")
        return sorted.isEmpty ? [AnchorData]() : Array(sorted.map({ $0.value }))
    }
    
    
    func searchAnchorsWithinRadius(radius: Float=Globals.discoveryRadius.value) -> ([AnchorData], [AnchorData])? {
        /// we need to run two searches, one returns the closest anchor to the camera,
        /// the second returns all the anchors within a radius from the closest anchor to the camera
        /// using the pre-computed distance matrix.
        let closestToCamera = searchClosestWaypointsFromCameraPos(_anchorVisuals: nil, doIncludePoIs: true)
        if (closestToCamera.isEmpty) { return nil }
        //print("___ closest to camera: \(closestToCamera[0].anchor!)")
        var closestByRadius = searchClosestAnchors(center: closestToCamera[0].anchorId)
        closestByRadius = closestByRadius
            .filter{ Float($0.properties["distance"]!)! <= radius }
        return (closestToCamera, closestByRadius)
    }
    
    
    // MARK: - UI Helpers
    
    func layoutButtons() -> CGFloat {
        let width = CGFloat(sceneView.bounds.size.width - 40.0)
        layoutControl(mainButton, top: Double(sceneView.bounds.size.height - 80), lines: Double(1.0), wideSizeNew: width)
        layoutControl(backButton, top: 20, lines: 1, wideSizeNew: 100)
        layoutControl(settingsButton, top: 20, lines: 1, wideSizeNew: 100, xValue: 150)
        layoutControl(relocateButton, top: 20, lines: 1, wideSizeNew: 100, xValue: 280)
        layoutControl(feedbackControl, top: Double(sceneView.bounds.size.height - 40), lines: Double(1.0))
        layoutControl(errorControl, top: Double(sceneView.bounds.size.height - 400), lines: Double(5.0))
        return width
    }
    
    func layoutControl(_ control: AnyObject, top: Double, lines: Double, wideSizeNew: CGFloat = 0.0, xValue: Double = 10.0) {
        var wideSize: CGFloat
        let control = control is UIButton ? control as! UIButton : control as! UILabel
        if wideSizeNew == 0.0 {
            wideSize = topView.bounds.size.width - 20.0
        }else {
            wideSize = wideSizeNew
        }
        control.frame = CGRect(x: xValue, y: top, width: Double(wideSize), height: lines * 40)
        if (lines > 1) {
            if (control is UIButton) {
                (control as! UIButton).titleLabel?.lineBreakMode = NSLineBreakMode.byWordWrapping
            }else {
                (control as! UILabel).lineBreakMode = NSLineBreakMode.byWordWrapping
            }
        }
    }
    
    func addButton() -> UIButton {
        let result = UIButton(type: .system)
        result.setTitleColor(.white, for: .normal)
        //result.setTitleShadowColor(.white, for: .normal)
        result.backgroundColor = UIColor.lightGray.withAlphaComponent(0.6)
        if (topView != nil){
            topView.addSubview(result)
        }
        return result
    }
    
    func addLabel() -> UILabel {
        let label = UILabel(frame: CGRect.zero)
        label.text = ""
        label.textColor = UIColor.white
        label.backgroundColor = UIColor.blue.withAlphaComponent(0.5)
        label.adjustsFontSizeToFitWidth = true
        label.clipsToBounds = true
        label.numberOfLines = 3
        label.textAlignment = .left
        label.lineBreakMode = NSLineBreakMode.byWordWrapping
        label.layer.masksToBounds = true
        label.layer.cornerRadius = 10
        label.layer.borderColor = UIColor.white.cgColor
        label.layer.borderWidth = 1.0
        topView.addSubview(label)
        return label
    }
    
    func showLogMessage(text: String, here: UIView!) {
        let button = here as? UIButton
        let textField = here as? UITextField
        
        uiQueue.async {
            button?.isHidden = false
            button?.setTitle(text, for: .normal)
            textField?.text = text
        }
    }
    
    
    func showError(error: Error, mainTitle: String){
        uiQueue.async {
            if (mainTitle != "") { self.mainButton.setTitle(mainTitle, for: .normal) }
            self.errorControl.isHidden = false
            self.errorControl.setTitle(error.localizedDescription, for: .normal)
        }
    }
    
    
    func drawLineBetweenAnchors(anchorStart: Any?, anchorEnd: Any?, line: SCNNode?) -> SCNNode{
        var line = line
        if (line != nil) {
            line!.removeFromParentNode()
        }
        var start: SCNVector3!
        if (anchorStart == nil){
            // use camera position and low down to ground level (0.5 meters)
            start = sceneView.pointOfView!.worldPosition
            start.y = start.y - 0.5
        } else if (anchorStart is String) {
            start = self.anchorVisuals[anchorStart as! String]!.node!.worldPosition
        } else if (anchorStart is SCNNode) {
            start = (anchorStart as! SCNNode).worldPosition
        } else if (anchorStart is SCNVector3) {
            start = (anchorStart as! SCNVector3)
        }
        var end: SCNVector3!
        if (anchorEnd == nil) {
            end = self.anchorVisuals[expectedIdentifier]!.node!.worldPosition
        } else if (anchorEnd is String) {
            end = self.anchorVisuals[anchorEnd as! String]!.node!.worldPosition
        } else if (anchorEnd is SCNVector3) {
            end = (anchorEnd as! SCNVector3)
        }
        line = SCNGeometry.cylinderLine(from: start, to: end, segments: 3)
        sceneView.scene.rootNode.addChildNode(line!)
        return line!
    }
    
    func rotate(_ view: UIView, orientation: UIImage.Orientation) {
        /// rotate image for object detection
        var degree: CGFloat = 0.0
        switch orientation {
        case .up, .upMirrored:
          degree = 90.0
        case .rightMirrored, .left:
          degree = 180.0
        case .down, .downMirrored:
          degree = 270.0
        case .leftMirrored, .right:
          degree = 0.0
        }
        view.transform = CGAffineTransform.init(rotationAngle: degree * 3.141592654 / 180)
    }

    
    // MARK: - Formatting Helpers
    
    static func statusToString(status: ASASessionStatus, step: Globals.InstrumentationStep) -> String {
        let feedback = feedbackToString(userFeedback: status.userFeedback)
        
        if (step == .createCloudAnchor) {
            let progress = status.recommendedForCreateProgress
            return String.init(format: "%.0f%% progress. %@", progress * 100, feedback)
        }
        else {
            return feedback
        }
    }
    
    static func feedbackToString(userFeedback: ASASessionUserFeedback) -> String {
        if (userFeedback == .notEnoughMotion) {
            return ("Not enough motion.")
        }
        else if (userFeedback == .motionTooQuick) {
            return ("Motion is too quick.")
        }
        else if (userFeedback == .notEnoughFeatures) {
            return ("Not enough features.")
        }
        else {
            return "Move around the device"
        }
    }
    
    
    func addErrorLog(_ message: String) {
        logger!.write("[\(Utils.getTimestamp(format: "YYYY-MM-dd HH:mm:SS"))] \(message)")
        if (Globals.shouldShowErrorAlerts) {
            GUIHelper.showAlert(message: message, controller: self)
        }
    }
        
}

