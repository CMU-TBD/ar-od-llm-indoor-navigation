//
//  AnchorController.swift
//  prototype2
//
//  Created by Oscar Romero on 4/13/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import Foundation
import OrderedCollections


class AnchorController {
    
    // singleton
    // creates the instance and guarantees that it's unique
    private static let instance = AnchorController()
    
    private init() {
        anchorsSession = OrderedDictionary<String, AnchorData>()
    }
    
    public class func getInstance() -> AnchorController {
        return instance
    }    
        
    var rootAnchor: String!                                         // root anchor for the current session
    var sessions: SessionData!                                      // all the sessions and the corresponding anchors
    var anchorsSession: OrderedDictionary<String, AnchorData>!      // it extracts the elements from "anchors" attribute that corresponds to "session"
    var sessionNames: [String]!
    var anchor_positions: [String: SCNVector3]!                     // positions of every anchor in the real world
    var lineNodes: [String: [String: SCNNode]]!                     // lines between anchors
    var distancesMatrix = [String: [String: [String: Float]]]()
    var path: [AnchorData]!
    var mutiPaths: [String: [AnchorData]]!
    var sessionId: String = Globals.newSession
    var categoryCounters: [String: Int] = [:]
    var currentFloor = Float(1.0)
    var priorAnchorId : String = ""
    var currentAnchorId : String = ""
    var waypointId = 0
    var batch = 1
    // flags
    var isRef = false
    var shouldLoadAnchors = false
    var controller: UIViewController?
    
    
    public func reset(){
        self.rootAnchor = Globals.newSession
        self.sessions = SessionData()
        self.anchorsSession = [:]
        self.anchor_positions = [:]
        self.path = [AnchorData]()
        self.mutiPaths = [String: [AnchorData]]()
        self.priorAnchorId = ""
        self.currentAnchorId = ""        
        self.waypointId = 0
        self.lineNodes = [String: [String: SCNNode]]()
        self.distancesMatrix = [String: [String: [String: Float]]]()
        self.categoryCounters = [:]
    }
    
    public func setCurAnchorId(anchorId: String) {
        priorAnchorId = currentAnchorId
        currentAnchorId = anchorId
    }
    
    public func loadAnchors() -> [String] {
        let results = Utils.makeRequest(host: Globals.conv,
                                        path: "get-session-names",
                                        postString: ["version": Globals.version],
                                        doSync: true)
        
        let _sessionNames = Utils.fromJsonToList(results)!.sorted()
        shouldLoadAnchors = false
        sessionNames = _sessionNames.map({ String($0[..<$0.lastIndex(of: "[")!]).trimmingCharacters(in: CharacterSet.whitespaces) })
        return _sessionNames
    }
    
    public func setSession(_ sess: String) {
        sessionId = sess
        if (sessionId != Globals.newSession) {
            let results = Utils.makeRequest(host: Globals.conv,
                                            path: "get-anchors-session",
                                            postString: ["session": sessionId, "version": Globals.version],
                                            doSync: true)
            anchorsSession = SessionData.mapSession(Utils.fromJsonToDict(text: results)!)
        }
        populateCategoryIndexes()
    }
    
    public func loadSession(_ sess: String){
        setSession(sess)
        waypointId = 0
        if (sessionId != Globals.newSession) {
            for a in anchorsSession.values {
                if (a.type == Globals.waypointTag) {
                    waypointId += 1
                }
            }
            rootAnchor = Array(anchorsSession.values)[0].anchorId
            let results = Utils.makeRequest(host: Globals.conv,
                                            path: "get-distances",
                                            postString: ["session": sessionId],
                                            doSync: true)
            do {
                if let temp: [String: [String: [String: Float]]] = try Utils.fromJsonAnyEncodable(results) {
                    distancesMatrix = temp
                }
            } catch {
                GUIHelper.showAlert(message: "Distances to anchors cannot be encoded to json",
                                    controller: controller!)
            }
        }
    }
    
    func populateCategoryIndexes() {
        /// counters for waypoints and PoIs
        Globals.WaypointCategory.allCases.forEach({ categoryCounters[$0.rawValue] = 1 })
        Globals.PoICategory.allCases.forEach({ categoryCounters[$0.rawValue] = 1 })
        let categories = Globals.WaypointCategory.allCases.map({ $0.rawValue }) +
                         Globals.PoICategory.allCases.map({ $0.rawValue })
        for anchor in anchorsSession.values {
            let name = anchor.anchor.replacingOccurrences(of: Globals.waypointTag, with: Globals.WaypointCategory.standard.rawValue + " ")
            let split = name.components(separatedBy: " ")
            if let number = Int(split.last!) {
                let key = name
                    .replacingOccurrences(of: split.last!, with: "")
                    .trimmingCharacters(in: CharacterSet.whitespaces)
                    .lowercased()
                if (categoryCounters.keys.contains(key) && number >= categoryCounters[key]!) {
                    categoryCounters[key] = number + 1
                }
            }
        }
    }
    
