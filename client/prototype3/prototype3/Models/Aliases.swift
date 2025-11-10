//
//  Aliases.swift
//  prototype3
//
//  Created by Oscar Romero on 3/8/23.
//

import Foundation


// Wayfinding
public typealias WorldModel = [String: [String: String]]

// Text Recognition
public typealias Candidate = (text: String, confidence: Float)
public typealias StringObservation = (lastSeen: Int, count: Int, confidence: Float)

