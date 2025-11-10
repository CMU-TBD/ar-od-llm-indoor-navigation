//
//  SpeechListener.swift
//  prototype3
//
//  Created by Oscar Romero on 6/22/22.
//

import Foundation

protocol SpeechListener {
    func listenServer(text: String) /// triggered when a 'speak' signal is received from the server and before doing speech synthesis
    func recognitionEnds(text: String) /// triggered right after the speech recognition stops
    func triggerStopSpeaking()         /// trigered before synthesing a text instance
}