    func setFloor(_ floor: String){
        self.currentFloor = Float(floor)!
    }
    
    
//    public func getNextWaypointId() -> Int {
//        waypointId = 0
//        for anchor in anchorsSession.values {
//            if (anchor.anchor.starts(with: Globals.waypointTag)) {
//                let tempId = Int(anchor.anchor.replacingOccurrences(of: Globals.waypointTag, with: ""))!
//                if (tempId > waypointId){
//                    waypointId = tempId
//                }
//            }
//        }
//        waypointId += 1
//        return waypointId
//    }
    
    public func getLinks(anchorId: String) -> [String] {
        var links = [String]()
        for link in anchorsSession[anchorId]!.links!.keys {
            links.append(getIdByName(link)!)
        }
        return links
    }
    
    public func getAnchorIds() -> [String] {
        var ids = [String]()
        if (anchorsSession != nil) {
            for anchorId in anchorsSession.keys {
                ids.append(anchorId)
            }
        }
        return ids
    }
    
    public func getAnchors() -> [String] {
        var list: [String] = []
        if (anchorsSession != nil) {
            for anchor in anchorsSession.values {
                list.append(anchor.anchor!)
            }
        }
        return list.reversed()
    }
    
    public func getAnchorsByIds(anchorIds: [String]) -> [AnchorData] {
        var result = [AnchorData]()
        anchorIds.forEach({ result.append(anchorsSession[$0]!) })
        return result
    }
    
    public func getAnchorsByDistance(anchorId: String) -> [String] {
        var ancDist = [String: Float]()
        let currentAnchorPos = anchor_positions[anchorId]!
        for keyAnchorId in anchor_positions.keys {
            if (anchorsSession!.keys.contains(keyAnchorId) && anchorId != keyAnchorId) {
                ancDist[anchorsSession![keyAnchorId]!.anchor] = Utils.getDistance(currentAnchorPos, anchor_positions[keyAnchorId]!)
            }
        }
        // sort by value (distance)
        let sorted = ancDist.sorted { $0.value < $1.value }
        return ancDist.isEmpty ? [String]() : Array(sorted.map({ $0.key }))
    }
    
    public func getIdByName(_ name: String) -> String? {
        for anchor in anchorsSession.values {
            if (anchor.anchor! == name) {
                return anchor.anchorId!
            }
        }
        return nil
    }
    
    public func getNameById(_ anchorId: String) -> String {
        for anchor in anchorsSession.values {
            if (anchor.anchorId == anchorId) {
                return anchor.anchor
            }
        }
        return anchorId
    }
    
    
    // MARK: - CRUD Operations
    // ====================== CRUD ANCHOR OPERATIONS ==============
    
    
    public func addAnchor(_ anchorData: AnchorData) -> AnchorData{
        getBatchNum()
        isRef = isRef || anchorsSession.isEmpty ? true : anchorData.isRef ? anchorData.isRef : isRef
        anchorData.isRef = isRef
        anchorData.batch = String(batch)        
        anchorsSession[anchorData.anchorId] = anchorData
        createReciprocalLinks(anchorData)
        isRef = false
        /// since anchorsSession was modified, we need to load the anchors from server next time
        shouldLoadAnchors = true
        return anchorData
    }
    
    
    public func updateAnchors(anchors: [AnchorData]) {
        for anc in anchors {
            anchorsSession[anc.anchorId] = anc
        }
        shouldLoadAnchors = true
    }
    
    
    public func persistAnchorsOnServer(anchors: [AnchorData], anchorVisuals: [String: AnchorVisual], deletedAnchor: String?) {
        if (sessionId != ""){
            networkQueue.async { [self] in
                let timestamp = Utils.getTimestamp()
                var updatedDistances = [String: [String: [String: Float]]]()
                for anc in anchors {
                    anc.timestamp = timestamp
                    updatedDistances = distanceToAnchors(_anchorId: anc.anchorId,
                                                         anchorVisuals: anchorVisuals,
                                                         updatedDistances: updatedDistances)
                }
                do {
                    let anchorsJson = try Utils.toJsonEncodable(anchors)
                    let delAnchorJson = deletedAnchor == nil ? "none" : deletedAnchor
                    let distMatrixJson = try Utils.toJsonEncodable(updatedDistances)
                    print("~~ sending anchorsJson: \n\(anchorsJson)")
                    print("~~ sending delAnchorJson: \n\(delAnchorJson)")
                    print("~~ sending distMatrixJson: \n\(distMatrixJson)")
                    Utils.makeRequest(host: Globals.conv,
                                      path: "create-update-delete-anchors",
                                      postString: ["anchors": anchorsJson,
                                                   "distances": distMatrixJson,
                                                   "deleted": delAnchorJson!,
                                                   "session": sessionId],
                                      doSync: false)
                } catch {
                    GUIHelper.showAlert(message: "Either anchors or distances cannot be endoded to json",
                                        controller: controller!)
                }
            }
        }
    }
    
