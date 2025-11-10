// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT license.

class AnchorVisual {
    init() {
        node = nil
        identifier = ""
        cloudAnchor = nil
        localAnchor = nil
    }
    
    var node : SCNNode? = nil
    var identifier : String
    var cloudAnchor : ASACloudSpatialAnchor? = nil
    var localAnchor : ARAnchor? = nil
}

extension AnchorVisual: CustomDebugStringConvertible {
    var debugDescription: String {
        "AnchorVisual. identifier: \(identifier). node: \(node != nil ? String(describing: node!.worldPosition) : "nil")"
    }
}
