//
//  Speech.swift
//  prototype2
//
//  Created by Oscar Romero on 4/13/22.
//  Copyright © 2022 Google Inc. All rights reserved.
//

import Foundation
import Speech


public class SpeechController: NSObject {
    
    var audioController: AudioController!
    var stopAllSoundsAndVoice: Bool!
    var currentPriority: Globals.Priority!
    var utterances: [String: [String: Any]]!
    var currentUtterance: AVSpeechUtterance!
        
    // TTS
    private var synthesizer: AVSpeechSynthesizer!
    private var lastUtterance: String!
    private var listeners: [SpeechListener]!
    private var voiceToUse: AVSpeechSynthesisVoice!
    var lastUtteredInstruction = ""
    var intervalUtterance: NSDate!
    
    // ASR
    private var speechRecognizer: SFSpeechRecognizer!
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine!
    private var serverResult: String!
    private var listenResult: String!
    private var isSpeechRecording: Bool!
    private var hasRemovedTap: Bool!
    public var newConversation: Bool!
    public var isAuthorized: Bool!
    private var lastTimeRecognition: NSDate?
    private var stateRecognition = Globals.StateSpeechRecognition.stopped
    private let speechQueue = DispatchQueue(label: "local.speech", target: coreWorkflowQueue)
    

    // creates the instance and guarantees that it's unique
    private static var instance: SpeechController?
    
