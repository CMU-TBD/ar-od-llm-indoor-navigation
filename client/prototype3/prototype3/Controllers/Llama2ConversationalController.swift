//
//  Llama2ConversationalController.swift
//  prototype3
//
//  Created by Oscar Romero on 1/19/24.
//

import Foundation


class Llama2ConversationalController : ConversationalProxyController {
    
    var userIntents = [String: Globals.UserIntent]()
    var systemIntents = [String: Globals.UserIntent]()
    var anchorController = AnchorController.getInstance()
    var previousIntent = Globals.UserIntent.unknown
    var previousEntity = ""
    
        
    override init(speech: SpeechController,
                  object: ObjDetectionMLKitController,
                  wayfinding: WayfindingViewController){
        super.init(speech: speech, object: object, wayfinding: wayfinding)
        postInit()
        
        /// we need these dictionaries for mapping strings from Python
        /// onto the corresponding enum
        userIntents = Globals.UserIntent.allCases.reduce(into: [String: Globals.UserIntent]()) {
            $0[$1.rawValue] = $1
        }
    }
         
    
    override func doNLU(_ utterance: String) {
        userUtterance = utterance
        coreWorkflowQueue.async {
            super.doNLU(utterance)
            if (self.userIntent == .unknown){
                let results = Utils.makeRequest(host: Globals.conv,
                                                path: "process-nlu-mistral",
                                                postString: ["utterance": self.userUtterance,
                                                             "conversation": self.logger.getConversationId()],
                                                doSync: true)
                let resultsDict = Utils.fromJsonToDict(text: results)
                self.previousIntent = self.userIntent
                self.previousEntity = self.entity
                self.userIntent = self.userIntents[resultsDict!["user_intent"]! as! String]!
                self.entity = (resultsDict!["extracted_entity"]! as! String)
                //            self.sysUtterance = (resultsDict!["sys_utterance"]! as! String)
            }
            self.state = .processNewIntent
            print("$$!! userUtterance: \(utterance). intent: \(self.userIntent)")
        }
    }
    
    override func doDM() {
        if (self.userIntent != Globals.UserIntent.reqAnchorInfo) {
            super.doDM()
        } else {
            self.systemIntent = Globals.SystemIntent.utterAnchorInfo
        }
    }
    
    override func doNLG(priority: Globals.Priority) {
        if (self.userIntent != Globals.UserIntent.reqAnchorInfo) {
            super.doNLG(priority: priority)
        } else {
            if (!sysUtterance.isEmpty) {
                wayfindingController.outputMessage(message: sysUtterance, priority: priority)
            }
            systemIntent = .unknown
            print("<<>> systemIntent = .unknown (Llama2)")
        }
        if (!userUtterance.isEmpty) {
            // TODO:
            
        }
    }
    
}
