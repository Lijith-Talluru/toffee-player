import UIKit
import XCTest
@testable import Vinyl

final class ImageDownsamplerTests: XCTestCase {
    func testDownsamplesLargeImageToMaxDimension() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 800))
        let largeImage = renderer.image { context in
            UIColor.darkGray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1200, height: 800))
        }

        let jpegData = try XCTUnwrap(ImageDownsampler.jpegData(from: largeImage, maxDimension: 360))
        let decoded = try XCTUnwrap(UIImage(data: jpegData))

        XCTAssertLessThanOrEqual(max(decoded.size.width, decoded.size.height), 360)
        XCTAssertEqual(decoded.size.width, 360, accuracy: 1.0)
        XCTAssertEqual(decoded.size.height, 240, accuracy: 1.0)
    }

    func testZeroSizeImageReturnsNil() {
        let emptyImage = UIImage()
        XCTAssertNil(ImageDownsampler.jpegData(from: emptyImage))
    }
}