    private init(isAuthorized: Bool) throws {
        super.init()
        self.audioController = AudioController()
        self.stopAllSoundsAndVoice = false
        self.currentPriority = .lowest
        self.utterances = [String: [String: Any]]()
        self.synthesizer = AVSpeechSynthesizer()
        self.lastUtterance = ""
        self.listeners = []
        self.speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))!
        self.audioEngine = AVAudioEngine()
        self.serverResult = ""
        self.listenResult = ""
        self.isSpeechRecording = false
        self.hasRemovedTap = true
        self.newConversation = true
        self.isAuthorized = isAuthorized
        self.synthesizer.delegate = self
        self.intervalUtterance = NSDate()
        
        /// source: https://stackoverflow.com/questions/31361645/avspeechsynthesizer-high-quality-voices
        /// https://gist.github.com/Koze/d1de49c24fc28375a9e314c72f7fdae4
        let voices = AVSpeechSynthesisVoice.speechVoices()
        for voice in voices {
            //print("name: \(voice.name) quality: \(voice.quality.rawValue) id: \(voice.identifier)")
            //if voice.name == "Samantha (Enhanced)"  && voice.quality == .enhanced {
            if voice.name == "Alex"  && voice.quality == .enhanced {
                self.voiceToUse = voice
            }
        }
    }
    
    public class func getInstance() throws -> SpeechController {
        if (instance == nil) {
            instance = try SpeechController(isAuthorized: true)
            instance?.audioController.speechController = instance
        }
        return instance!
    }
    
    public class func reset() {
        instance = nil
    }
        
    
    // ***********************************************************************
    // ****************************  TTS  ************************************
    // ***********************************************************************
    
    
    func startBackgroundTask(){
        /// This background task will connect to the backend WoZ server
        /// and check whether there's a new response from the wozer, If so,
        /// it will call <processTextToSpeech>
        if (Globals.useWoZ) {
            networkQueue.async {
                Utils.makeRequest(host: Globals.woz,
                                  path: "get_response",
                                  postString: [:],
                                  doTTS: true,
                                  isRecursive: true,
                                  speech: self)
            }
        }
    }
    
    /// method from protocol
    func processTextToSpeech(text: String) {
        for l in listeners {
            l.listenServer(text: text)
        }
        textToSpeech(text: text, priority: .high)
    }
    
    func isSpeaking() -> Bool{
        return synthesizer.isSpeaking
    }
    
    func textToSpeech(text: String,
                      preDelay: Bool = false,
                      postDelay: Bool = false,
                      priority: Globals.Priority,
                      rate: Float = Globals.speechRateNormal) {
        if ((text == lastUtterance && synthesizer.isSpeaking) || stopAllSoundsAndVoice) {
            return
        }

        if (Globals.enqueueUtterances && addToQueueOfUtterances(text, rate, priority)){
            return
        }
        
        /// stop any sound effect or acoustic signal
        audioController.stopSounds()
        lastUtterance = text
        currentUtterance = createUtterance(text, rate, preDelay, postDelay)
        synthesizer.speak(currentUtterance)
        currentPriority = priority
        lastUtteredInstruction = text
    }
    
    func addToQueueOfUtterances(_ text: String, _ rate: Float, _ priority: Globals.Priority) -> Bool {
        /// return true if the added utterance has to be processed later due to its priority
        if (synthesizer.isSpeaking) {
            if (priority.rawValue <= currentPriority.rawValue){
                addUtterance(text, rate, priority)
                return true
            } else {
                addUtterance(currentUtterance.speechString, currentUtterance.rate, currentPriority)
                synthesizer.stopSpeaking(at: .word)
            }
        }
        return false
    }
    
    func createUtterance(_ text: String, _ rate: Float, _ preDelay: Bool, _ postDelay: Bool) -> AVSpeechUtterance {
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.pitchMultiplier = 1.0 //0.8
        //utterance.volume = 0.8
        utterance.rate = rate // 0.65 = 2x, 0.5 = 1x
        //utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        /// Alex voice is enhanced: https://gist.github.com/Koze/d1de49c24fc28375a9e314c72f7fdae4
        utterance.voice = voiceToUse
        utterance.prefersAssistiveTechnologySettings = true
        if (preDelay) { utterance.preUtteranceDelay = 2 }
        if (postDelay) { utterance.postUtteranceDelay = 2 }
        print("??? createUtterance. text: \(text). time: \(Int(abs(intervalUtterance.timeIntervalSinceNow).rounded())) secs")
        intervalUtterance = NSDate()
        return utterance
    }
    
    func addUtterance(_ text: String, _ rate: Float, _ priority: Globals.Priority) {
        if (utterances.isEmpty && priority.rawValue >= Globals.Priority.medium.rawValue) {
            utterances[text] = ["rate": rate, "priority": priority]
            print("textToSpeech 4.1. utterances: \(utterances)")
        }
    }
    
    // ***********************************************************************
    // ****************************  ASR  ************************************
    // ***********************************************************************
    
    func isRecording() -> Bool{
        return isSpeechRecording
    }
        
    func getSpeechRecognizer() -> SFSpeechRecognizer{
        return speechRecognizer
    }
          
    func addListener(_ listener: SpeechListener){
        listeners.append(listener)
    }
    
    func shouldProcessSpeechRecognition() {
        if (stateRecognition == .started) {
            /// 2 events may happen to stop speech recognition. 1) automatic: there is a silence/pause
            /// of 2 seconds; 2) manually: the user double taps the screen while recording. The latter
            /// is preferred in noisy environments where the system keeps recording the background and
            /// there is no silence/pause.
            stopSpeechRecognitionAndChangeState()
        } else {
            startSpeechRecognition()
        }
    }
    
    func startSpeechRecognition() {
        // Cancel the previous task if it's running.
        stopTTS()
        recognitionTask?.cancel()
        recognitionTask = nil
        
        audioController.getSound(.start).play()
        do {
            self.isSpeechRecording = true
            try self.startRecording()
        } catch let error {
            print(error.localizedDescription)
            self.isSpeechRecording = false
        }
    }
    
    
    public func stopTTS(stopSounds: Bool = true) {
        // stop any TTS process, so ASR won't record TTS
        self.synthesizer.stopSpeaking(at: .immediate)
        self.stopAllSoundsAndVoice = stopSounds
    }
    
    func loopDetectStopSpeaking() {
        /// this method is only used in silence recognition mode
        /// i.e., then user stops speaking for 2 seconds and that's
        /// recognized as the end of the utterance
        speechQueue.asyncAfter(deadline: .now() + Globals.delayDetectStopRecognition, execute: { [self] in
            if (stateRecognition == .started) {
                if let lastTimeRecog = lastTimeRecognition, lastTimeRecog.timeIntervalSinceNow <= Globals.timeSilenceEndRecognition {
                    print("loopDetectStopSpeaking.stopSpeechRecognition. lastTimeRecognition: \(lastTimeRecog)")
                    self.stopSpeechRecognitionAndChangeState()
                } else {
                    loopDetectStopSpeaking()                
                }
            }
        })
    }
    
    
    func stopSpeechRecognitionAndChangeState() {
        stateRecognition = .stopped
        stopSpeechRecognition()
        lastTimeRecognition = nil
    }
            
    func startRecording() throws {
        // Configure the audio session for the app.
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.playAndRecord, options: .defaultToSpeaker)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        
        let inputNode = audioEngine.inputNode

        // Create and configure the speech recognition request.
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else { fatalError("Unable to create a SFSpeechAudioBufferRecognitionRequest object") }
        recognitionRequest.shouldReportPartialResults = true
        
        // Keep speech recognition data on device
        if #available(iOS 13, *) {
            recognitionRequest.requiresOnDeviceRecognition = false
        }
        
        // Create a recognition task for the speech recognition session.
        // Keep a reference to the task so that it can be canceled.
        recognitionTask = speechRecognizer.recognitionTask(with: recognitionRequest) { [self] result, error in
            var isFinal = false
            
            if let result = result {
                self.listenResult = result.bestTranscription.formattedString
                isFinal = result.isFinal
                
                //process speech when user stops recording
                if isFinal {
                    processRecognizedSpeech(listenResult)
                }
                if (stateRecognition == .started) {
                    lastTimeRecognition = NSDate()
                }
            }
            
            if error != nil || isFinal {
                // Stop recognizing speech if there is a problem.
                if error != nil {
                    print("Recognition error: \(error!.localizedDescription)")
                }
                self.audioEngine.stop()
                self.recognitionRequest = nil
                self.recognitionTask = nil
                inputNode.removeTap(onBus: 0)
                self.hasRemovedTap = true
            }
        }

        // Configure the microphone input.
        if (!hasRemovedTap) {
            inputNode.removeTap(onBus: 0)
        }
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { (buffer: AVAudioPCMBuffer, when: AVAudioTime) in
            self.recognitionRequest?.append(buffer)
        }
        hasRemovedTap = false
        
        stateRecognition = .started
        audioEngine.prepare()
        try audioEngine.start()
        if (Globals.shouldUseSilenceToStopRecognition) {
            loopDetectStopSpeaking()
        }
    }
    
    
    func stopSpeechRecognition() {
        /// if it is recording, then stop it
        if audioEngine.isRunning {
            audioController.getSound(.stop).play { completed in
                self.isSpeechRecording = false
                self.audioEngine.stop()
                self.recognitionRequest?.endAudio()
            }
        }
    }
    
    func processRecognizedSpeech(_ recognizedSpeech: String ) {
        for l in self.listeners {
            l.recognitionEnds(text: recognizedSpeech)
        }
        if self.listenResult.lowercased() != "start" {
            var newConvStr = "false"
            if self.newConversation {
                self.newConversation = false
                newConvStr = "true"
            }
            if (Globals.useWoZ) {
                Utils.makeRequest(host: Globals.woz,
                                  path: "user_utterance",
                                  postString: ["utterance": self.listenResult, "new_chat": newConvStr],
                                  doTTS: false,
                                  isRecursive: false,
                                  speech: self)
            }
        }
        self.stopAllSoundsAndVoice = false
        print("stopAllSoundsAndVoice. set to false: \(self.stopAllSoundsAndVoice)")
    }
    
    func stop() {
        stopTTS()
        print("error stop.stopSpeechRecognition")
        stopSpeechRecognition()
    }
}


extension SpeechController: AVSpeechSynthesizerDelegate {
    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        for listener in listeners {
            listener.triggerStopSpeaking()
        }
        currentPriority = .lowest
        if (utterances.count > 0) {
            var prior1 = Globals.Priority.lowest
            var utt1 = ""
            for (utt2, prior2) in utterances {
                let prior3 = prior2["priority"] as! Globals.Priority
                if ((prior3).rawValue > prior1.rawValue || utt1.isEmpty) {
                    prior1 = prior3
                    utt1 = utt2
                }
            }
            let utt3 = utterances.removeValue(forKey: utt1)!
            textToSpeech(text: utt1, preDelay: true, postDelay: false, priority: utt3["priority"]! as! Globals.Priority, rate: utt3["rate"]! as! Float)
        }
    }
    
    public func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer, willSpeakRangeOfSpeechString: NSRange, utterance: AVSpeechUtterance) {
        let range = Range(willSpeakRangeOfSpeechString, in: utterance.speechString)
        //print("$$!! UTTERING: \(utterance.speechString[range!])")
    }
}




