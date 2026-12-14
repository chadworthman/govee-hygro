import XCTest
@testable import GoveeKit

final class ChartDomainTests: XCTestCase {
    func test_domain_limitsPlus5() {
        XCTAssertEqual(chartDomain(humMin: 40, humMax: 60, values: [50, 52]), 35...65)
    }
    func test_domain_widensForOutliers() {
        XCTAssertEqual(chartDomain(humMin: 40, humMax: 60, values: [30, 70]), 28...72)
    }
    func test_domain_noLimits_usesDataOrBarScale() {
        XCTAssertEqual(chartDomain(humMin: nil, humMax: nil, values: []), barScale)
        XCTAssertEqual(chartDomain(humMin: nil, humMax: nil, values: [50, 54]), 45...59)
    }
}
