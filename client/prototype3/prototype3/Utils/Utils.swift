//
//  Utils.swift
//  prototype3
//
//  Created by Oscar Romero on 5/20/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import Foundation
import OrderedCollections
import AnyCodable

// This class contains utility functions that can be
// accessed globally acroos the project

public class Utils{

    // MARK: - HTPP UTILITIES
    
    struct Host {
        var scheme: String
        var host: String
        var path: String
        var port: Int
    }

    static var hosts: [String: Host] = [
        // TODO: when connecting directly to bigfoot, you need to open the ports with ufw
        //"woz": Host(scheme: "http", host: "128.2.176.158", path: "", port: Int(Bundle.main.infoDictionary?["PortWoZ"] as! String) ?? 0),
        //"conv": Host(scheme: "http", host: "128.2.176.158", path: "", port: Int(Bundle.main.infoDictionary?["PortConv"] as! String) ?? 0)
        "woz": Host(scheme: "https", host: "bridge.apt.ri.cmu.edu", path: "ar-woz-server", port: 0),
        "conv": Host(scheme: "https", host: "bridge.apt.ri.cmu.edu", path: "ar-conv-server", port: 0)
    ]
    
    
    static func buildRequest(host: String,
                             path: String,
                             postString: [String: String],
                             method: String="GET") -> URLRequest{
        
        var components = URLComponents()
        components.scheme = hosts[host]!.scheme
        components.host = hosts[host]!.host
        components.path = "/\(hosts[host]!.path)/\(path)"
        if (hosts[host]!.port != 0) {
            components.port = hosts[host]!.port
        }
        components.queryItems = postString.map{ URLQueryItem(name: $0.key, value: $0.value) }
                        
        let url = components.url
        guard let requestUrl = url else { fatalError() }
        var request = URLRequest(url: requestUrl)
        request.httpMethod = method
        return request
    }

    
    /// source: https://www.advancedswift.com/a-guide-to-urls-in-swift/
    public static func makeRequest(host: String,
                                   path: String,
                                   postString: [String: String],
                                   doSync: Bool) -> String {
                
        var request = buildRequest(host: host,
                                   path: path,
                                   postString: postString)
        let semaphore: DispatchSemaphore = DispatchSemaphore(value: 0)
        var result = ""
        let task = URLSession.shared.dataTask(with: request) { (data, response, error) in
            if let error = error {
                print("Error took place \(error)")
                return
            }
            if doSync {
                if let data = data {
                    result = String(data: data, encoding: .utf8)!
                    semaphore.signal()
                }
            }
        }
        task.resume()
        if doSync {
            semaphore.wait()
        }
        return result
    }


    public static func makeRequest(host: String,
                                   path: String,
                                   postString: [String: String],
                                   doTTS: Bool,
                                   isRecursive: Bool,
                                   speech: SpeechController) {
                
        var request = buildRequest(host: host,
                                   path: path,
                                   postString: postString)
        request.timeoutInterval = TimeInterval(60 * 5)
        
        var result = ""
        let task = URLSession.shared.dataTask(with: request) { (data, response, error) in
            if let error = error {
                print("Error took place \(error)")
                return
            }
                        
            if let data = data {
                result = String(data: data, encoding: .utf8)!
                if (doTTS && result != ""){
                    while speech.isRecording(){
                        Thread.sleep(forTimeInterval: 1)
                    }
                    speech.processTextToSpeech(text: result)
                }
                if (isRecursive){                
                    makeRequest(host: host,
                                path: path,
                                postString: postString,
                                doTTS: doTTS,
                                isRecursive: isRecursive,
                                speech: speech)
                }
            }
        }
        task.resume()
    }
    
    
    public static func createRequestImage(image: UIImage, path: String, question: String="") -> URLRequest? {
        guard let imageData = image.jpegData(compressionQuality: 0.5) else {  // 0.5
            // Handle error if unable to convert image to data
            return nil
        }
        
        let uuid = UIDevice.current.identifierForVendor!.uuidString
        var request = buildRequest(host: Globals.conv,
                                   path: path,
                                   postString: ["question": question, "uuid": uuid],
                                   method: "POST")
        
        let boundary = UUID().uuidString
        let clrf = "\r\n"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        body.append("--\(boundary)")
        body.append(clrf)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"image.jpg\"")
        body.append(clrf)
        body.append("Content-Type: image/jpeg")
        body.append(clrf)
        body.append(clrf)
        body.append(imageData)
        body.append(clrf)
        body.append("--\(boundary)--")
        body.append(clrf)

