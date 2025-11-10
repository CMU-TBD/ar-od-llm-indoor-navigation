//
//  TestPopUp.swift
//  prototype3
//
//  Created by Oscar Romero on 6/16/22.
//

import Foundation
import UIKit
import DropDown

// This class allows to create/modify/delete anchors on our server

class AnchorInfoViewController: UIViewController, UITextFieldDelegate {

    var anchorInfoPopUpView: AnchorInfoPopUpView!
    var anchorController = AnchorController.getInstance()
    var baseController: BaseAnchorsViewController!
    var anchorId: String!
    var anchorData: AnchorData!
    var isRootAnchor: Bool!
    var editingAnchor: Bool!
    
    init(baseController: BaseAnchorsViewController, anchorId: String, anchorData: AnchorData?) {
        super.init(nibName: nil, bundle: nil)
        modalTransitionStyle = .crossDissolve
        modalPresentationStyle = .overFullScreen
        self.baseController = baseController
        self.anchorId = anchorId
        self.anchorData = anchorData
        self.isRootAnchor = anchorController.anchorsSession.isEmpty || (anchorData != nil && anchorController.anchorsSession.count <= 1)
        self.editingAnchor = anchorData != nil
                
        anchorInfoPopUpView = AnchorInfoPopUpView(viewController: self, isRootAnchor: isRootAnchor, anchorData: anchorData)
        view = anchorInfoPopUpView
        self.hideKeyboardWhenTappedAround()
    }

    required init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func dismissView() {
        self.dismiss(animated: true, completion: nil)
    }
    
    func validateCategory(_ category: String) -> String {
        /// depending on the selected anchor category, other fields are populated
        
        switch category {
        case Globals.WaypointCategory.standard.rawValue:
            return "\(Globals.waypointTag)\(anchorController.categoryCounters[Globals.WaypointCategory.standard.rawValue]!)"
        case Globals.WaypointCategory.door.rawValue:
            return "Door \(anchorController.categoryCounters[Globals.WaypointCategory.door.rawValue]!)"
        case Globals.WaypointCategory.stair.rawValue:
            return "Stair \(anchorController.categoryCounters[Globals.WaypointCategory.stair.rawValue]!)"
        case Globals.WaypointCategory.elevator.rawValue:
            return "Elevator \(anchorController.categoryCounters[Globals.WaypointCategory.elevator.rawValue]!)"
        case Globals.PoICategory.room.rawValue:
            return "Room \(anchorController.categoryCounters[Globals.WaypointCategory.door.rawValue]!)"
        case Globals.PoICategory.restroom.rawValue:
            return "Restroom \(anchorController.categoryCounters[Globals.PoICategory.restroom.rawValue]!)"
        case Globals.PoICategory.drinkingFountain.rawValue:
            return "Drinking fountain \(anchorController.categoryCounters[Globals.PoICategory.drinkingFountain.rawValue]!)"
        default:
            return ""
        }
    }
    
    
    // ================= UI operations ==============================
    