    public func delAnchorFromServer(_ anchorData: AnchorData, _ modifiedAnchors: [AnchorData]){
        /// it deletes the anchor from the current session persisted in the Python server
        /// it is not currently used??
        
        do {
            if (sessionId != ""){
                let anchorJson = try Utils.toJsonString(anchorData)
                let distMatrixJson = try Utils.toJsonAnyEncodable(distancesMatrix as AnyObject)
                print("deleting anchor: \(anchorJson)")
                Utils.makeRequest(host: Globals.conv,
                                  path: "del-anchor",
                                  postString: ["anchor": anchorJson],
                                  doSync: false)
            }
        } catch {
            GUIHelper.showAlert(message: "Either distances or anchors cannot be encoded to json",
                                controller: controller!)
        }
    }
    
    public func removeAnchorFromSession(_ anchorData: AnchorData) -> [String] {
        /// it removes the anchor from the session in the client side.
        /// It also removes the 3D representation of nodes and links
        /// It does not update the Python server (not yet)
        var anchorIds = [String]()
        if (sessionId != "" && anchorsSession != nil){
            let removed = anchorsSession.removeValue(forKey: anchorData.anchorId)
            if (removed != nil) {
                deleteLinkNodes(anchor: removed!)
                anchorIds = deleteLinks(anchor: removed!)
            }
            updateDistanceMatrix()
        }
        return anchorIds
    }
        
    public func removeAnchorData(_ anchorId: String, _ anchorVisuals: [String: AnchorVisual]){
        /// It is called by deleteAnchorFromCloud. It removes the anchor from the session
        /// update the links, and tell the python server about the changes
        var anchorData = anchorsSession[anchorId]!
        if (sessionId != "" && anchorsSession != nil){
            var anchorIds = removeAnchorFromSession(anchorData)
            let modifiedAnchors = getLinkedAnchors(anchorData, anchorIds: anchorIds, includeSelf: false)
            currentAnchorId = priorAnchorId
            persistAnchorsOnServer(anchors: modifiedAnchors,
                                   anchorVisuals: anchorVisuals,
                                   deletedAnchor: anchorId)
        }
    }
    
    public func createReciprocalLinks(_ anchorData: AnchorData) {
        for link in anchorData.links.keys {
            let _anchorId = getIdByName(link)!
            anchorsSession[_anchorId]?.links[anchorData.anchor] = anchorData.links[link]
        }
    }
    
    func deleteLinks(anchor: AnchorData) -> [String]{
        var anchorIds = [String]()
        for (link, _) in anchor.links {
            let idLink = getIdByName(link)!
            anchorIds.append(idLink)
            anchorsSession[idLink]?.links.removeValue(forKey: anchor.anchor)            
        }
        return anchorIds
    }
        
