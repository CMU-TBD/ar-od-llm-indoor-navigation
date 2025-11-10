//
//  Session.swift
//  prototype3
//
//  Created by Oscar Romero on 4/4/24.
//

import Foundation

class SessionController {
    
    var interactionMode = Globals.InteractionMode.none
    private static var instance : SessionController?
    
    private init() {        
    }
    
    static func getInstance() -> SessionController {
        if (instance == nil) {
            instance = SessionController()
        }
        return instance!
    }
    
    func reset(){
        interactionMode = Globals.InteractionMode.none
    }
}
