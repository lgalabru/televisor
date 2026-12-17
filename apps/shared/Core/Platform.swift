import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// The few types that differ between AppKit (macOS) and UIKit (iOS, tvOS).
// Everything else in `apps/shared` is SwiftUI and compiles for all three.

#if os(macOS)
typealias PlatformImage = NSImage
typealias PlatformView = NSView
#else
typealias PlatformImage = UIImage
typealias PlatformView = UIView
#endif

extension PlatformImage {
    /// A decoded bitmap, drawn at one point per pixel; the caller sized
    /// the bitmap for the display's scale already.
    static func decoded(_ image: CGImage) -> PlatformImage {
        #if os(macOS)
        NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        #else
        UIImage(cgImage: image)
        #endif
    }
}

extension Image {
    init(platformImage image: PlatformImage) {
        #if os(macOS)
        self.init(nsImage: image)
        #else
        self.init(uiImage: image)
        #endif
    }
}
