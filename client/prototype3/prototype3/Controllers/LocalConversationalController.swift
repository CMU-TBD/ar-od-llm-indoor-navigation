//
//  DummyNLU.swift
//  prototype3
//
//  Created by Oscar Romero on 8/23/22.
//

import Foundation
import NaturalLanguage


struct NLUExamples: Codable {
    var data: [String: [String]]
}

public class LocalConversationalController: ConversationalProxyController {
    
    var examples = [Globals.UserIntent: [String]]()
    let exclude: [Globals.UserIntent] = [
        .reqCheckDoorOpen,
        .reqFindAnotherPath,
        .infConfirmRoute,
        .reqDetectAnchorsAround,
        .reqDetectAnchorsInFront,
        .reqCheckRoomEmpty
    ]
    let exceptions: [String] = [
        "way",
        "front"
    ]
    let tagger = NLTagger(tagSchemes: [.lexicalClass])
    let options: NLTagger.Options = [.omitPunctuation, .omitWhitespace, .omitOther]

    
    override init(speech: SpeechController,
                  object: ObjDetectionMLKitController,
                  wayfinding: WayfindingViewController){
        super.init(speech: speech, object: object, wayfinding: wayfinding)
        
        getData()
        postInit()
    }
         
    
    
    // MARK: - Dialogue System
    
    override func doNLU(_ utterance: String){
        /*
         This is a very basic keyword-based intent recognition module.
         It needs to be replaced with something more robust.
         */
        
        super.doNLU(utterance)
        userUtterance = formatUtterance(utterance)
        if (userIntent == .unknown) {
            print("userUtterance: \(userUtterance)")
            
            if (!processNavUserIntent()) {
                /// Different methods to perform intent recognition
                // matchingNLUMethod()
                // distanceNLUMethod()
                semanticSimilarityNLUMethod()
            }
        } else {
            extractEntity(userIntent, false)
        }
        
        state = .processNewIntent
        print("$$!! userUtterance: \(utterance). intent: \(userIntent)")
        logger.addUserTurn(utterance: utterance,
                           intent: userIntent.rawValue,
                           entity: entity,
                           controller: wayfindingController)
    }
    
    
    func processNavUserIntent() -> Bool {
        /// this method recognizes informative user intents that were
        /// previously initiated by the system. For instance, the system
        /// asks to pick between two paths and the uses responds
        if (prioState == .provideMultiPath) {
            userIntent = .infPath
            processNLU()
            return true
        }
        return false
    }
    
    
    func matchPlaceholder(template: String, example: String) -> String? {
        let regex = try! NSRegularExpression(pattern: "<(.*?)>")
        let templateRange = NSRange(template.startIndex..<template.endIndex, in: template)
        let matches = regex.matches(in: template, range: templateRange)
        
        if let match = matches.first {
            let placeholderRange = match.range(at: 1)
            let placeholderStartIndex = template.index(template.startIndex, offsetBy: placeholderRange.lowerBound)
            let placeholderEndIndex = template.index(template.startIndex, offsetBy: placeholderRange.upperBound)
            let placeholder = String(template[placeholderStartIndex..<placeholderEndIndex])
            
            let exampleRegexPattern = template.replacingOccurrences(of: "<(.*?)>", with: "(.*?)", options: .regularExpression)
            let exampleRegex = try! NSRegularExpression(pattern: exampleRegexPattern)
            let exampleRange = NSRange(example.startIndex..<example.endIndex, in: example)
            
            if let exampleMatch = exampleRegex.firstMatch(in: example, range: exampleRange) {
                let examplePlaceholderRange = exampleMatch.range(at: 1)
                let exampleStartIndex = example.index(example.startIndex, offsetBy: examplePlaceholderRange.lowerBound)
                let exampleEndIndex = example.index(example.startIndex, offsetBy: examplePlaceholderRange.upperBound)
                let matchedPlaceholder = String(example[exampleStartIndex..<exampleEndIndex])
                return matchedPlaceholder
            }
        }
        return nil
    }
    
