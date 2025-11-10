//
//  CustomLogger.swift
//  prototype3
//
//  Created by Oscar Romero on 4/13/23.
//

import Foundation


// This class logs messages on the phone
// for debugging purposes

class CustomLogger {
    
    let fileManager = FileManager.default
    var fileURL: URL
    var controller: UIViewController?
    
    // creates the instance and guarantees that it's unique
    private static var instance: CustomLogger?
    
    private init(_ controller: UIViewController) {
        self.controller = controller
        let folderURL = Utils.createFolder("Logs", controller)
        self.fileURL = folderURL.appendingPathComponent("cmu.tbd.conv.ar.log")
    }
     
    public class func getInstance(_ controller: UIViewController) -> CustomLogger {
        if (instance == nil) {
            instance = CustomLogger(controller)
        }
        return instance!
    }
    
    func write(_ message: String) {
        do{
            let message = message + "\n"
            if let data = message.data(using: .utf8) {
                if !fileManager.fileExists(atPath: fileURL.path) {
                    fileManager.createFile(atPath: fileURL.path, contents: data, attributes: nil)
                }
                let fileHandle = try FileHandle(forWritingTo: fileURL)
                fileHandle.seekToEndOfFile()
                fileHandle.write(data)
                try fileHandle.close()                
            }
        }catch let error {
            print("error: \(error)")
        }
    }

    func read() -> [String]? {
        do{
            let content = try String(contentsOfFile: fileURL.path, encoding: String.Encoding.utf8)
            return content.components(separatedBy: "\n")
        }catch let error {
            print("error: \(error)")
        }
        return nil
    }
}