        request.httpBody = body
        return request
    }
    
    
    // source: https://medium.com/@johnxavier034/uploading-array-of-images-using-multipart-form-data-in-swift-5d0cf8fc3361
    public static func createRequestImages(images: [UIImage], path: String, question: String="") -> URLRequest? {
        var request = buildRequest(host: Globals.conv,
                                   path: path,
                                   postString: ["question": question],
                                   method: "POST")
        
        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let mimeType = "image/jpg"
        
        var body = Data()
        let boundaryPrefix = " — \(boundary)\r\n"
        
        var dataArray = [Data]()
            for (index,image) in images.enumerated(){
                if let data = image.jpegData(compressionQuality: 0.5){
                    dataArray.append(data)
            }
        }
             
        var filename = String()
        for (index,data) in dataArray.enumerated(){
            filename = "image\(index)"
            body.append(boundaryPrefix)
            body.append("Content-Disposition: form-data; name=\"file[]\"; filename=\"\(filename)\"\r\n")
            body.append("Content-Type: \(mimeType)\r\n\r\n")
            body.append(data)
            body.append("\r\n")
        }
        body.append(" — ".appending(boundary.appending(" — ")))                
        
        request.httpBody = body
        return request
    }


    // MARK: - JSON UTILITIES

    public static func fromJsonToDict(text: String) -> [String: AnyObject]?{
        if let data = text.data(using: .utf8) {
            do {                
                return try JSONSerialization.jsonObject(with: data, options: []) as? [String: AnyObject]
            } catch {
                print(error.localizedDescription)
            }
        }
        return nil
    }
    
    
    public static func fromJsonToList(_ text: String) -> [String]? {
        if let data = text.data(using: .utf8) {
            do {
                return try JSONSerialization.jsonObject(with: data, options: []) as? [String]
            } catch {
                print(error.localizedDescription)
            }
        }
        return [String]()
    }
        
    
    public static func fromJsonToAnchor(jsonString: String) -> AnchorData? {
        if let dataFromJsonString = jsonString.data(using: .utf8) {
            do {
                return try JSONDecoder().decode(AnchorData.self, from: dataFromJsonString)
            } catch {
                print(error.localizedDescription)
            }
        }
        return nil
    }
    
    public static func fromJsonToPath(jsonString: String) -> PathData? {
        if let dataFromJsonString = jsonString.data(using: .utf8) {
            do {                
                return try JSONDecoder().decode(PathData.self, from: dataFromJsonString)
            } catch {
                print(error.localizedDescription)
            }
        }
        return nil
    }

    public static func worldInfoToJSONString(worldInfo: WorldModel) throws -> String {
        let encoder = JSONEncoder()
        let json = try encoder.encode(worldInfo)
        let encodedWM = String(data: json, encoding: .utf8)!
        return encodedWM
    }
    
    public static func toJsonEncodable(_ obj: Encodable) throws -> String {
        let encoder = JSONEncoder()
        let json = try encoder.encode(obj)
        let encoded = String(data: json, encoding: .utf8)!
        return encoded
    }
    
    public static func toJSONString(_ obj: Any ) throws -> String {
        let encoder = JSONEncoder()
        let json = try obj is [String: String] ?
            encoder.encode(obj as! [String: String]) :
            obj is [String: Float] ?
            encoder.encode(obj as! [String: Float]) :
            encoder.encode(obj as! [String: [String: Float]])
        let encoded = String(data: json, encoding: .utf8)!
        return encoded
    }
    
    public static func toJsonString(_ obj: Encodable) throws -> String {
        let encoder = JSONEncoder()
        let json = try obj is AnchorData ?
                encoder.encode(obj as! AnchorData) :
                obj is [String: AnchorData] ?
                encoder.encode(obj as! [String: AnchorData]) :
                encoder.encode(obj as! SessionData)
        let jsonString = String(data: json, encoding: .utf8)!
        return jsonString
    }
    
    public static func toJsonAnyEncodable(_ obj: AnyObject) throws -> String {
        /// source: https://github.com/Flight-School/AnyCodable
        let encoder = JSONEncoder()
        let json = try encoder.encode(AnyEncodable(obj))
        return String(data: json, encoding: .utf8)!
    }
    
    
    public static func fromJsonAnyEncodable<T: Codable>(_ json: String) throws -> T? {
        let decoder = JSONDecoder()
        let obj = try decoder.decode(T.self, from: json.data(using: .utf8)!)
        return obj
    }
    
    
    public static func fromLocalJsonFile<T: Codable>(forName name: String) -> T? {
        /// source: https://www.hackingwithswift.com/books/ios-swiftui/using-generics-to-load-any-kind-of-codable-data
        do {
            if let filePath = Bundle.main.path(forResource: name, ofType: "json") {
                let fileUrl = URL(fileURLWithPath: filePath)
                let data = try Data(contentsOf: fileUrl)
                do {
                    let decodedData = try JSONDecoder().decode(T.self, from: data)
                    return decodedData
                } catch {
                    print("error: \(error)")
                }
                return nil
            }
        } catch {
            print("error: \(error)")
        }
        return nil
    }

    public static func equalWorldModel(WM1: WorldModel, WM2: WorldModel) -> Bool {
        if WM1.count != WM2.count { return false }
        for (anchorId, anchor1) in WM1 {
            if let anchor2 = WM2[anchorId] {
                if anchor1["distance"] != anchor2["distance"] {
                    return false
                } else if anchor1["orientation"] != anchor2["orientation"] {
                    return false
                }
            } else {
                return false
            }
        }
        return true
    }

    // MARK: - SPATIAL UTILITIES

    public static func getOrientation(angle: Int) -> String {
        /// use this method for cmputing the orientation of objects
        /// not for wayfinding and/or orientation of waypoints
        
        var orientation = "INVALID_ANGLE"
        var angle = Float(angle)
        
        /// we need to use different lower and upper bounds for angles
        /// other than the ones used for wayfinding
        let lowerBoundAngle = Float(15)
        let midBoundAngle = Float(60)        
        
        if (angle <= lowerBoundAngle && angle >= -(lowerBoundAngle)) {
            orientation = "in-front"
        }
        else if (angle > lowerBoundAngle && angle <= midBoundAngle) {
            orientation = "slightly-right"
        }
        else if (angle > midBoundAngle && angle <= Globals.upperBoundAngle) {
            orientation = "right"
        }
        else if (angle < -(lowerBoundAngle) && angle >= -(midBoundAngle)) {
            orientation = "slightly-left"
        }
        else if (angle < -(midBoundAngle) && angle >= -(Globals.upperBoundAngle)) {
            orientation = "left"
        }
        else if (angle > Globals.upperBoundAngle) || (angle < -(Globals.upperBoundAngle)) {
            orientation = "back"
        }
        return orientation
    }
    
    public static func convertOrientation(_ orientation: String) -> String {
        switch orientation {
        case "in-front":
            return "in front of you"
        case "slightly-right":
            return "slightly on your right"
        case "right":
            return "on your right"
        case "slightly-left":
            return "slightly on your left"
        case "left":
            return "on your left"
        case "back":
            return "behind you"
        default:
            return "near you"
        }
    }

    public static func dotProduct(_ v1: SCNVector3, _ v2: SCNVector3) -> SCNFloat {
        return (v1.x * v2.x) + (v1.z * v2.z)
    }

    public static func angleBetweenVectors(v1: SCNVector3, v2: SCNVector3) -> SCNFloat {
        //cos(angle) = (A.B)/(|A||B|)
        let cosineAngle = (dotProduct(v1, v2) / (sqrt(dotProduct(v1, v1)) * sqrt(dotProduct(v2, v2))))  // sqrt(dotProduct(v1, v1)) = v1.magnitude        
        return SCNFloat(acos(cosineAngle) * 180 / Float.pi)
    }
    
    public static func getDistOrientation(sceneView: ARSCNView, node: SCNNode) -> (Float, Float, Float) {
        return getDistOrientation(sceneView: sceneView,
                                  anchorCoord: node.worldPosition)
    }


    public static func getDistOrientation(sceneView: ARSCNView, currentAnchorLoc: simd_float4x4) -> (Float, Float, Float) {
        return getDistOrientation(sceneView: sceneView,
                                  anchorCoord: SCNVector3Make(currentAnchorLoc.columns.3.x, currentAnchorLoc.columns.3.y, currentAnchorLoc.columns.3.z))
    }
    
    
    public static func getDistOrientation(sceneView: ARSCNView,
                                          anchorCoord: SCNVector3) -> (Float, Float, Float) {
        let angle = getAngle(anchorCoord: anchorCoord, sceneView: sceneView)
        let distance = getDistance(location: anchorCoord, sceneView: sceneView, dimensions: 2)
        let altitude = getAltitude(sceneView: sceneView, anchorCoord: anchorCoord)
        print("*** distance: \(distance)")
        return (altitude, distance, angle)
    }
    
    public static func getSpatialOrientationText(sceneView: ARSCNView,
                                                 anchorCoord: SCNVector3) -> String {
        let (altitude, distance, angle) = getDistOrientation(sceneView: sceneView, anchorCoord: anchorCoord)
        return "\(convertDistUnits(DistUnit(value: distance, unit: .meters))) " +
                "\(Globals.prefUnit.rawValue) away " +
                "\(convertOrientation(getOrientation(angle: Int(angle))))"        
    }
    
    public static func getAngle(center: SCNVector3, pointA: SCNVector3, pointB: SCNVector3) -> Float{
        /// https://stackoverflow.com/questions/1211212/how-to-calculate-an-angle-from-three-points
        var angle = atan2(pointA.x - center.x, pointA.z - center.z) - atan2(pointB.x - center.x, pointB.z - center.z)
        angle = angle * 180 / Float.pi
        if (angle > 180){ angle += -360 }
        else if (angle < -180){ angle += 360 }
        return angle
    }
        
    public static func getAngle(anchorCoord: SCNVector3, sceneView: ARSCNView) -> Float {
        /// camera's direction vector
        let directionFront = sceneView.pointOfView!.simdWorldFront
        var cameraCoord = sceneView.pointOfView!.worldPosition
        var frontCoord = SCNVector3(cameraCoord.x + directionFront.x, 0.0, cameraCoord.z + directionFront.z)
        
        var temp = false
        if (isWalking(sceneView: sceneView))  {
            /// if angle correction is needed (e.g., when the user is walking) then move the coordinate
            /// X distance in front of the current position and re-compute the angle using the new coordinate
            cameraCoord = extrapolatePoint(cameraCoord, frontCoord, Globals.waypointDistance.value)!
            frontCoord = extrapolatePoint(frontCoord, cameraCoord, Globals.waypointDistance.value * 5)!
            temp = true
        }
        let angle = getAngle(center: cameraCoord, pointA: frontCoord, pointB: anchorCoord)
        print("??? is walking: \(temp). angle: \(String(format: "%.2f", angle))")
        return angle
    }
    
    public static func getDistanceToCenter(_ pos: CGPoint, scene: ARSCNView) -> Float {
        return Float(sqrt(pow(pos.x - scene.center.x, 2) + pow(pos.y - scene.center.y, 2)))
    }
    
    public static func getDistance(x1: Float, y1: Float, x2: Float, y2: Float) -> Float{
        return sqrt(pow((x1-x2), 2) + pow((y1-y2), 2))
    }
    
    public static func getDistance(location: simd_float4x4, sceneView: ARSCNView, dimensions: Int=3) -> Float {
        let anchorCoord = SCNVector3Make(location.columns.3.x, location.columns.3.y, location.columns.3.z)
        return getDistance(location: anchorCoord, sceneView: sceneView)
    }
    
    public static func getDistance(location: SCNVector3?, sceneView: ARSCNView, dimensions: Int=3) -> Float {
        if let location = location {
            let cameraCoord = sceneView.pointOfView!.worldPosition
            let distance = dimensions == 3 ? simd_distance(simd_float3(cameraCoord), simd_float3(location)) : simd_distance(simd_float2(cameraCoord.x, cameraCoord.z), simd_float2(location.x, location.z))
            return distance 
        }
        return Float(10000)
    }
    
    
    public static func convertDistUnits(_ currentDistance: DistUnit) -> Int {
        /// it convertes a given distance in meters into the preferred unit selected by the user
        var dist = Float(0)
        switch Globals.prefUnit {
        case .steps:
            switch currentDistance.unit {
            case .meters:
                dist = currentDistance.value * 1.31
            case .feet:
                dist = currentDistance.value * 0.3048 /* feet to meters */ * 1.31 /* meters to steps */
            case .steps:
                // do nothing
                dist = currentDistance.value
            }
        case .feet:
            switch currentDistance.unit {
            case .meters:
                dist = currentDistance.value * 3.28
            case .feet:
                // do nothing
                dist = currentDistance.value
            case .steps:
                dist = currentDistance.value * 0.763 /* steps to meters */ * 3.28 /* meters to feet */
            }
        case .meters:
            switch currentDistance.unit {
            case .meters:
                // do nothing
                dist = currentDistance.value
            case .feet:
                dist = currentDistance.value * 0.3048
            case .steps:
                dist = currentDistance.value * 0.763
            }
        }
        return Int(dist.rounded(.toNearestOrAwayFromZero))
    }
    
    
    public static func getDistance(node1: SCNNode, node2: SCNNode) -> (Float, Float) {
        let first = node1.worldPosition
        let second = node2.worldPosition
        let altitude = first.y - second.y
        return (simd_distance(simd_float3(first), simd_float3(second)), altitude) //simd_distance(simd_float2(first.x, first.z), simd_float2(second.x, second.z))
    }
    
    public static func getDistance(_ pos1: SCNVector3, _ pos2: SCNVector3) -> Float {
        return simd_distance(simd_float3(pos1), simd_float3(pos2)) //simd_distance(simd_float2(first.x, first.z), simd_float2(second.x, second.z))
    }
        
    public static func getDistance(_ pos1: CGPoint, _ pos2: CGPoint) -> Float {
        return sqrt(pow(Float(pos1.x - pos2.x), 2) + pow(Float(pos1.y - pos2.y), 2))
    }

    public static func extrapolatePoint(_ v1: SCNVector3?, _ v2: SCNVector3?, _ distance: Float) -> SCNVector3? {
        if (v1 == nil || v2 == nil) {
            return nil
        }
        let v1f = simd_float3(v1!)
        let v2f = simd_float3(v2!)
        let totalDistance = simd_distance(v1f, v2f)
        let direction = (v2f - v1f) / totalDistance
        let offset = direction * distance
        let vf = v1f + offset
        return SCNVector3(vf)
    }
    
    public static func getAnchorsInFront(anchorVisuals: [String: SCNNode], sceneView: ARSCNView) -> [String]{
        var ids = [String]()
        for (anchorId, node) in anchorVisuals {
            let (altitude, distance, angle) = getDistOrientation(sceneView: sceneView, node: node)
            let altLing = getAltitude(altitude)
            if (angle <= Globals.lowerBoundAngle && angle >= -(Globals.lowerBoundAngle)
                && distance < Globals.distAnchorInFront.value
                && altLing == .sameAltitude) {
                ids.append(anchorId)
            }
        }
        print("@@ ids: \(ids)")
        return ids
    }
    
    static func getAltitude(_ altitude: Float) -> Globals.Altitude {
        /// it returns a linguistic value for a numeric altitude difference between two nodes (in meters)
        let altResult: Globals.Altitude = altitude >= Globals.altitudeThreshold.value ? .above : altitude <= (Globals.altitudeThreshold.value * -1) ? .below : .sameAltitude
        return altResult
    }
    
    static func getAltitude(sceneView: ARSCNView, anchorCoord: SCNVector3) -> Float {
        /// it computes the difference in altitude (in meters) between the camera position
        /// and the next waypoint/poi position
        let cameraCoord = sceneView.pointOfView!.worldPosition
        return cameraCoord.y - anchorCoord.y
    }
    
    
    // MARK: - FILE UTILITIES
    
    public static func saveImage(image: UIImage, filename: String) {
//        if let data = image.pngData() {
//            let filename = getDocumentsDirectory().appendingPathComponent(filename.hasSuffix(".png") ? filename : "\(filename).png")
//            print("filename: \(filename). == \(filename.absoluteString) == \(filename.absoluteURL)")
//            try data.write(to: filename)
//        }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
    }
    
    
    static func getDocumentsDirectory() -> URL {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        return paths[0]
    }
    
    
    static func createFolder(_ folderName: String, _ controller: UIViewController, includeTimestamp: Bool=false) -> URL {
        let fn = includeTimestamp ? "\(folderName)/\(getTimestamp(format: "YY_MM_dd_HH_mm_SS"))" : folderName
        let fileManager = FileManager.default
        let folderURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!.appendingPathComponent(fn)
        // Create the folder if it doesn't exist
        do {
            if !fileManager.fileExists(atPath: folderURL.path) {
                try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true, attributes: nil)
            }
        } catch {
            GUIHelper.showAlert(message: "Folder \(fn) can't be created by logger", controller: controller)
        }
        return folderURL
    }
    
    // MARK: - MISC UTILITIES
    
    static var priorCoord: SCNVector3?
    static var checkWalkingTime = NSDate()
    static var walKingSpeed = Float(0.0)
    static var firstTimeIsWalking = true
    
    public static func isWalking(sceneView: ARSCNView) -> Bool {
        var isWalking = false
        var cameraCoord = sceneView.pointOfView!.worldPosition
        if (firstTimeIsWalking) {
            priorCoord = cameraCoord
            firstTimeIsWalking = false
        }
        if let pc = priorCoord {
            if (checkWalkingTime.timeIntervalSinceNow <= Globals.timeIntervalWalking) {
                walKingSpeed = getDistance(cameraCoord, pc) // X distance per second (timeIntervalWalking)
                priorCoord = cameraCoord
                checkWalkingTime = NSDate()
            }
            isWalking = walKingSpeed > Globals.walkingDistance.value
        }
        return isWalking
    }
    
    public static func matrixToString(value: matrix_float4x4) -> String {
        return String.init(format: "[[%.3f %.3f %.3f %.3f] [%.3f %.3f %.3f %.3f] [%.3f %.3f %.3f %.3f] [%.3f %.3f %.3f %.3f]]",
                           value.columns.0[0], value.columns.1[0], value.columns.2[0], value.columns.3[0],
                           value.columns.0[1], value.columns.1[1], value.columns.2[1], value.columns.3[1],
                           value.columns.0[2], value.columns.1[2], value.columns.2[2], value.columns.3[2],
                           value.columns.0[3], value.columns.1[3], value.columns.2[3], value.columns.3[3])
    }
    
    public static func fromOrderedToDict(dict: OrderedDictionary<String, AnchorData>) -> [String: AnchorData] {
        var newDict = [String: AnchorData]()
        for (key, val) in dict {
            newDict[key] = val
        }
        return newDict
    }
    
    public static func getTimestamp(format: String="MM/dd/YY HH:mm:SS") -> String {
        let currentDateTime = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter.string(from: currentDateTime)
    }
    
    
    /// source: https://gist.github.com/RuiNelson/82bf91214e3e09222233b1fc04139c86
    static func levenshtein_distance(_ str1: String, _ str2: String) -> Int {
        let count1 = str1.count
        let count2 = str2.count

        guard count1 != 0 else {
            return count2
        }

        guard count2 != 0 else {
            return count1
        }

        let line : [Int]  = Array(repeating: 0, count: count2 + 1)
        var mat : [[Int]] = Array(repeating: line, count: count1 + 1)

        for i in 0...count1 {
            mat[i][0] = i
        }

        for j in 0...count2 {
            mat[0][j] = j
        }

        for j in 1...count2 {
            for i in 1...count1 {
                if str1[i - 1] == str2[j - 1] {
                    mat[i][j] = mat[i - 1][j - 1]       // no operation
                }
                else {
                    let del = mat[i - 1][j] + 1         // deletion
                    let ins = mat[i][j - 1] + 1         // insertion
                    let sub = mat[i - 1][j - 1] + 1     // substitution
                    mat[i][j] = min(min(del, ins), sub)
                }
            }
        }

        return mat[count1][count2]
    }
    
    

    
    // MARK: - UI
    
    public static func addRectangle(_ rectangle: CGRect, to view: UIView, color: UIColor) {
        guard rectangle.isValid() else { return }
        let rectangleView = UIView(frame: rectangle)
        rectangleView.layer.cornerRadius = Globals.rectangleViewCornerRadius
        //rectangleView.alpha = Constants.rectangleViewAlpha
        rectangleView.backgroundColor = color.withAlphaComponent(Globals.rectangleViewAlpha)
        rectangleView.layer.borderWidth = 3
        rectangleView.layer.borderColor = UIColor.black.cgColor
        view.addSubview(rectangleView)
    }
    
    /// It determines how much two bounding boxes overlap. 1.0: total overlap, 0.0: no overlap
    /// Intersectio over Union (IoU)
    /// source: https://stackoverflow.com/questions/25349178/calculating-percentage-of-bounding-box-overlap-for-image-detector-evaluation
    public static func getBoundingBoxesOverlap(bb1: CGRect, bb2: CGRect) -> Float {
        
        // determine the coordinates of the intersection rectangle
        let x_left = max(bb1.minX, bb2.minX)
        let y_top = max(bb1.minY, bb2.minY)
        let x_right = min(bb1.maxX, bb2.maxX)
        let y_bottom = min(bb1.maxY, bb2.maxY)
        
        if x_right < x_left || y_bottom < y_top {
            return Float(0.0)
        }
        
        // if one bounding box is contained inside the other, then they are overlapped
        if (bb1.minX >= bb2.minX && bb1.minY >= bb2.minY && bb1.maxX <= bb2.maxX && bb1.maxY <= bb2.maxY) ||
            (bb2.minX >= bb1.minX && bb2.minY >= bb1.minY && bb2.maxX <= bb1.maxX && bb2.maxY <= bb1.maxY) {
            return Float(1.0)
        }
            
        // The intersection of two axis-aligned bounding boxes is always an
        // axis-aligned bounding box
        let intersection_area = Float(x_right - x_left) * Float(y_bottom - y_top)
        
        // compute the area of both AABBs
        let bb1_area = Float(bb1.maxX - bb1.minX) * Float(bb1.maxY - bb1.minY)
        let bb2_area = Float(bb2.maxX - bb2.minX) * Float(bb2.maxY - bb2.minY)
        
        // compute the intersection over union by taking the intersection
        // area and dividing it by the sum of prediction + ground-truth
        // areas - the interesection area
        let iou = intersection_area / Float(bb1_area + bb2_area - intersection_area)
        return iou
    }
}

