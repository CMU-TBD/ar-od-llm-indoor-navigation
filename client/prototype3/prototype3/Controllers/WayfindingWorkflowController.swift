//
//  WayfindingWorkflowController.swift
//  prototype3
//
//  Created by Oscar Romero on 7/11/22.
//

import Foundation

public class WayfindingWorkflowController {
    
    var workflowSteps : [Globals.WayfindingStep] = [Globals.WayfindingStep.prepare]
    var wayfindingVC : WayfindingViewController?
    var canStartNavigation = true
    var initNavigation = true
    var isFirstWaypoint = true
    
    
    init(_ wayfindingVC: WayfindingViewController){
        self.wayfindingVC = wayfindingVC
    }
    
    func appendStep(_ step: Globals.WayfindingStep){
        workflowSteps.append(step)
    }
        
    
    func execWorkflow(){        
        if (workflowSteps.last != .doNothing){
            print("\n====================================\n")
            print("execWorkflow. current workflowStep: \(self.workflowSteps.last.debugDescription)")
        }
        switch(workflowSteps.last!){
        case .doNothing:
            /// literally does nothing. We use this step as a way to "wait" until a new
            /// condition is met (i.e., it works as a sync mechanism)
            break
            
        case .prepare:
            wayfindingVC!.initAttributes()
            workflowSteps.append(.doNothing)
            break
            
        case .startConversation:
            wayfindingVC?.outputMessage(message: "To start, say the word 'listen'", priority: .highest, rate: Globals.speechRateNormal)
            wayfindingVC?.outputMessage(message: "How may I help you?", priority: .highest)
            workflowSteps.append(.doNothing)
            break
            
        case .getPathPlan:
            /// when the system replies for the very first time, it should generate and
            /// provide the path plan to follow. So, we simulate that step here.
            workflowSteps.append(.doNothing)
            self.wayfindingVC!.getPathPlan()
            break
            
        case .startSession:
            uiQueue.async {
                self.wayfindingVC!.startSession()
                self.workflowSteps.append(.lookForBatchAnchors)
            }
            break
            
        case .lookForBatchAnchors:
            self.workflowSteps.append(.doNothing)
            lookForBatchAnchorsAsync()
            break
            
        case .batchAnchorsFound:
            if (canStartNavigation) {
                if (startNavigation()) {
                    self.workflowSteps.append(.doNothing)
                }
            }
            break
            
        case .doNavigation:
            if (!Globals.shouldRenderNavPath) {
                wayfindingVC!.drawLineBetweenAnchors()
            }
            let preInstruction = initNavigation ? "Let me guide you. " : ""
            if (!wayfindingVC!.expectedIdentifier.isEmpty && wayfindingVC!.expectedIdentifier != wayfindingVC!.pathIds[0]) {
                isFirstWaypoint = false
            }
            var step = self.wayfindingVC!.generateNavigationalInstruction(preInstruction: preInstruction)
            step = self.wayfindingVC!.jumpNextWaypoint(step)
            
            switch step {
            case .walking:
                workflowSteps.append(.doNavigation)
            case .approaching:
                workflowSteps.append(.lookForBatchAnchors)
            case .arrived:
                workflowSteps.append(.doNothing)
            }
            wayfindingVC!.generateWorldModel()
            initNavigation = false
            break
                            
        }
    }
    
    
    func lookForBatchAnchorsAsync(){
        anchorsQueue.async() {
            let isLastDestination = self.wayfindingVC!.processNextWaypoint()
            if (isLastDestination) {
                self.workflowSteps.append(.doNavigation)
            }
        }
    }
    
    func startNavigation() -> Bool {
        var started = false
        print("@@@ expectedIdentifier: \(self.wayfindingVC!.expectedIdentifier)")
        print("@@@ anchorLocations.keys: \(self.wayfindingVC!.anchorLocations.keys)")
        for anchorId in self.wayfindingVC!.anchorLocations.keys {
            if anchorId == self.wayfindingVC!.expectedIdentifier {
                self.wayfindingVC!.startNavigation(anchorId)
                started = true
                print("@@@ anchorId == expectedIdentifier")
            }
        }
        if (!started){
            GUIHelper.showAlert(message: "expectedIdentified \(wayfindingVC!.expectedIdentifier) wasn't found in the batch. Check this error", controller: self.wayfindingVC!)
            print("@@ ERROR: expectedIdentified wasn't found in the batch. Navigation can't start!")
            return false
        }
        return true
    }
    
    public func onLocateAnchorsCompleted(){
        let lastRelevantStep = workflowSteps.last != .doNothing ? workflowSteps.last : workflowSteps[workflowSteps.count - 2] /// the step before .doNothing
        
        if (lastRelevantStep == .lookForBatchAnchors) {
            var found = true
            for anchorId in wayfindingVC!.batches[wayfindingVC!.currentBatch]! {
                if (!wayfindingVC!.anchorLocations.keys.contains(anchorId)){
                    found = false
                    break
                }
            }
            if (found){
                workflowSteps.append(.batchAnchorsFound)
            }
        }
    }
    
}