    func semanticSimilarityNLUMethod() {
        var min = Float(Int.max)
        userIntent = .unknown
        var entityExtracted = false
        if let sentenceEmbedding = NLEmbedding.sentenceEmbedding(for: .english) {
            for (intent, exs) in examples {
                for ex in exs {
                    var uu = userUtterance
                    var example = ""
                    (entityExtracted, uu, example) = extractEntityAsPlaceholder(originalExample: ex, userUtt: uu)
                    let distance = Float(sentenceEmbedding.distance(between: uu, and: example))
                    if (distance < min && distance <= Globals.thresholdSentenceSimilarity) {
                        min = distance
                        userIntent = intent
                    }
                }
            }
        }
        processNLU(entityExtracted)
    }
    
    
    func distanceNLUMethod() {
        computeCloserIntent()
        processNLU()
    }
    
    
    func matchingNLUMethod(){
        userIntent = .unknown
        for intent in Globals.UserIntent.allCases {
            if (matchUserIntent(intent)){
                userIntent = intent
                break
            }
        }
        
        if (userIntent != .unknown) {
            processNLU()
        } else {
            if (userUtterance.split(separator: " ").contains("read")) {
                userIntent = .reqRecognizeAllText
            }
            else{
                computeCloserIntent()
            }
        }
    }
    
    
    func computeCloserIntent() {
        var min = Int.max
        var maxCount = 0
        for (intent, exs) in examples {
            for ex in exs {
                let dis = userUtterance.contains(ex) ? 0 : Utils.levenshtein_distance(ex, userUtterance)
                if (dis < min) {
                    min = dis
                    userIntent = intent
                }
                if (ex.count > maxCount) {
                    maxCount = ex.count
                }
            }
        }
        /// make sure that the inferred intent is within
        /// certain threshold
        if (Float(min) > Float(maxCount)*0.5) {
            userIntent = .unknown
        }
    }
    
    
    func processNLU(_ entityExtracted: Bool=false) {
        switch userIntent {
        case .unknown,
                .reqCheckDoorOpen,
                .reqFindAnotherPath,                
                .reqDetectAround,
                .reqDetectInFront,
                .reqCheckRoomEmpty,
                .infConfirmRoute,
                .reqDetectAnchorsAround,
                .reqDetectAnchorsInFront,
                .reqRecognizeAllText,
                .reqRepeatInstruction,
                .reqRelocate,
                .reqLost,
                .reqCheckChairEmpty,
                .reqSceneUnderstanding,
                .reqDescribeSurroundings,
                .reqStopDescription:
            return
            
        case .infDestination,
                .infPath,
                .reqDistanceToObj,
                .reqObjPosition,
                .reqRecognizeSpecificText,
                .reqEcholocation,
                .reqAnchorInfo,
                .reqFindPointsOfInterest:
            extractEntity(userIntent, entityExtracted)
            break
            
        case .reqSearchInFront, .reqSearchAround:
            userIntent = userUtterance.contains("in front") ? .reqSearchInFront : .reqSearchAround
            extractEntity(userIntent, entityExtracted)
            entity = entity
                .replacingOccurrences(of: "in front of me", with: "")
                .replacingOccurrences(of: "around me", with: "")
                .replacingOccurrences(of: "in front of", with: "")
                .replacingOccurrences(of: "around", with: "")
                .trimmingCharacters(in: CharacterSet.whitespaces)
        }
    }
    
    
    
    override func doDM() {
        super.doDM()
    }
    
    
    override func doNLG(priority: Globals.Priority) {
        super.doNLG(priority: priority)
        if (!sysUtterance.isEmpty) {
            addLog()
        }
    }
    
    
    func matchUserIntent(_ intent: Globals.UserIntent) -> Bool {
        for example in examples[intent] ?? [String]() {
            if (userUtterance.contains(example)) { return true }
        }
        return false
    }
    
    func doNLPTag(_ utterance: String) -> ([(pos: NLTag, token: String)], String) {
        var posList = [(pos: NLTag, token: String)]()
        tagger.string = utterance
        tagger.enumerateTags(in: utterance.startIndex..<utterance.endIndex, unit: .word, scheme: .lexicalClass, options: options) {
            tag, tokenRange in
            if let tag = tag {
                posList.append((tag, String(utterance[tokenRange])))
            }
            return true
        }
        posList = posList.reversed()
        var ent = entity
        for idx in 0..<posList.count {
            if(posList[idx].pos == .noun && !exceptions.contains(posList[idx].token)) {
                if (idx+1 < posList.count && (posList[idx+1].pos == .adjective ||               // adjective + noun (large kitchen)
                                              posList[idx+1].pos == .noun)) {                   // noun + noun (conference room)
                    ent = "\(posList[idx+1].token) \(posList[idx].token)"
                } else if (idx > 0 && posList[idx-1].pos == .number) {                          // noun + number (office 1234)
                    ent = "\(posList[idx].token) \(posList[idx-1].token)"
                } else {
                    ent = posList[idx].token                                                 // noun (chair)
                }
                break
            }
        }
        return (posList, ent)
    }
    
    func extractEntityAsPlaceholder(originalExample: String, userUtt: String) -> (Bool, String, String) {
        let (ex, removed) = removePlaceholderUtterance(originalExample)
        var uu = userUtt
        if (removed) {
            if let matchedPlaceholder = matchPlaceholder(template: originalExample, example: userUtterance) {
                uu = userUtterance.replacingOccurrences(of: matchedPlaceholder, with: "")
                entity = matchedPlaceholder
                return (true, uu, ex)
            }
        }
        return (false, uu, ex)
    }
    
