//
//  PathData.swift
//  prototype3
//
//  Created by Oscar Romero on 12/23/22.
//

import Foundation
import OrderedCollections


public class PathData: Codable {
    var path: [String: [AnchorData]]!
    var anchors: OrderedDictionary<String, AnchorData>!
    
    
    public static func map(_ dictionary: [String: Any]) -> PathData? {
        let pathData = PathData()        
        pathData.path = [String: [AnchorData]]()
        for (_path, _anchors) in (dictionary["path"] as! [String: [[String: Any]]]) {
            if (!pathData.path.keys.contains(_path)) {
                pathData.path[_path] = [AnchorData]()
            }
            for _anchor in _anchors {
                pathData.path[_path]?.append(AnchorData.map(_anchor)!)
            }
        }
        pathData.anchors = OrderedDictionary<String, AnchorData>()
        for (_anchorId, _anchor) in (dictionary["anchors"] as! [String: [String: Any]]){
            pathData.anchors[_anchorId] = AnchorData.map(_anchor)!
        }
        return pathData
    }
}
