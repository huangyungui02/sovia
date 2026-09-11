//
//  Item.swift
//  Sovia
//
//  Created by Bruce Huang on 2026/9/11.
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
