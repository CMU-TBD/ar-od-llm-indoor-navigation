//
//  Queues.swift
//  prototype3
//
//  Created by Oscar Romero on 5/11/23.
//

import Foundation



// We define a few subsystem queues that can be
// accessed globally. You should create very few,
// long-lived, well-defined queues. These queues
// should be seen as execution contexts in your
// program (gui, background work, ...) that
// benefit from executing in parallel.
// source:  https://gist.github.com/tclementdev/6af616354912b0347cdf6db159c37057
//          https://ioscoachfrank.com/gcd-lies.html

// uiQueue runs all UI related stuff in the main thread
let uiQueue = DispatchQueue.main
// networkQueue serves to upload/download stuff to/from the server
let networkQueue = DispatchQueue(label: "server.communication", qos: .background, autoreleaseFrequency: .workItem)
// coreWorkflowQueue runs async the main components (conversation, object detection, speech, etc.)
let coreWorkflowQueue = DispatchQueue(label: "local.conversation", qos: .userInitiated, autoreleaseFrequency: .workItem)
// anchorsQueue executes requests for searching anchors
let anchorsQueue = DispatchQueue(label: "local.anchors", qos: .utility, autoreleaseFrequency: .workItem, target: coreWorkflowQueue)
// utilQueue loads a session
let utilQueue = DispatchQueue(label: "local.util", qos: .utility, autoreleaseFrequency: .workItem)
// cocurrent processing (e.g., TransitController)
let concurrentQueue = DispatchQueue(label: "server.concurrent", qos: .background, attributes: .concurrent)

