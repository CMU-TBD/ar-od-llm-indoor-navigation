//
//  InstrumentationViewController.swift
//  prototype2
//
//  Created by Oscar Romero on 3/29/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import Foundation
import ARKit
import SceneKit
import UIKit


class InstrumentationViewController: BaseAnchorsViewController, UIGestureRecognizerDelegate {
        
    // MARK: - View Management
        
    override func viewDidLoad() {
        super.viewDidLoad()
                
        let doubleTapGesture = UITapGestureRecognizer(target: self, action: #selector(didDoubleTap(_:)))
        doubleTapGesture.numberOfTapsRequired = 2
        doubleTapGesture.delaysTouchesBegan = true
        let singleTapGesture = UITapGestureRecognizer(target: self, action: #selector(didTap(_:)))
        singleTapGesture.numberOfTapsRequired = 1
        singleTapGesture.require(toFail: doubleTapGesture)
        singleTapGesture.delaysTouchesBegan = true
        let longPressedGesture = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        longPressedGesture.minimumPressDuration = 2
        
        sceneView.addGestureRecognizer(singleTapGesture)
        sceneView.addGestureRecognizer(doubleTapGesture)
        sceneView.addGestureRecognizer(longPressedGesture)
        sceneView.isUserInteractionEnabled = true                
    }
    
    override func onCloudAnchorCreated() {
        currentlyPlacingAnchor = true
        uiQueue.async {
            self.mainButton.setTitle("Tap on the screen to create the next Anchor", for: .normal)
        }
    }        
    
    @objc override func mainButtonTap(sender: UIButton) {
        if (ignoreMainButtonTaps) {
            return
        }
                
        switch (step) {
        case .prepare:
            mainButton.setTitle("Tap to start Session", for: .normal)
            anchorController.isRef = true
            if (anchorController.isNewSession()) {
                step = .createCloudAnchor
            }else{
                /// we go into this step for all the anchors except the root anchor
                step = .lookForAnchor
            }
            
        case .createCloudAnchor:
            ignoreMainButtonTaps = true
            currentlyPlacingAnchor = true
            startSession()
            
            /// When you tap on the screen, touchesBegan will call createLocalAnchor and create a local ARAnchor.
            /// We will then put that anchor in the anchorVisuals dictionary with a special key and call CreateCloudAnchor when there is enough data for saving.
            /// CreateCloudAnchor will call onCloudAnchorCreated when its async method returns to move to the next step.
            mainButton.setTitle("Tap on the screen to create an Anchor", for: .normal)
            
        case .lookForAnchor:
            ignoreMainButtonTaps = true
            startSession()
                        
            runAnchorSearchLoop()
            mainButton.setTitle("Looking for anchors in the current session", for: .normal)
            
        case .stopSession:
            stopSession()
            moveToMainMenu()
            
        default:
            assertionFailure("App has somehow entered an invalid state")
        }
    }
    
    override func renderCube(_ visual: AnchorVisual) -> SCNBox {
        let cube = super.renderCube(visual)
        renderNavPath()
        return cube
    }
            
    
    // MARK: - Spatial Anchors        
    
    override func processAnchorLocated(_ anchor: ASACloudSpatialAnchor){
        super.processAnchorLocated(anchor)
        addLinksToReadyToDraw(anchor)
    }
    
    override func onLocateAnchorsCompleted() {
        super.onLocateAnchorsCompleted()
        ignoreMainButtonTaps = false
        if (step == .lookForAnchor) {
            step = .createCloudAnchor
            uiQueue.async {
                self.feedbackControl.isHidden = true
                self.currentlyPlacingAnchor = true
                self.mainButton.setTitle("Tap on the screen to create an Anchor", for: .normal)
            }
        }
    }
    
    // MARK: - Gesture Actions
            
    /// Handles the interaction when the user taps the screen.
    @objc
    func didTap(_ gesture: UITapGestureRecognizer) {
        let touchLocation = gesture.location(in: sceneView)
        createAnchorGesture(touchLocation: touchLocation)
    }
    
    @objc
    func didDoubleTap(_ gesture: UITapGestureRecognizer) {
        let touchLocation = gesture.location(in: sceneView)
        if let node = intersectsAnchor(at: touchLocation) {
            for (anchorId, anchor) in anchorVisuals {
                if (anchor.node == node) {
                    editOrDeleteAnchor(anchorId, anchor)
                }
            }
        }
    }
    
    @objc
    func longPressed(_ gestureRecognizer: UILongPressGestureRecognizer) {
        if gestureRecognizer.state == .began {
            let touchLocation = gestureRecognizer.location(in: sceneView)
            createAnchorGesture(touchLocation: touchLocation, placeAnchorInFront: true)
        }
    }
    
    func createAnchorGesture(touchLocation: CGPoint, placeAnchorInFront: Bool = false) {
        if (!currentlyPlacingAnchor) {
            return
        }
        
        opState = .creatingAnchor
        if let anchorLocation = doRayCast(point: touchLocation, placeAnchorInFront: placeAnchorInFront){
            let vector = SCNVector3Make(anchorLocation.pos.columns.3.x,
                                        anchorLocation.pos.columns.3.y,
                                        anchorLocation.pos.columns.3.z)
            createLocalAnchor(anchorLocation: anchorLocation.pos)
        }
    }
        
    func intersectsAnchor(at point: CGPoint) -> SCNNode? {
        
        var result: SCNNode? = nil
        var distance = Float.infinity
        
        if let pointOfView = sceneView.pointOfView {
            for visual in anchorVisuals.values {
                if (visual.identifier != unsavedAnchorId && visual.node != nil){
                    if (sceneView.isNode(visual.node!, insideFrustumOf: pointOfView)) {
                        let loc = visual.localAnchor!.transform
                        let anchorWorldPosition : SCNVector3 = SCNVector3Make(loc.columns.3.x, loc.columns.3.y, loc.columns.3.z)
                        let anchorPositionOnScreen = sceneView.projectPoint(anchorWorldPosition)
                        let x = anchorPositionOnScreen.x
                        let y = anchorPositionOnScreen.y
                        
                        let dist = Utils.getDistance(x1: Float(point.x), y1: Float(point.y), x2: x, y2: y)
                        if (dist < distance && dist <= 50) {
                            distance = dist
                            result = visual.node!
                        }
                    }
                }
            }
        }
        return result
    }
    
    func isAnchorNode(_ node: SCNNode) -> SCNNode? {
        if node.geometry is SCNBox {
            return node
        }
        
        guard let parent = node.parent else { return nil }
        // Recurse up to check if the parent is a `SCNBox`.
        return isAnchorNode(parent)
    }
    
    
    func editOrDeleteAnchor(_ anchorId: String, _ visualAnchor: AnchorVisual){
        let priorColor = visualAnchor.node?.geometry?.firstMaterial?.diffuse.contents
        visualAnchor.node?.geometry?.firstMaterial?.diffuse.contents = Globals.selectedColor
        
        uiQueue.async{
            let anchorPutAlert = UIAlertController(title: "Edit or Delete Anchor", message: "Anchor name: \(self.anchorController.getNameById(anchorId))", preferredStyle: .alert)
                        
            let editButton = UIAlertAction(title: "Edit", style: .default, handler: { (action) -> Void in
                self.editAnchor(visual: visualAnchor)
            })
            
            let deleteButton = UIAlertAction(title: "Delete", style: .destructive, handler: { (action) -> Void in
                self.deleteAnchor(visual: visualAnchor)
            })
            
            /// if anchor deletion is discarded
            let discardButton = UIAlertAction(title: "Cancel", style: .cancel) { (action) -> Void in
                visualAnchor.node?.geometry?.firstMaterial?.diffuse.contents = priorColor
            }
            anchorPutAlert.addAction(editButton)
            anchorPutAlert.addAction(deleteButton)
            anchorPutAlert.addAction(discardButton)
            self.present(anchorPutAlert, animated: true, completion: nil)
        }
    }

}
