//
//  WayfindingS1ViewController.swift
//  prototype3
//
//  Created by Oscar Romero on 1/19/23.
//

import Foundation
import Speech
import AVFoundation
import MLKit
import MLImage
import OrderedCollections


// S1: this scenario allows to test different combinations
// of technologies (i.e., object detection, conversational,
// conventional, etc.)

class WayfindingS1ViewController: WayfindingViewController {            
    
    // UI views
    var expSettingsButton: UIButton!
        
    // flags
    var useObjectDetection = false   // settings of experiments
    var useConversation = false      // settings of experiments
    var peopleInRoom = false         // settings of experiments
    
    
    /* *********************************************************
     ********************* UI MANAGEMENT ***********************
     **********************************************************/
    
    
    // MARK: - View Management
        
    override func viewDidLoad() {
                
        settingsButton = addButton()
        settingsButton.setTitle("Settings", for: .normal)
        settingsButton.addTarget(self, action:#selector(didTapSettings), for: .touchDown)
        annotationOverlayView.addSubview(settingsButton)
        
        super.viewDidLoad()
    }
    
    @objc override func postDidAppear() {
        // do nothing
    }
    
    @objc func didTapSettings() {
        let expViewController = ExpSettingsViewController(wayfindingViewController: self)
        self.present(expViewController, animated: true, completion: nil)
    }
    
    override func layoutButtons() -> CGFloat{
        let width = super.layoutButtons()
        layoutControl(settingsButton, top: 20, lines: 1, wideSizeNew: 100, xValue: 280)
        return width
    }
    
    func doSettings(params: [String: Bool]){
        // This function is executed when clicked on Settings button
        
        useConversation = params["useConversation"]!
        useObjectDetection = params["useObjectDetection"]!
        peopleInRoom = params["peopleInRoom"]!
        isInvisible = params["isInvisible"]!
        enableObjDetection = useObjectDetection
        workflowController!.canStartNavigation = useConversation
        start()
    }
    
    public func getExpParams() -> [String: Bool] {
        return ["useObjectDetection": useObjectDetection,
                "useConversation": useConversation,
                "peopleInRoom": peopleInRoom,
                "isInvisible": isInvisible]
    }
    
    override func bringViewsToFront(){
        super.bringViewsToFront()
        topView.bringSubviewToFront(settingsButton)
    }
        
            
    // MARK: - Main Loop Management
    
    override func doDetection(){
        if (useObjectDetection) { //&& enableObjDetection
            super.doDetection()
        }
    }
    
    override func doConversation(){

    }
}


