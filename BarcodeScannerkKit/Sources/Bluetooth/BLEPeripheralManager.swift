//
//  BLEPeripheralManager.swift
//  POS
//
//  Created by Effy on 2025-02-17.
//


import Foundation
import CoreBluetooth
import Combine

public class BLEPeripheralManager: NSObject, ObservableObject {
	@Published public var isAdvertising = false
	@Published public var isConnected = false
	public weak var delegate: BLEPeripheralManagerDelegate?
	
	private var peripheralManager: CBPeripheralManager!
	private var barcodeCharacteristic: CBMutableCharacteristic!
	private var subscribedCentrals: Set<CBCentral> = []
	
	public override init() {
		super.init()
		peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
	}
	
	public func startAdvertising() {
		let serviceUUID = CBUUID(string: BLEConstants.serviceUUID)
		let service = CBMutableService(type: serviceUUID, primary: true)
		
		barcodeCharacteristic = CBMutableCharacteristic(
			type: CBUUID(string: BLEConstants.barcodeCharacteristicUUID),
			properties: [.notify, .write, .read],
			value: nil,
			permissions: [.readable, .writeable]
		)
		
		service.characteristics = [barcodeCharacteristic]
		peripheralManager.add(service)
		
		let advertisementData: [String: Any] = [
			CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
			CBAdvertisementDataLocalNameKey: BLEConstants.serviceName
		]
		
		peripheralManager.startAdvertising(advertisementData)
		isAdvertising = true
	}
	
	public func sendBarcode(_ barcode: String) {
		let transfer = BarcodeTransfer(barcode: barcode, timestamp: Date())
		guard let data = try? JSONEncoder().encode(transfer) else { return }
		
		peripheralManager.updateValue(
			data,
			for: barcodeCharacteristic,
			onSubscribedCentrals: Array(subscribedCentrals)
		)
	}
	
	public func clearHistory() {
		let transfer = BarcodeTransfer(type: .clear, barcode: "", timestamp: Date())
		guard let data = try? JSONEncoder().encode(transfer) else { return }
		
		peripheralManager.updateValue(
			data,
			for: barcodeCharacteristic,
			onSubscribedCentrals: Array(subscribedCentrals)
		)
	}
}

extension BLEPeripheralManager: CBPeripheralManagerDelegate {
	public func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
		if peripheral.state == .poweredOn {
			startAdvertising()
		} else {
			isAdvertising = false
			isConnected = false
			subscribedCentrals.removeAll()
		}
	}
	
	public func peripheralManager(_ peripheral: CBPeripheralManager,
								  central: CBCentral,
								  didSubscribeTo characteristic: CBCharacteristic) {
		subscribedCentrals.insert(central)
		isConnected = !subscribedCentrals.isEmpty
	}
	
	public func peripheralManager(_ peripheral: CBPeripheralManager,
								  central: CBCentral,
								  didUnsubscribeFrom characteristic: CBCharacteristic) {
		subscribedCentrals.remove(central)
		isConnected = !subscribedCentrals.isEmpty
	}
	
	public func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager,
													 error: Error?) {
		if let error = error {
			print("Failed to start advertising: \(error.localizedDescription)")
			isAdvertising = false
		}
	}
	
	public func peripheralManager(_ peripheral: CBPeripheralManager,
								  didReceiveWrite requests: [CBATTRequest]) {
		for request in requests {
			if let data = request.value,
			   let transfer = try? JSONDecoder().decode(BarcodeTransfer.self, from: data) {
				
				switch transfer.type {
				case .scan:
					// Handle normal barcode scan
					break
				case .clear:
					DispatchQueue.main.async { [weak self] in
						guard let self = self else { return }
						self.delegate?.blePeripheralManager(self, didReceiveClearCommand: ())
					}
				}
			}
			peripheral.respond(to: request, withResult: .success)
		}
	}
}

public protocol BLEPeripheralManagerDelegate: AnyObject {
	func blePeripheralManager(_ manager: BLEPeripheralManager, didReceiveClearCommand: Void)
}
