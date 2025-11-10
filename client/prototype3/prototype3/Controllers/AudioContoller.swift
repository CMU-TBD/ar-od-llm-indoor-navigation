//
//  AudioContoller.swift
//  prototype3
//
//  Created by Oscar Romero on 8/1/22.
//

import Foundation
import AVFoundation
import SwiftySound



class AudioController {
        
    var rightSoundEffect: Sound?
    var leftSoundEffect: Sound?
    var shortRightSoundEffect: Sound?
    var shortLeftSoundEffect: Sound?
    var startSoundEffect: Sound?
    var stopSoundEffect: Sound?
    var dist1SoundEffect: Sound?
    var dist2SoundEffect: Sound?
    var dist3SoundEffect: Sound?
    var dist4SoundEffect: Sound?
    var cameraShootSoundEffect: Sound?
    var stoppable = [Sound]()
    var nonstoppable = [Sound]()
    private var lastPlaybackTime = NSDate()
    public var speechController: SpeechController!
    
    
    init(){
        //Sound.category = .ambient
        if let rightUrl = Bundle.main.url(forResource: "right", withExtension: "wav") {
            rightSoundEffect = Sound(url: rightUrl)
            rightSoundEffect!.volume = 0.5
            rightSoundEffect!.prepare()
            stoppable.append(rightSoundEffect!)
        }
        if let leftUrl = Bundle.main.url(forResource: "left", withExtension: "wav") {
            leftSoundEffect = Sound(url: leftUrl)
            leftSoundEffect!.volume = 0.5 // 0.1
            leftSoundEffect!.prepare()
            stoppable.append(leftSoundEffect!)
        }
        if let shortRightUrl = Bundle.main.url(forResource: "shortRight", withExtension: "wav") {
            shortRightSoundEffect = Sound(url: shortRightUrl)
            shortRightSoundEffect!.volume = 0.8
            shortRightSoundEffect!.prepare()
            stoppable.append(shortRightSoundEffect!)
        }
        if let shortLeftUrl = Bundle.main.url(forResource: "shortLeft", withExtension: "wav") {
            shortLeftSoundEffect = Sound(url: shortLeftUrl)
            shortLeftSoundEffect!.volume = 0.8
            shortLeftSoundEffect!.prepare()
            stoppable.append(shortLeftSoundEffect!)
        }
        if let dist1Url = Bundle.main.url(forResource: "dist1", withExtension: "wav") {
            dist1SoundEffect = Sound(url: dist1Url)
            dist1SoundEffect!.volume = 1.0
            dist1SoundEffect!.prepare()
            stoppable.append(dist1SoundEffect!)
        }
        if let dist2Url = Bundle.main.url(forResource: "dist2", withExtension: "wav") {
            dist2SoundEffect = Sound(url: dist2Url)
            dist2SoundEffect!.volume = 1.0
            dist2SoundEffect!.prepare()
            stoppable.append(dist2SoundEffect!)
        }
        if let dist3Url = Bundle.main.url(forResource: "dist3", withExtension: "wav") {
            dist3SoundEffect = Sound(url: dist3Url)
            dist3SoundEffect!.volume = 1.0
            dist3SoundEffect!.prepare()
            stoppable.append(dist3SoundEffect!)
        }
        if let dist4Url = Bundle.main.url(forResource: "dist4", withExtension: "wav") {
            dist4SoundEffect = Sound(url: dist4Url)
            dist4SoundEffect!.volume = 1.0
            dist4SoundEffect!.prepare()
            stoppable.append(dist4SoundEffect!)
        }
        if let startUrl = Bundle.main.url(forResource: "start", withExtension: "mp3") {
            startSoundEffect = Sound(url: startUrl)
            startSoundEffect!.volume = 1.0 // 0.1
            startSoundEffect!.prepare()
            nonstoppable.append(startSoundEffect!)
        }
        if let stopUrl = Bundle.main.url(forResource: "stop", withExtension: "mp3") {
            stopSoundEffect = Sound(url: stopUrl)
            stopSoundEffect!.volume = 1.0 // 0.1
            stopSoundEffect!.prepare()
            nonstoppable.append(stopSoundEffect!)
        }
        if let cameraShoot = Bundle.main.url(forResource: "cameraShoot", withExtension: "mp3") {
            cameraShootSoundEffect = Sound(url: cameraShoot)
            cameraShootSoundEffect!.volume = 1.0 // 0.1
            cameraShootSoundEffect!.prepare()
        }
    }
    
    
    func playSound(code: Globals.InstructionCode) {
        if (!speechController!.isSpeaking() && !speechController!.isRecording()){
            switch code {
            case .turnLeft:
                print(">>> playing sound: turnLeft")
                playLeft(0)
            case .turnRight, .turnAround:
                print(">>> playing sound: turnRight")
                playRight(0)
            case .turnSlightlyRight:
                print(">>> playing sound: turnSlightlyRight")
                playRight(2)
            case .turnSlightlyLeft:
                print(">>> playing sound: turnSlightlyLeft")
                playLeft(2)
            default:
                return
            }
        }
    }
    
    func playShortRight(_ numberOfLoops: Int) {
        play(shortRightSoundEffect!, numberOfLoops)
    }
    
    func playRight(_ numberOfLoops: Int) {
        play(rightSoundEffect!, numberOfLoops)
    }
    
    func playLeft(_ numberOfLoops: Int) {
        play(leftSoundEffect!, numberOfLoops)
    }
    
    func play(_ sound: Sound, _ numberOfLoops: Int=0){
        stopSounds()
        sound.play(numberOfLoops: numberOfLoops)
        self.lastPlaybackTime = NSDate()
    }
    
    func getSound(_ typeSound: TypeSound) -> Sound {
        stopSounds()
        return typeSound == .start ? startSoundEffect! : stopSoundEffect!
    }

    func stopSounds(){
        //Sound.stopAll()
        stoppable.forEach{ $0.stop() }
    }
    
    func playAudioFeedback(_ angle: Float){
        if (!speechController.stopAllSoundsAndVoice && Globals.shouldUseAudioFeedbackNav) {
            let timePassed = self.lastPlaybackTime.timeIntervalSinceNow
            if (angle >= 90 && timePassed <= -1.0) {
                playSound(code: Globals.InstructionCode.turnRight)
            }
            else if (angle < 90 && angle >= 45 && timePassed <= -0.5) {
                playSound(code: Globals.InstructionCode.turnRight)
            }
            else if (angle < 45 && angle >= 15 && timePassed <= -0.3) {
                playSound(code: Globals.InstructionCode.turnSlightlyRight)
            }
            else if (angle > -45 && angle <= -15 && timePassed <= -0.3) {
                playSound(code: Globals.InstructionCode.turnSlightlyLeft)
            }
            else if (angle > -90 && angle <= -45 && timePassed <= -0.5) {
                playSound(code: Globals.InstructionCode.turnLeft)
            }
            else if (angle <= -90 && timePassed <= -1.0) {
                playSound(code: Globals.InstructionCode.turnLeft)
            }
        }
    }
    
    func stop() {
        stoppable.forEach({ $0.stop() })
        nonstoppable.forEach({ $0.stop() })
    }
}


enum TypeSound {
    case start
    case stop
}
