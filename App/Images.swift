import SwiftUI

extension Image {
    init?(data: Data) {
        #if os(iOS)
        guard let i = UIImage(data: data) else { return nil }
        self.init(uiImage: i)
        #else
        guard let i = NSImage(data: data) else { return nil }
        self.init(nsImage: i)
        #endif
    }
}
