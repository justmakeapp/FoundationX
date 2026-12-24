//
//  Error+NetworkUnavailable.swift
//  FoundationX
//
//  Created by Claude on 24/12/2026.
//

import Foundation

public extension Error {
    /// Whether the error, or one it wraps, is a `URLError` saying the device couldn't reach the network: offline,
    /// timed out, or the connection dropped. These are expected, so callers log them at info, below what reaches
    /// Sentry.
    var isURLNetworkUnavailable: Bool {
        containsError { error in
            let nsError = error as NSError
            return nsError.domain == NSURLErrorDomain && offlineURLErrorCodes.contains(nsError.code)
        }
    }

    /// Whether the error, or one it wraps, matches `predicate`.
    ///
    /// Looks inside `NSUnderlyingErrorKey` and `NSMultipleUnderlyingErrorsKey`, and inside the associated values of
    /// Swift enum errors, since some wrap another error without exposing it to `NSError` (Alamofire's `AFError`
    /// inside Moya's `MoyaError`, for one).
    func containsError(where predicate: (any Error) -> Bool) -> Bool {
        errorTreeContains(self, depth: 0, where: predicate)
    }
}

/// How many levels are searched. Moya's error around Alamofire's around a `URLError` takes four: two enums, each
/// with its associated values in a tuple.
private let maxUnwrapDepth = 6

private let offlineURLErrorCodes: Set<Int> = [
    NSURLErrorNotConnectedToInternet,
    NSURLErrorTimedOut,
    NSURLErrorNetworkConnectionLost,
    NSURLErrorCannotFindHost,
    NSURLErrorCannotConnectToHost,
    NSURLErrorDNSLookupFailed,
    NSURLErrorDataNotAllowed,
    NSURLErrorInternationalRoamingOff,
    NSURLErrorCallIsActive,
]

private func errorTreeContains(_ value: Any, depth: Int, where predicate: (any Error) -> Bool) -> Bool {
    var next: [Any] = []
    var reflected = value
    if let error = value as? any Error {
        if predicate(error) {
            return true
        }
        let userInfo = (error as NSError).userInfo
        if #available(iOS 14.5, macOS 11.3, *) {
            next += (userInfo[NSMultipleUnderlyingErrorsKey] as? [Any]) ?? []
        }
        if let underlying = userInfo[NSUnderlyingErrorKey] {
            next.append(underlying)
        }
        // The cast unboxes a Swift error that was bridged to `NSError`, so its enum payload can be reflected.
        reflected = error
    }
    guard depth < maxUnwrapDepth else {
        return false
    }
    // Only enum payloads, the tuples holding them, and optionals: never a struct, class or collection, which could
    // hold anything and be large.
    let mirror = Mirror(reflecting: reflected)
    switch mirror.displayStyle {
    case .enum, .tuple, .optional:
        next += mirror.children.map(\.value)
    default:
        break
    }
    return next.contains { errorTreeContains($0, depth: depth + 1, where: predicate) }
}
