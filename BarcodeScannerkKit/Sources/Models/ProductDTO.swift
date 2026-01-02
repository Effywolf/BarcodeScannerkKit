//
//  ProductDTO.swift
//  POS
//
//  Created by Effy on 2025-02-17.
//


import Foundation

public struct ProductDTO: Codable {
    public let barcode: String
    public let name: String
    public let stockQuantity: Int
    
    public init(barcode: String, name: String, stockQuantity: Int) {
        self.barcode = barcode
        self.name = name
        self.stockQuantity = stockQuantity
    }
}