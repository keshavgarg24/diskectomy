import AppKit
import DiskectomyCore
import ImageIO
import SwiftUI

/// Small pictures for the lists, made once and kept.
enum Thumbnails {
    private static let cache = NSCache<NSString, NSImage>()

    static func image(for url: URL, size: CGFloat) -> NSImage? {
        let key = "\(url.path)@\(Int(size))" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: size * 2,
              ] as CFDictionary) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width / 2, height: cg.height / 2))
        cache.setObject(image, forKey: key)
        return image
    }

    static func quickLook(_ url: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/qlmanage")
        process.arguments = ["-p", url.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }
}

struct Thumbnail: View {
    let url: URL
    var size: CGFloat = 150
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(Theme.sidebar.opacity(0.08))
            if let image { Image(nsImage: image).resizable().scaledToFill() }
            else { Image(systemName: "photo").foregroundStyle(Theme.muted) }
        }
        .frame(width: size, height: size * 0.75)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: url) {
            let url = url, size = size
            image = await Task.detached(priority: .utility) { Thumbnails.image(for: url, size: size) }.value
        }
    }
}

struct PhotosView: View {
    @EnvironmentObject private var model: AppModel
    @State private var picked = Set<String>()

    private var extras: [PhotoInfo] { model.photoGroups.flatMap(\.extras) }
    private var chosen: [PhotoInfo] { extras.filter { picked.contains($0.id) } }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Similar photos", subtitle: "Pictures in Pictures, Desktop and Downloads that look alike. The sharpest copy is kept by default and nothing is selected for you.") {
                Button(model.photosChecked ? "Check again" : "Find similar photos") { picked = []; model.findSimilarPhotos() }
                    .buttonStyle(.dkPrimary).disabled(model.findingPhotos)
            }
            if model.findingPhotos {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(model.photoStatus ?? "Working").font(Theme.body).foregroundStyle(Theme.muted)
                    Text("Pictures are compared on this Mac with Apple's Vision framework. Nothing is uploaded.").font(Theme.small).foregroundStyle(Theme.muted)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !model.photosChecked {
                EmptyState(symbol: "photo.on.rectangle.angled", title: "Find pictures you saved twice",
                           message: "Edits, exports and burst shots take space. Diskectomy compares your pictures and suggests which copies to remove. The Photos app library is never touched.",
                           actionTitle: "Find similar photos") { model.findSimilarPhotos() }
            } else if model.photoGroups.isEmpty {
                EmptyState(symbol: "checkmark.circle", title: "No similar pictures found", message: "Nothing in Pictures, Desktop or Downloads looks like a copy of something else.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) { ForEach(model.photoGroups) { group($0) } }
                        .padding(.horizontal, 24).padding(.bottom, 16)
                }
                HStack {
                    Text("\(Format.plural(model.photoGroups.count, "group")), \(Format.bytes(model.photoGroups.reduce(0) { $0 + $1.reclaimable })) could be freed").font(Theme.small).foregroundStyle(Theme.muted)
                    Button("Pick all suggested") { picked = Set(extras.map(\.id)) }.buttonStyle(.dkQuiet)
                    Spacer()
                    Button(model.keepDays > 0 ? "Remove \(chosen.count)" : "Move \(chosen.count) to Trash") {
                        model.planTrash(origin: "Similar photos", items: chosen.map { ($0.url, $0.bytes, nil) })
                    }
                    .buttonStyle(.dkPrimary).disabled(chosen.isEmpty || model.removingName != nil)
                }
                .padding(.horizontal, 24).padding(.vertical, 12)
                .background(Theme.surface)
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
        .foregroundStyle(Theme.ink)
        .onChange(of: model.photoGroups) { groups in
            let live = Set(groups.flatMap(\.extras).map(\.id))
            picked.formIntersection(live)
        }
    }

    private func group(_ g: SimilarGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(g.photos.count) similar pictures").font(Theme.heading)
                Spacer()
                Text("\(Format.bytes(g.reclaimable)) in the extra copies").font(Theme.small).foregroundStyle(Theme.muted)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(g.photos) { photo in tile(photo, keeper: photo.id == g.keeper.id) }
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line))
    }

    private func tile(_ photo: PhotoInfo, keeper: Bool) -> some View {
        let on = picked.contains(photo.id)
        return VStack(alignment: .leading, spacing: 5) {
            ZStack(alignment: .topLeading) {
                Thumbnail(url: photo.url)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? Theme.accent : keeper ? Theme.accent.opacity(0.0) : .clear, lineWidth: 3))
                    .onTapGesture(count: 2) { Thumbnails.quickLook(photo.url) }
                if keeper {
                    Text("Keep").font(.system(size: 11, weight: .bold)).padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.accent)).foregroundStyle(.white).padding(7)
                } else {
                    DKCheckbox(state: on ? .on : .off, label: "Select \(photo.url.lastPathComponent)") {
                        if on { picked.remove(photo.id) } else { picked.insert(photo.id) }
                    }.padding(7)
                }
            }
            Text(photo.url.lastPathComponent).font(Theme.small.weight(.semibold)).lineLimit(1).truncationMode(.middle).frame(width: 150, alignment: .leading)
            Text("\(photo.width) × \(photo.height), \(Format.bytes(photo.bytes))").font(.system(size: 10.5)).foregroundStyle(Theme.muted)
            Text(photo.url.deletingLastPathComponent().lastPathComponent).font(.system(size: 10.5)).foregroundStyle(Theme.muted).lineLimit(1)
        }
        .contextMenu {
            Button("Quick Look") { Thumbnails.quickLook(photo.url) }
            Button("Show in Finder") { SystemSettings.reveal(photo.url) }
        }
        .help("Double-click for a full-size preview")
    }
}