extension String {
    /// necessary for Levenshtein distance
    subscript(index: Int) -> Character {
        return self[self.index(self.startIndex, offsetBy: index)]
    }
    
    func ordinal() -> String{
        return self == "1.0" || self == "1"
            ? "first"
            : self == "2.0" || self == "2"
            ? "second"
            : self == "3.0" || self == "3"
            ? "third"
            : self == "4.0" || self == "4"
            ? "fourth"
            : self == "5.0" || self == "5"
            ? "fifth"
            : ["1.5", "2.5", "3.5", "4.5", "5.5"].contains(self)
            ? "landing"
            : self
    }
    
    func replaceSubstring(where connector: String, replacement: String) -> String {
        if let range: Range<String.Index> = self.range(of: connector) {
            let index: Int = self.distance(from: self.startIndex, to: range.lowerBound)
            let endIndex = self.index(self.startIndex, offsetBy: index + connector.count)
            let range: Range<String.Index> = self.startIndex..<endIndex
            return self[range] + replacement
        }
        return self
    }
    
    var isNumber: Bool {
        return self.range(
            of: "^[0-9]*$",
            options: .regularExpression) != nil
    }
    
    func determineArticle() -> String {
        return "aeiouAEIOU".contains(self.first!) ? "an" : "a"
    }

    func cutStr(_ str: String) -> String{
        if (self.contains(str)){
            return String(self[...self.range(of: str)!.lowerBound])
        }
        return self
    }
}


// In order to improve performance, debug messages should only
// be pinrted in debug mode, not in release mode
// source: https://medium.com/macoclock/swift-print-only-in-debug-mode-c571d6173dfa
public func print(_ items: Any...) {
    #if DEBUG
    for item in items {
        Swift.print(item)
    }
    #endif
}

public func print(_ object: Any) {
    if (Globals.isDebuggingOn) {
        #if DEBUG
        Swift.print(object)
        #endif
    }
}
