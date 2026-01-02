//
//  BarcodeTransfer.swift
//  POS
//
//  Created by Effy on 2025-02-17.
//


import Foundation

public enum TransferType: String, Codable {
	case scan
	case clear
}

public struct BarcodeTransfer: Codable {
	public let type: TransferType
	public let barcode: String
	public let timestamp: Date
	
	public init(type: TransferType = .scan, barcode: String, timestamp: Date) {
		self.type = type
		self.barcode = barcode
		self.timestamp = timestamp
	}
}