    func getLinkedAnchors(_ anchorData: AnchorData, anchorIds: [String], includeSelf: Bool) -> [AnchorData] {
        var modifiedAnchors = [String: AnchorData]()
        for link in anchorData.links.keys {
            let _anchorId = getIdByName(link)!
            modifiedAnchors[_anchorId] = anchorsSession[_anchorId]!
        }
        for _id in anchorIds {
            if (!modifiedAnchors.keys.contains(_id)) {
                modifiedAnchors[_id] = anchorsSession[_id]!
            }
        }
        if (includeSelf){
            modifiedAnchors[anchorData.anchorId] = anchorData
        }
        return Array(modifiedAnchors.values)
    }
    
    
    func renameMissingLinks(_ priorAnchorName: String, _ newAnchorName: String) -> [AnchorData]{
        /// this guarantees there're no inconsistencies with links caused by modifications in the anchor information
        var modifiedAnchors = [AnchorData]()
        if (!priorAnchorName.isEmpty && priorAnchorName != newAnchorName){
            for anchor in anchorsSession.values {
                for link in anchor.links.keys {
                    if (link == priorAnchorName) {
                        let val = anchor.links[link]
                        anchor.links.removeValue(forKey: link)
                        anchor.links[newAnchorName] = val
                        modifiedAnchors.append(anchor)
                        
                        let _id = getIdByName(newAnchorName)!
                        if (!(anchorsSession[_id]!.links.keys.contains(anchor.anchor))) {
                            anchorsSession[_id]!.links[anchor.anchor] = val
                        }
                    }
                }
            }
        }
        return modifiedAnchors
    }
    
    
    public func persistAllAnchorsOnServer() {
        networkQueue.async { [self] in
            if (sessionId != "" && sessionId != Globals.newSession) {
                do {
                    let distMatrixJson = try Utils.toJsonAnyEncodable(distancesMatrix as AnyObject)
                    let anchorsJson = try Utils.toJsonEncodable(Utils.fromOrderedToDict(dict: anchorsSession))
                    print("updating anchors for sessionId: \(sessionId). distances: \(distancesMatrix)")
                    Utils.makeRequest(host: Globals.conv,
                                      path: "update-anchors",
                                      postString: ["anchors": anchorsJson,
                                                   "distances": distMatrixJson,
                                                   "sessionId": sessionId,
                                                   "ids": getAnchorIds().description],
                                      doSync: false)
                } catch {
                    GUIHelper.showAlert(message: "Either distances or anchors cannot be encoded to json",
                                        controller: controller!)
                }
            }
        }
    }
    
    // ========================= END CRUD OPERATIONS ========================

    
    
    
    public func addLineNode(anchorIdFrom: String, anchorIdTo: String, node: SCNNode, doRecursion:Bool=true) {
        if (!lineNodes.keys.contains(anchorIdFrom)) {
            lineNodes[anchorIdFrom] = [String: SCNNode]()
        }
        lineNodes[anchorIdFrom]![anchorIdTo] = node
        if (doRecursion) {
            addLineNode(anchorIdFrom: anchorIdTo, anchorIdTo: anchorIdFrom, node: node, doRecursion: false)
        }
    }
    
    
    func delLineNode(anchorIdFrom: String, anchorIdTo: String, isRecursive:Bool=true) {
        if (lineNodes.keys.contains(anchorIdFrom)) {
            if let node = lineNodes[anchorIdFrom]!.removeValue(forKey: anchorIdTo) {
                node.removeFromParentNode()
            }
        }
        if (isRecursive){
            delLineNode(anchorIdFrom: anchorIdTo, anchorIdTo: anchorIdFrom, isRecursive: false)
        }
    }
        
    public func addAnchorPosition(anchorId: String, vector3: SCNVector3) {
        anchor_positions[anchorId] = vector3
    }
    
    func deleteLinkNodes(anchor: AnchorData) {
        for (link, _) in anchor.links {
            let idLink = getIdByName(link)!
            delLineNode(anchorIdFrom: anchor.anchorId, anchorIdTo: idLink)
        }
    }
    
    
    public func getBatchNum() {
        batch = Int((anchorsSession != nil ? anchorsSession.count : 0) / Globals.numAnchorsToDiscover) + 1
    }
    
    
    public func extractReferencesWithLinks() -> [String] {
        var _ids = [String]()
        var _anchors = Array(anchorsSession.values.filter{ $0.isRef })
        var _ancTemp = _anchors
        for a in _ancTemp {
            _ids.append(a.anchorId)
            (_anchors, _ids) = extractLinks(anchor: a, _anchors: _anchors, _ids: _ids)
        }
        if (_ids.count < anchorsSession.values.count) {
            (_, _ids) = extractLinksRecursively(_anchors: _anchors, _ids: _ids)
        }
        return _ids
    }
    
    
    public func extractReferences(includeLinks: Bool=true) -> [String]{
        var _anchors: [AnchorData]!
        var _ids = [String]()
        /// 1. add first all the "reference" anchors (those anchors from where a user may start a session)
        _anchors = Array(anchorsSession.values.filter{ $0.isRef })
        if (_anchors.isEmpty) {
            _anchors = Array(anchorsSession.values)
        }
        for a in _anchors {
            _ids.append(a.anchorId)
        }
        if (!includeLinks) {
            return _ids
        }
        
        /// 2. add all the associated/linked anchors nearby
        (_, _ids) = extractLinksRecursively(_anchors: _anchors, _ids: _ids)
        return _ids
    }
    
