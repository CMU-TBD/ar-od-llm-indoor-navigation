//
//  FillerWords.swift
//  prototype3
//
//  Created by Oscar Romero on 3/3/23.
//

import Foundation

// This class remove unnecessary/irrelevant words from
// utterances to improve NLP. FillerWords is used only when the
// offline conversational method is used, it is not required
// when using LLMs

public class FillerWords {
    static let fillerWords = [
        "um",
        "ah",
        "er",
        "uh",
        "like",
        "well",
        "you know",
        "actually",
        "basically",
        "essentially",
        "honestly",
        "honestly speaking",
        "to be honest",
        "frankly",
        "in my opinion",
        "personally",
        "i mean",
        "so",
        "anyway",
        "anyhow",
        "right",
        "okay",
        "alright",
        "sure",
        "definitely",
        "absolutely",
        "indeed",
        "really",
        "very",
        "quite",
        "rather",
        "just",
        "only",
        "simply",
        "merely",
        "apparently",
        "obviously",
        "apparently",
        "technically",
        "literally",
        "honestly",
        "seriously",
        "honestly",
        "i guess",
        "i suppose",
        "perhaps",
        "maybe",
        "possibly",
        "potentially",
        "hopefully",
        //"the",
        //"a",
        //"an",
        //"this",
        //"that",
        //"these",
        //"those",
        //"some",
        //"many",
        //"much",
        //"few",
        //"little",
        //"several",
        //"any",
        //"all",
        //"both",
        //"either",
        //"neither",
        //"each",
        //"every",
        //"most",
        //"more",
        //"less",
        //"enough",
        //"such"
    ]

    
    static func removeFillerWords(_ utterance: String) -> String {
        //let words = utterance.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }    // this removes any special character
        let words = utterance.lowercased().components(separatedBy: CharacterSet.whitespaces).filter { !$0.isEmpty }
        let filteredWords = words.filter { !fillerWords.contains($0) }        
        return filteredWords.joined(separator: " ")
    }
    
    
}
