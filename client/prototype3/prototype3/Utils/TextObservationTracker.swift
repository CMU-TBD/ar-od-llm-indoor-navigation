//
//  StringTracker.swift
//  prototype3
//
//  Created by Oscar Romero on 2/28/23.
//

import Foundation
import OrderedCollections

// This class observes the recognized text for an
// interval of time. Since recognition may retrieve
// different values over time, we need to retrieve the most
// stable text (i.e., the text the repeats consistently
// over time).

class TextObservationTracker {
    var frameIndex: Int = 0
    var highestConfidence: Float = 0.0
    /// if true it returns the most observed text instances (e.g., search a text),
    /// otherwise it returns whatever is observed at <iterationsToStableText>
    var useStableRecognition = true
        
    
    // The dictionary of seen strings, used to get stable recognition before
    // uttering anything.
    var seenStrings = [OrderedDictionary<String, StringObservation>]()
    
    func incrementFrame() {
        frameIndex += 1
    }
    
    func logFrame(candidates: [Candidate]) {
        if (useStableRecognition || frameIndex == Globals.iterationsToStableText) {
            for (idx, candidate) in candidates.enumerated() {
                if (seenStrings.count <= idx) {
                    seenStrings.append(OrderedDictionary<String, StringObservation>())
                }
                if seenStrings[idx][candidate.text] == nil {
                    seenStrings[idx][candidate.text] = (lastSeen: 0, count: -1, confidence: candidate.confidence)
                }
                seenStrings[idx][candidate.text]?.lastSeen = frameIndex
                seenStrings[idx][candidate.text]?.count += 1
                if (candidate.confidence > seenStrings[idx][candidate.text]!.confidence) {
                    seenStrings[idx][candidate.text]!.confidence = candidate.confidence
                }                
                highestConfidence = max(highestConfidence, candidate.confidence)                
            }
        }
    }
    
    func getStableText(_ textToBeRecognized: String) -> (Bool, [String]) {
        if (textToBeRecognized.isEmpty) {
            return getStableTextNoMatch()
        }
        return getStableTextMatch(textToBeRecognized)
    }
        
        
    func getStableTextNoMatch() -> (Bool, [String]) {
        var texts = OrderedDictionary<String, Int>()
        var flagGetStable = false
        if frameIndex == Globals.iterationsToStableText {
            flagGetStable = true
            if (highestConfidence >= Globals.textRecognitionThreshold) {
                for obs in seenStrings {
                    var max = -1
                    var text = ""
                    for (key, value) in obs {
                        if (value.count > max) {
                            max = value.count
                            text = key
                        }
                    }
                    if (!text.isEmpty && (!texts.keys.contains(text) || texts[text]! < max)) {
                        texts[text] = max
                        print("@## candidate: \(text). \(max)")
                    }
                }
            }
            print("!^^ seenStrings: \(seenStrings)")
            reset()
        }
        print("+@@ texts: \(texts)")
        return (flagGetStable, Array(texts.keys))
    }
    
    func getStableTextMatch(_ textToBeRecognized: String) -> (Bool, [String]) {
        var texts = OrderedDictionary<String, StringObservation>()
        var results = [String]()
        var flagGetStable = false
        if frameIndex == Globals.iterationsToStableText {
            flagGetStable = true
            /// step 1:
            /// search for the text on each column and return the one with higher counts.
            /// If all counts are 0, return the last column (the most recently observed one)
            for obs in seenStrings {
                var winnerText = ""
                var observation = (lastSeen: 0, count: -1, confidence: Float(0.0))
                
                for (text, stats) in obs.reversed() {
                    if (text.lowercased().contains(textToBeRecognized.lowercased()) &&
                        (stats.count > observation.count || stats.confidence > observation.confidence)) {
                        observation.count = stats.count
                        observation.confidence = stats.confidence
                        winnerText = text
                    }
                }
                if (!winnerText.isEmpty &&
                    (!texts.keys.contains(winnerText) ||
                     observation.count > texts[winnerText]!.count ||
                     observation.confidence > texts[winnerText]!.confidence)) {
                    texts[winnerText] = observation
                }
            }
                    
            
            /// step 2:
            /// Remove redundant instances by computing the similarity distance
            var added = [Int]()
            for (idx1, obs1) in texts.enumerated() {
                var candidates = [idx1: obs1.key]
                var longest = obs1.key.count
                var idxLongest = idx1
                for (idx2, obs2) in texts.enumerated() {
                    if (idx1 != idx2) {
                        if (obs2.key.contains(obs1.key) ||
                            Float(Utils.levenshtein_distance(obs1.key, obs2.key)) <= Float(obs1.key.count)/Globals.percTextSimilarity){
                            candidates[idx2] = obs2.key
                            if (obs2.key.count > longest){
                                longest = obs2.key.count
                                idxLongest = idx2
                            }
                        }
                    }
                }
                for (idx, cand) in candidates {
                    if (idx == idxLongest) {
                        if (!added.contains(idx)) {
                            added.append(idx)
                        }
                    } else if(added.contains(idx)){
                        /// remove it from added
                        added = added.filter{ $0 != idx }
                    }
                }
            }
            for (idx, ele) in texts.enumerated() {
                if (added.contains(idx)) {
                    results.append(ele.key)
                }
            }
            reset()
        }
        return (flagGetStable, results)
    }
    
    func reset() {
        seenStrings.removeAll()
        frameIndex = 0
        highestConfidence = 0.0
    }
}