    public func extractLinksRecursively(_anchors: [AnchorData], _ids: [String]) -> ([AnchorData], [String]) {
        var _ids = _ids
        var _anchors = _anchors
        var _ancTemp = _anchors
        for a in _ancTemp {
            (_anchors, _ids) = extractLinks(anchor: a, _anchors: _anchors, _ids: _ids)
        }
        if (_ids.count < anchorsSession.keys.count){
            (_anchors, _ids) = extractLinksRecursively(_anchors: _anchors, _ids: _ids)
        }
        return (_anchors, _ids)
    }
    
    
    func extractLinks(anchor: AnchorData,
                      _anchors: [AnchorData] = [AnchorData](),
                      _ids: [String] = [String]()) -> ([AnchorData], [String]) {
        var _ids = _ids
        var _anchors = _anchors
        let links = getLinks(anchorId: anchor.anchorId)
        for link in links {
            if (!_ids.contains(link)) {
                _ids.append(link)
                _anchors.append(anchorsSession[link]!)
            }
        }
        return (_anchors, _ids)
    }
    
    
    public func distanceToAnchors(_anchorId: String, anchorVisuals: [String: AnchorVisual], updatedDistances: [String: [String: [String: Float]]]) -> [String: [String: [String: Float]]] {
        var updatedDistances = updatedDistances
        
        if let currentAnchor = anchorVisuals[_anchorId] {
            for (avAnchorId, visual) in anchorVisuals {
                if (avAnchorId != currentAnchor.identifier) {
                    let (distance, altitude) = Utils.getDistance(node1: currentAnchor.node!, node2: visual.node!)
                    distancesMatrix[_anchorId, default: [String: [String: Float]]()][avAnchorId] = ["distance": distance, "altitude": altitude]
                    distancesMatrix[avAnchorId, default: [String: [String: Float]]()][_anchorId] = ["distance": distance, "altitude": altitude * -1]
                    updatedDistances[_anchorId, default: [String: [String: Float]]()][avAnchorId] = ["distance": distance, "altitude": altitude]
                    updatedDistances[avAnchorId, default: [String: [String: Float]]()][_anchorId] = ["distance": distance, "altitude": altitude * -1]
                    
                    //                var pos1 = currentAnchor.node!.worldPosition
                    //                var pos2 = visual.node!.worldPosition
                    //                let n2 = getNameById(avAnchorId)
                    //                print(">>>> world position (second node): \(pos2). id: \(n2)")
                    //                print(">>>> 1. delta from \(n1) to \(n2) in x: \(pos1.x-pos2.x), y: \(pos1.y-pos2.y), and z: \(pos1.z-pos2.z)")
                    //                //print(">>>> 1. delta from \(avAnchorId) to \(_anchorId) in x: \(pos2.x-pos1.x), y: \(pos2.y-pos1.y), and z: \(pos2.z-pos1.z)")
                    //
                    //                let secondNodePosition = visual.node!.presentation.position
                    //                let convertedPosition = visual.node!.convertPosition(secondNodePosition, to: currentAnchor.node!)
                    //                var newNode = visual.node!.clone()
                    //                newNode.position = convertedPosition
                    //                pos2 = newNode.worldPosition
                    //                print(">>>> world position (third node): \(pos2). id: \(n2)")
                    //                print(">>>> 2. delta from \(n1) to \(n2) in x: \(pos1.x-pos2.x), y: \(pos1.y-pos2.y), and z: \(pos1.z-pos2.z)")
                    //                //print(">>>> 2. delta from \(avAnchorId) to \(_anchorId) in x: \(pos2.x-pos1.x), y: \(pos2.y-pos1.y), and z: \(pos2.z-pos1.z)")
                    //
                    //                print(">>>> =====================================================================")
                }
            }
        }
        return updatedDistances
    }
    
    public func updateDistanceMatrix() {
        /// remove unnecessary distances to anchors that were deleted
        var newDistMatrix = [String: [String: [String: Float]]]()
        let anchorIds = getAnchorIds()
        for (anchor1, anchors) in distancesMatrix {
            if (anchorIds.contains(anchor1)){
                for anchor2 in anchors.keys {
                    if (anchorIds.contains(anchor2)){
                        let distance = distancesMatrix[anchor1]![anchor2]!
                        newDistMatrix[anchor1, default: [String: [String: Float]]()][anchor2] = distance
                        newDistMatrix[anchor2, default: [String: [String: Float]]()][anchor1] = distance
                    }
                }
            }
        }
        distancesMatrix = newDistMatrix
    }
    
    public func isNewSession() -> Bool {
        return sessionId == Globals.newSession || anchorsSession.isEmpty
    }
    
    public func getPostion(positionInPath: Int) -> SCNVector3? {
        let _anchorId = positionInPath < path.count ? path[positionInPath].anchorId : nil
        return _anchorId != nil ? anchor_positions[_anchorId!] : nil
    }                
}


