//
//  BLECentralManager.swift
//  POS
//
//  Created by Effy on 2025-02-17.
//


import Foundation
import CoreBluetooth
import Combine

public class BLECentralManager: NSObject, ObservableObject {
    @Published public var isScanning = false
    @Published public var connectedPeripheral: CBPeripheral?
    @Published public var lastReceivedBarcode: String?
    
    private var centralManager: CBCentralManager!
    private var barcodeCharacteristic: CBCharacteristic?
    public var onBarcodeReceived: ((String) -> Void)?
    
    public override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: nil)
    }
    
    public func startScanning() {
        guard centralManager.state == .poweredOn else { return }
        
        let serviceUUID = CBUUID(string: BLEConstants.serviceUUID)
        centralManager.scanForPeripherals(withServices: [serviceUUID], options: nil)
        isScanning = true
    }
    
    public func stopScanning() {
        centralManager.stopScan()
        isScanning = false
    }
    
	private func handleReceivedBarcode(_ data: Data) {
		do {
			let barcodeTransfer = try JSONDecoder().decode(BarcodeTransfer.self, from: data)
			
			DispatchQueue.main.async { [weak self] in
				guard let self = self else { return }
				
				switch barcodeTransfer.type {
				case .scan:
					self.lastReceivedBarcode = nil
					self.lastReceivedBarcode = barcodeTransfer.barcode
					self.onBarcodeReceived?(barcodeTransfer.barcode)
				case .clear:
					// No action
					break
				}
			}
		} catch {
			print("Error decoding barcode: \(error)")
		}
	}
	
	public func sendClearCommand() {
		guard let characteristic = barcodeCharacteristic,
			  let peripheral = connectedPeripheral else { return }
		
		let transfer = BarcodeTransfer(type: .clear, barcode: "", timestamp: Date())
		guard let data = try? JSONEncoder().encode(transfer) else { return }
		
		peripheral.writeValue(data, for: characteristic, type: .withResponse)
	}
}

extension BLECentralManager: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            startScanning()
        }
    }
    
    public func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        connectedPeripheral = peripheral
        central.connect(peripheral, options: nil)
        stopScanning()
    }
    
    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        peripheral.discoverServices([CBUUID(string: BLEConstants.serviceUUID)])
    }
}

extension BLECentralManager: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        
        for service in services {
            peripheral.discoverCharacteristics(
                [CBUUID(string: BLEConstants.barcodeCharacteristicUUID)],
                for: service
            )
        }
    }
    
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let characteristics = service.characteristics else { return }
        
        for characteristic in characteristics {
            if characteristic.uuid == CBUUID(string: BLEConstants.barcodeCharacteristicUUID) {
                barcodeCharacteristic = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }
    
    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        handleReceivedBarcode(data)
    }
}
