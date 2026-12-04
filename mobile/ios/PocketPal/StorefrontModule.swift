//
//  StorefrontModule.swift
//  PocketPal
//
//  Native module for detecting App Store storefront region
//

import Foundation
import React
import StoreKit

@objc(StorefrontModule)
class StorefrontModule: NSObject, RCTBridgeModule {

    @objc
    static func moduleName() -> String! {
        return "StorefrontModule"
    }

    @objc
    static func requiresMainQueueSetup() -> Bool {
        return false
    }

    @objc
    func getCountryCode(_ resolve: @escaping RCTPromiseResolveBlock, rejecter reject: @escaping RCTPromiseRejectBlock) {
        // StoreKit 2: returns ISO 3166-1 alpha-3 (e.g., 'USA', 'GBR').
        // The app deployment target is iOS 17, so Storefront is always available.
        Task {
            let storefront = await Storefront.current
            let code = storefront?.countryCode
            DispatchQueue.main.async {
                resolve(code)
            }
        }
    }
}
