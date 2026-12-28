import Foundation
import Testing
@testable import StillhandsCore

@Suite struct TouchPhotoTests {
    @Test(arguments: [
        (nil, nil),
        ([], .unclear),
        ([nil], .unclear),
        ([0.7], .owner),
        ([0.5], .owner),
        ([0.45], .unclear),
        ([0.3], .unclear),
        ([0.1], .someoneElse),
        ([0.7, 0.1], .someoneElse),
        ([nil, 0.1], .someoneElse),
        ([0.7, nil], .unclear),
        ([0.7, 0.8], .unclear),
    ] as [([Float?]?, TouchPhoto.Subject?)])
    func subject(faces: [Float?]?, expected: TouchPhoto.Subject?) {
        #expect(TouchPhoto(takenAt: Date(), faces: faces).subject == expected)
    }
}
