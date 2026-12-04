//
//  Item.swift
//  Countries
//
//  Created by Pablo Blanco on 04/12/2026.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
