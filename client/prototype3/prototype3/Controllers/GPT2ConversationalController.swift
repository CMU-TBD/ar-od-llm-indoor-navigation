//
//  GPT2ConversationalController.swift
//  prototype3
//
//  Created by Oscar Romero on 3/10/23.
//

import Foundation

class GPT2ConversationalController : ConversationalProxyController {
    
    var userIntents = [String: Globals.UserIntent]()
    var systemIntents = [String: Globals.UserIntent]()
        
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
                                                path: "process-nlu",
                                                postString: ["utterance": self.userUtterance,
                                                             "conversation": self.logger.getConversationId()],
                                                doSync: true)
                let resultsDict = Utils.fromJsonToDict(text: results)
                self.userIntent = self.userIntents[resultsDict!["userIntent"]! as! String]!
                self.entity = (resultsDict!["entity"]! as! String)
            }
            self.state = .processNewIntent
            print("$$!! userUtterance: \(utterance). intent: \(self.userIntent)")
        }
    }
    
    override func doDM() {
        super.doDM()
    }
    
    override func doNLG(priority: Globals.Priority) {
        super.doNLG(priority: priority)
    }
    
    
}