    func validateOperation(sessionName: String,
                           anchorName: String,
                           anchorType: String,
                           category: String,
                           floor: String,
                           properties: [String: String],
                           links: [String: Float],
                           isWaypoint: Bool,
                           sessionAlreadyExists: Bool) {
        
        /// before creating or modifying an anchor, we need to validate that the anchor's
        /// required information has been provided by the instrumenter
        
        var properties = properties
        if (sessionName.isEmpty || anchorName.isEmpty) {
            GUIHelper.showAlert(message: "Both session and anchor are required fields.", controller: self)
        } else if (sessionName == Globals.newSession) {
            GUIHelper.showAlert(message: "Session name cannot be 'New Session'. Provide a different name.", controller: self)
        } else if (!sessionAlreadyExists && anchorController.sessionNames.contains(sessionName)) {
            GUIHelper.showAlert(message: "Session name already exists.", controller: self)
        } else if (!editingAnchor && anchorController.getAnchors().contains(anchorName)) {
            GUIHelper.showAlert(message: "Anchor name already exists.", controller: self)
        } else if (!properties.keys.contains(Globals.AnchorProperties.description.rawValue) && !isWaypoint) {
            GUIHelper.showAlert(message: "POI anchors require a description.", controller: self)
        } else if (!isRootAnchor && links.isEmpty) {
            GUIHelper.showAlert(message: "Anchor must be connected to at least one other anchor (link).", controller: self)
        } else {
            if (isWaypoint && !properties.keys.contains(Globals.AnchorProperties.description.rawValue)) {
                properties[Globals.AnchorProperties.description.rawValue] = Globals.waypointTag.lowercased()
            }
            let anchor = AnchorData(anchorId: anchorId,
                                    session: sessionName,
                                    anchor: anchorName,
                                    type: anchorType,
                                    category: category,
                                    floor: Float(floor)!,
                                    properties: properties,
                                    links: links,
                                    isRef: anchorData != nil ? anchorData.isRef : false)
            
            anchorController.setFloor(floor)
            if (editingAnchor) {
                updateAnchorData(priorAnchorData: anchorData, anchorData: anchor)
            } else {
                // a new anchor
                createAnchorData(anchorData: anchor)
                anchorController.categoryCounters[anchor.category]! += 1
            }
        }
    }
    
    
    
    // ================= CRUD Anchor Operations =====================
    
    func createAnchorData (anchorData: AnchorData) {
        /// it persists the anchor's information in our server
        
        if (isRootAnchor) {
            anchorController.rootAnchor = anchorId
        }
        
        let anchorData = anchorController.addAnchor(anchorData)
        let modifiedAnchors = anchorController.getLinkedAnchors(anchorData, anchorIds: [String](), includeSelf: true)
        drawLinks(anchorData)
        anchorController.persistAnchorsOnServer(anchors: modifiedAnchors,
                                                anchorVisuals: baseController.anchorVisuals,
                                                deletedAnchor: nil)
        baseController.onAnchorDataCreated()
        anchorController.sessionId = anchorData.session
        dismissView()
    }
    
    
    func updateAnchorData (priorAnchorData: AnchorData, anchorData: AnchorData) {
        /// An update is equivalent to a delete + a create operation
        
        var anchorIds = anchorController.removeAnchorFromSession(priorAnchorData)
        let anchorData = anchorController.addAnchor(anchorData)
        let modifiedAnchors = anchorController.getLinkedAnchors(anchorData, anchorIds: anchorIds, includeSelf: true)
        anchorController.persistAnchorsOnServer(anchors: modifiedAnchors,
                                                anchorVisuals: baseController.anchorVisuals,
                                                deletedAnchor: nil)
        drawLinks(anchorData)
        dismissView()
    }

    
    func deleteTemporaryAnchor() {
        /// This method is called when the user initiated the creation of an anchor
        /// and then discarded the operation.
        /// it does't need to remove anchor from anchorController given that the anchor
        /// is just temporary, it has not been stored in the session yet
        baseController.deleteTemporaryAnchor(anchorId: anchorId)
        baseController.discardAddingAnchor(anchorId: anchorId)
    }
    
    // ==============================================================
    
    
    func drawLinks(_ anchorData: AnchorData){
        /// it draws the links between anchors on the phone's screen
        let start = anchorController.getIdByName(anchorData.anchor)
        for link in anchorData.links.keys {
            let end = anchorController.getIdByName(link)
            let node = baseController.drawLineBetweenAnchors(anchorStart: start, anchorEnd: end, line: nil)
            anchorController.addLineNode(anchorIdFrom: start!, anchorIdTo: end!, node: node)
        }
    }
    
    func getLinkDistance(_ link: String) -> Float {
        let currentAnchor = baseController.anchorVisuals[anchorId]!.node!
        let linkedAnchor = baseController.anchorVisuals[anchorController.getIdByName(link)!]!.node!
        return Utils.getDistance(node1: linkedAnchor, node2: currentAnchor).0
    }
    
    func getAnchorsByDistance() -> [String] {
        return baseController.getAnchorsByDistance()
    }
    
    func setAnchorId(_ anchorId: String) {
        baseController.currentAnchorId = anchorId
    }
}

