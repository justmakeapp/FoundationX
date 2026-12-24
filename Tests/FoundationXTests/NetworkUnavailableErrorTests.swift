//
//  NetworkUnavailableErrorTests.swift
//  FoundationXTests
//
//  Created by Claude on 24/12/2026.
//

import Foundation
import FoundationX
import Testing

/// `Error.isURLNetworkUnavailable`, which decides whether a failure is logged at info (offline, expected) or at error
/// (reported to Sentry).
struct NetworkUnavailableErrorTests {
    @Test("Offline and timeout URL errors count", arguments: [
        URLError.Code.notConnectedToInternet, .timedOut, .networkConnectionLost, .cannotFindHost,
        .cannotConnectToHost, .dataNotAllowed, .internationalRoamingOff,
    ])
    func urlErrorCounts(code: URLError.Code) {
        #expect(URLError(code).isURLNetworkUnavailable)
    }

    @Test("Other URL errors don't count", arguments: [URLError.Code.badServerResponse, .cancelled, .badURL])
    func otherURLErrorDoesNotCount(code: URLError.Code) {
        #expect(!URLError(code).isURLNetworkUnavailable)
    }

    @Test("An offline URL error under NSUnderlyingErrorKey counts")
    func nsUnderlyingURLErrorCounts() {
        let underlying = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        let error = NSError(domain: "RevenueCat.ErrorCode", code: 35, userInfo: [NSUnderlyingErrorKey: underlying])
        #expect(error.isURLNetworkUnavailable)
    }

    @Test("An offline URL error among NSMultipleUnderlyingErrorsKey counts")
    func multipleUnderlyingURLErrorCounts() {
        let underlying: [any Error] = [URLError(.badServerResponse), URLError(.timedOut)]
        let error = NSError(domain: "wrapper", code: 1, userInfo: [NSMultipleUnderlyingErrorsKey: underlying])
        #expect(error.isURLNetworkUnavailable)
    }

    @Test("NSMultipleUnderlyingErrorsKey with no offline URL error doesn't count")
    func multipleUnderlyingOtherErrorsDoNotCount() {
        let underlying: [any Error] = [URLError(.badServerResponse), URLError(.cancelled)]
        let error = NSError(domain: "wrapper", code: 1, userInfo: [NSMultipleUnderlyingErrorsKey: underlying])
        #expect(!error.isURLNetworkUnavailable)
    }

    /// The shape of Sentry MAKE-FLASHCARD-IOS-43Z, 441 and 442: Moya's `.underlying` around Alamofire's
    /// `.sessionTaskFailed` around the `URLError`. Alamofire's error doesn't bridge its underlying error to `NSError`.
    @Test("A timeout inside Alamofire's error inside Moya's counts", arguments: [
        URLError.Code.timedOut, .networkConnectionLost,
    ])
    func moyaAlamofireURLErrorCounts(code: URLError.Code) {
        let error = MoyaShapedError.underlying(AlamofireShapedError.sessionTaskFailed(error: URLError(code)), nil)
        #expect(error.isURLNetworkUnavailable)
    }

    @Test("A timeout inside Alamofire's error counts after bridging to NSError")
    func bridgedAlamofireURLErrorCounts() {
        let bridged = AlamofireShapedError.sessionTaskFailed(error: URLError(.timedOut)) as NSError
        #expect(bridged.isURLNetworkUnavailable)
        #expect((MoyaShapedError.underlying(bridged, nil) as NSError).isURLNetworkUnavailable)
        #expect(NSError(domain: "wrapper", code: 1, userInfo: [NSUnderlyingErrorKey: bridged]).isURLNetworkUnavailable)
    }

    @Test("A server error inside Alamofire's error inside Moya's doesn't count")
    func moyaAlamofireServerErrorDoesNotCount() {
        let error = MoyaShapedError.underlying(
            AlamofireShapedError.sessionTaskFailed(error: URLError(.badServerResponse)),
            nil
        )
        #expect(!error.isURLNetworkUnavailable)
    }

    @Test("An error with no URL error inside doesn't count")
    func plainErrorDoesNotCount() {
        #expect(!AlamofireShapedError.responseValidationFailed(reason: "status 500", code: 500).isURLNetworkUnavailable)
        #expect(!"message".isURLNetworkUnavailable)
    }

    @Test("A URL error held in a struct property isn't searched")
    func structPropertyIsNotSearched() {
        #expect(!StructError(wrapped: URLError(.timedOut)).isURLNetworkUnavailable)
    }
}

/// Like Alamofire's `AFError`: a Swift enum with no `CustomNSError` conformance.
private enum AlamofireShapedError: Error {
    case sessionTaskFailed(error: any Error)
    case responseValidationFailed(reason: String, code: Int)
}

/// Like Moya's `MoyaError`, which puts its underlying error under `NSUnderlyingErrorKey`.
private enum MoyaShapedError: Error, CustomNSError {
    case underlying(any Error, Data?)

    var errorUserInfo: [String: Any] {
        switch self {
        case let .underlying(error, _):
            [NSUnderlyingErrorKey: error]
        }
    }
}

private struct StructError: Error {
    let wrapped: any Error
}