    func extractEntity(_ intent: Globals.UserIntent, _ entityExtracted: Bool) {
        if (entityExtracted && !entity.isEmpty) {
            return
        }
        
        let useLocalPOSTag = true  // if false, it uses POSTag on server (spacy)
        if (intent == .reqEcholocation) {
            userUtterance = userUtterance
                .replacingOccurrences(of: "echo locate", with: "")
                .replacingOccurrences(of: "echolocate", with: "")
                .replacingOccurrences(of: "echo-locate", with: "")
                .replacingOccurrences(of: "eco locate", with: "")
                .replacingOccurrences(of: " the ", with: "")
                .replacingOccurrences(of: " a ", with: "")
                .replacingOccurrences(of: " an ", with: "")
        }
        
        if (useLocalPOSTag) {
            entity = userUtterance
            for example in examples[intent] ?? [String]() {
                entity = entity.replacingOccurrences(of: example, with: "")
            }
            entity = entity.trimmingCharacters(in: CharacterSet.whitespaces)
            
            var (posList, ent) = doNLPTag(userUtterance)
            entity = ent
            if (entity.isEmpty) {
                if (userIntent == .reqEcholocation && posList.count > 0) {
                    entity = posList[0].token
                } else {
                    entity = userUtterance
                }
            }
        } else {
            let results = Utils.makeRequest(host: Globals.conv,
                                            path: "do-postag",
                                            postString: ["utterance": userUtterance],
                                            doSync: true)
            do {
                if let posList: [[String]] = try Utils.fromJsonAnyEncodable(results) {
                    for idx in 0..<posList.count {
                        if(posList[idx][1] == "NOUN" && !exceptions.contains(posList[idx][0])) {
                            if (idx+1 < posList.count && (posList[idx+1][1] == "ADJ" ||               // adjective + noun (large kitchen)
                                                          posList[idx+1][1] == "NOUN")) {                   // noun + noun (conference room)
                                entity = "\(posList[idx+1][0]) \(posList[idx][0])"
                            } else if (idx > 0 && posList[idx-1][1] == "NUM") {                          // noun + number (office 1234)
                                entity = "\(posList[idx][0]) \(posList[idx-1][0])"
                            } else {
                                entity = posList[idx][0]                                                 // noun (chair)
                            }
                            break
                        }
                    }
                    if (entity.isEmpty) {
                        if (userIntent == .reqEcholocation && posList.count > 0) {
                            entity = posList[0][0]
                        } else {
                            entity = userUtterance
                        }
                    }
                }
            } catch {
                // TODO
            }
        }
    }
    
    
    
    
    // MARK: - Helpers
    
    func getData() {
        var mappings = [String: Globals.UserIntent]()
        Globals.UserIntent.allCases.forEach{ mappings[$0.rawValue] = $0 }
        mappings = mappings.filter({ !exclude.contains($0.value) })
        
        //if let data =  Utils.fromLocalJsonFile(forName: "nlu_examples.json"){
    
        let data: String =  Utils.makeRequest(host: Globals.conv,
                                              path: "get-nlu-examples",
                                              postString: [:],
                                              doSync: true)
        do {
            if let dataExamples: NLUExamples = try Utils.fromJsonAnyEncodable(data) {
                for (it, exs) in dataExamples.data {
                    if let intent = mappings[it] {
                        examples[intent] = [String]()
                        for ex in exs {
                            examples[intent]!.append(formatUtterance(ex))
                        }
                    }
                }
            }
        } catch {
            GUIHelper.showAlert(message: "NLU examples cannot be encoded to json",
                                controller: wayfindingController)
        }
    }
    
    
    func formatUtterance(_ utterance: String) -> String {
        return FillerWords.removeFillerWords(
            utterance.lowercased()
                .replacingOccurrences(of: "coffee maker", with: "coffee"))
    }
    
    
    func addLog(){
        var entry = [String: AnyObject]()
        entry["speaker"] = "SYSTEM" as AnyObject
        entry["utterance"] = sysUtterance as AnyObject
        entry["intent"] = systemIntent.rawValue  as AnyObject
        entry["slots"] = slots  as AnyObject
        entry["type"] = "conversation" as AnyObject
        var detection = [String: AnyObject]()
        var detObjects = [[String: AnyObject]]()
        for object in taskController.objDetController.detectedObjects.values {
            var obj = [String: AnyObject]()
            obj["mainLabel"] = object["mainLabel"] as AnyObject
            obj["labels"] = object["simple-labels"] as AnyObject
            detObjects.append(obj)
        }
        detection["objects"] = detObjects as AnyObject
        detection["text"] = [String: AnyObject]() as AnyObject
        entry["detection"] = detection as AnyObject
        LoggerConv.getInstance().addSystemTurn(turn: entry as AnyObject,
                                               controller: wayfindingController)
    }
    
    func removePlaceholderUtterance(_ example: String) -> (String, Bool) {
        let ex = example.replacingOccurrences(of: "<destination>", with: "")
            .replacingOccurrences(of: "<object>", with: "")
            .replacingOccurrences(of: "<room>", with: "")
            .replacingOccurrences(of: "<sentence>", with: "")
            .replacingOccurrences(of: "<anchor>", with: "")
        return (ex, ex != example)
    }
        
}

